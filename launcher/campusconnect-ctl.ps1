param(
    [Parameter(Position = 0)]
    [ValidateSet('start', 'stop', 'restart', 'restart-web', 'status', 'seed')]
    [string]$Action = 'status',
    [switch]$KeepGemma
)

$ErrorActionPreference = 'Stop'

$LauncherDir = $PSScriptRoot
$RepoRoot    = Split-Path -Parent $LauncherDir
$Module12Dir = Join-Path $RepoRoot 'Module12'
$Module16Dir = Join-Path $RepoRoot 'Module16'
$LogsDir     = Join-Path $LauncherDir 'logs'
$StateDir    = Join-Path $LauncherDir 'state'
$StateFile   = Join-Path $StateDir 'pids.json'

$GemmaStartScript = Join-Path $Module12Dir 'start-gemma4.ps1'
$PresentationScript = Join-Path $Module16Dir 'presentation.mjs'
$NgrokExe = if ($env:NGROK_EXE -and (Test-Path $env:NGROK_EXE)) { $env:NGROK_EXE } else { 'D:\Libre-Library\ngrok.exe' }

$DevDbPath = (Join-Path $Module12Dir 'storage\app\campusconnect-local.sqlite') -replace '\\', '/'
$PresDbPath = (Join-Path $Module12Dir 'storage\app\presentation.sqlite') -replace '\\', '/'

New-Item -ItemType Directory -Force -Path $LogsDir, $StateDir | Out-Null

function Write-Info([string]$Msg) { Write-Host "[INFO] $Msg" -ForegroundColor Cyan }
function Write-Ok([string]$Msg)   { Write-Host "[ OK ] $Msg" -ForegroundColor Green }
function Write-Warn([string]$Msg) { Write-Host "[WARN] $Msg" -ForegroundColor Yellow }
function Write-Err([string]$Msg)  { Write-Host "[ERR ] $Msg" -ForegroundColor Red }

function Get-ListenerPid([int]$Port) {
    $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($conn) { return [int]$conn.OwningProcess }
    return $null
}

function Test-HttpOk([string]$Url, [int]$TimeoutSec = 3) {
    try {
        $resp = Invoke-WebRequest -Uri $Url -TimeoutSec $TimeoutSec -UseBasicParsing -ErrorAction Stop
        return ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 400)
    } catch {
        return $false
    }
}

function Wait-HttpOk([string]$Url, [int]$Seconds = 15) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-HttpOk $Url 2) { return $true }
        Start-Sleep -Milliseconds 350
    }
    return $false
}

function Load-State {
    if (Test-Path $StateFile) {
        try {
            $raw = Get-Content -LiteralPath $StateFile -Raw
            if ($raw) { return ($raw | ConvertFrom-Json) }
        } catch {}
    }
    return [pscustomobject]@{
        gemma_pid        = $null
        laravel_dev_pid  = $null
        laravel_pres_pid = $null
        pres_web_pid     = $null
        ngrok_pid        = $null
        ngrok_url        = $null
    }
}

function Save-State($State) {
    $State | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $StateFile -Encoding UTF8
}

function Stop-ProcessTree([int]$ProcessId) {
    if (-not $ProcessId) { return }
    $children = Get-CimInstance Win32_Process -Filter "ParentProcessId = $ProcessId" -ErrorAction SilentlyContinue
    foreach ($c in $children) {
        Stop-ProcessTree ([int]$c.ProcessId)
    }
    Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue
}

function Get-NgrokUrlFromLog([string]$LogPath) {
    if (-not (Test-Path $LogPath)) { return $null }
    try {
        $lines = Get-Content -LiteralPath $LogPath -Tail 80 -ErrorAction SilentlyContinue
        foreach ($line in ($lines | Sort-Object { $_ } -Descending)) {
            # Not sorting — iterate bottom-up via reverse index
        }
        for ($i = $lines.Count - 1; $i -ge 0; $i--) {
            $line = $lines[$i]
            if ($line -match '"url"\s*:\s*"(https://[^"]+)"') {
                return $Matches[1]
            }
            if ($line -match 'url=(https://\S+)') {
                return $Matches[1]
            }
        }
    } catch {}
    return $null
}

function Get-CampusConnectNgrokProcess {
    return Get-CimInstance Win32_Process -Filter "Name = 'ngrok.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match '8176' } |
        Select-Object -First 1
}

function Start-PhpServer([string]$BindAddress, [string]$SqlitePath, [string]$LogBaseName) {
    $phpExe = (Get-Command php -ErrorAction Stop).Source
    $outLog = Join-Path $LogsDir "$LogBaseName.out.log"
    $errLog = Join-Path $LogsDir "$LogBaseName.err.log"

    $prevConn = $env:DB_CONNECTION
    $prevDb   = $env:DB_DATABASE
    try {
        $env:DB_CONNECTION = 'sqlite'
        $env:DB_DATABASE   = $SqlitePath
        $proc = Start-Process -FilePath $phpExe `
            -ArgumentList @('-S', $BindAddress, '-t', 'public', 'public/index.php') `
            -WorkingDirectory $Module12Dir `
            -WindowStyle Hidden `
            -RedirectStandardOutput $outLog `
            -RedirectStandardError $errLog `
            -PassThru
        return [int]$proc.Id
    } finally {
        $env:DB_CONNECTION = $prevConn
        $env:DB_DATABASE   = $prevDb
    }
}

function Invoke-Stop([bool]$PreserveGemma) {
    $state = Load-State
    Write-Info 'Stopping CampusConnect services...'

    # 1. Stop tracked PIDs (excluding Gemma if PreserveGemma)
    $trackedKeys = @('ngrok_pid', 'pres_web_pid', 'laravel_pres_pid', 'laravel_dev_pid')
    if (-not $PreserveGemma) { $trackedKeys += 'gemma_pid' }
    foreach ($k in $trackedKeys) {
        $p = $state.$k
        if ($p) {
            Stop-ProcessTree ([int]$p)
            $state.$k = $null
        }
    }
    $state.ngrok_url = $null

    # 2. Surgically clean up any CampusConnect-owned processes on known ports / command lines
    $ngrokProc = Get-CampusConnectNgrokProcess
    if ($ngrokProc) { Stop-ProcessTree ([int]$ngrokProc.ProcessId) }

    $presNode = Get-CimInstance Win32_Process -Filter "Name = 'node.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match 'presentation\.mjs' }
    foreach ($p in $presNode) { Stop-ProcessTree ([int]$p.ProcessId) }

    $phpProcs = Get-CimInstance Win32_Process -Filter "Name = 'php.exe'" -ErrorAction SilentlyContinue |
        Where-Object {
            $_.CommandLine -match 'campusconnect-api2' -or
            $_.CommandLine -match ':(8000|8177)\b' -or
            $_.CommandLine -match '--port=(8000|8177)\b'
        }
    foreach ($p in $phpProcs) { Stop-ProcessTree ([int]$p.ProcessId) }

    # Also catch listeners on 8000, 8177, 8176 if still bound by php/node
    foreach ($port in 8000, 8177, 8176) {
        $lpid = Get-ListenerPid $port
        if ($lpid) {
            $procInfo = Get-Process -Id $lpid -ErrorAction SilentlyContinue
            if ($procInfo -and $procInfo.ProcessName -in @('php', 'node')) {
                Stop-ProcessTree $lpid
            }
        }
    }

    if (-not $PreserveGemma) {
        $gemmaPid = Get-ListenerPid 8091
        if ($gemmaPid) {
            $gp = Get-Process -Id $gemmaPid -ErrorAction SilentlyContinue
            if ($gp -and $gp.ProcessName -eq 'llama-server') {
                Stop-ProcessTree $gemmaPid
            }
        } else {
            Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        }
    }

    # Wait briefly for ports to release
    $portsToCheck = if ($PreserveGemma) { @(8000, 8177, 8176) } else { @(8000, 8177, 8176, 8091) }
    $deadline = (Get-Date).AddSeconds(6)
    while ((Get-Date) -lt $deadline) {
        $busy = $portsToCheck | Where-Object { Get-ListenerPid $_ }
        if (-not $busy) { break }
        Start-Sleep -Milliseconds 250
    }

    Save-State $state
    if ($PreserveGemma) {
        Write-Ok 'Stopped API, Presentation Web, and ngrok (Gemma 4 kept warm).'
    } else {
        Write-Ok 'All CampusConnect services stopped.'
    }
}

function Invoke-Start {
    $state = Load-State

    # 1. Local Gemma 4 (:8091)
    if (Test-HttpOk 'http://127.0.0.1:8091/health' 2) {
        $gpid = Get-ListenerPid 8091
        $state.gemma_pid = $gpid
        Write-Ok "Gemma 4 already running on :8091 (PID $gpid)."
    } elseif (Test-Path $GemmaStartScript) {
        Write-Info 'Starting Local Gemma 4 (:8091)...'
        & $GemmaStartScript
        $state.gemma_pid = Get-ListenerPid 8091
    } else {
        Write-Warn "Gemma start script not found at $GemmaStartScript (skipping Gemma 4)."
    }

    # Clear cached Laravel config/routes once so latest code & env vars always take effect
    Push-Location $Module12Dir
    try {
        & php artisan config:clear 2>$null | Out-Null
        & php artisan route:clear 2>$null | Out-Null
    } finally {
        Pop-Location
    }

    # 2. Laravel Dev / Mobile API (0.0.0.0:8000 -> campusconnect-local.sqlite)
    if (Test-HttpOk 'http://127.0.0.1:8000/api/v1/health' 2) {
        $state.laravel_dev_pid = Get-ListenerPid 8000
        Write-Ok "Laravel Dev API already running on :8000 (PID $($state.laravel_dev_pid))."
    } else {
        Write-Info 'Starting Laravel Dev/Mobile API on 0.0.0.0:8000 (campusconnect-local.sqlite)...'
        $state.laravel_dev_pid = Start-PhpServer '0.0.0.0:8000' $DevDbPath 'laravel-dev-8000'
        if (-not (Wait-HttpOk 'http://127.0.0.1:8000/api/v1/health' 15)) {
            Write-Err 'Laravel Dev API (:8000) did not respond to /api/v1/health. Check launcher\logs\laravel-dev-8000.err.log'
        } else {
            Write-Ok "Laravel Dev API ready on :8000 (PID $($state.laravel_dev_pid))."
        }
    }

    # 3. Laravel Presentation API (127.0.0.1:8177 -> presentation.sqlite)
    if (Test-HttpOk 'http://127.0.0.1:8177/api/v1/health' 2) {
        $state.laravel_pres_pid = Get-ListenerPid 8177
        Write-Ok "Laravel Presentation API already running on :8177 (PID $($state.laravel_pres_pid))."
    } else {
        Write-Info 'Starting Laravel Presentation API on 127.0.0.1:8177 (presentation.sqlite)...'
        $state.laravel_pres_pid = Start-PhpServer '127.0.0.1:8177' $PresDbPath 'laravel-pres-8177'
        if (-not (Wait-HttpOk 'http://127.0.0.1:8177/api/v1/health' 15)) {
            Write-Err 'Laravel Presentation API (:8177) did not respond to /api/v1/health. Check launcher\logs\laravel-pres-8177.err.log'
        } else {
            Write-Ok "Laravel Presentation API ready on :8177 (PID $($state.laravel_pres_pid))."
        }
    }

    # 4. Presentation Web + API Proxy (127.0.0.1:8176 via node Module16/presentation.mjs)
    if (Test-HttpOk 'http://127.0.0.1:8176/api/v1/health' 2) {
        $state.pres_web_pid = Get-ListenerPid 8176
        Write-Ok "Presentation Web proxy already running on :8176 (PID $($state.pres_web_pid))."
    } elseif (Test-Path $PresentationScript) {
        Write-Info 'Starting Presentation Web + API Proxy on 127.0.0.1:8176...'
        $nodeExe = (Get-Command node -ErrorAction Stop).Source
        $pOut = Join-Path $LogsDir 'presentation-8176.out.log'
        $pErr = Join-Path $LogsDir 'presentation-8176.err.log'
        $proc = Start-Process -FilePath $nodeExe `
            -ArgumentList @('Module16/presentation.mjs') `
            -WorkingDirectory $RepoRoot `
            -WindowStyle Hidden `
            -RedirectStandardOutput $pOut `
            -RedirectStandardError $pErr `
            -PassThru
        $state.pres_web_pid = [int]$proc.Id
        if (-not (Wait-HttpOk 'http://127.0.0.1:8176/api/v1/health' 12)) {
            Write-Err 'Presentation Web proxy (:8176) failed health check. Check launcher\logs\presentation-8176.err.log'
        } else {
            Write-Ok "Presentation Web proxy ready on :8176 (PID $($state.pres_web_pid))."
        }
    } else {
        Write-Warn "Module16/presentation.mjs not found (skipping :8176)."
    }

    # 5. ngrok Tunnel -> http://127.0.0.1:8176
    $ngrokLog = Join-Path $LogsDir 'ngrok.out.log'
    $ngrokErr = Join-Path $LogsDir 'ngrok.err.log'
    $existingNgrok = Get-CampusConnectNgrokProcess
    if ($existingNgrok) {
        $state.ngrok_pid = [int]$existingNgrok.ProcessId
        $parsed = Get-NgrokUrlFromLog $ngrokLog
        if ($parsed) { $state.ngrok_url = $parsed }
        Write-Ok "ngrok already running (PID $($state.ngrok_pid))."
    } elseif (Test-Path $NgrokExe) {
        Write-Info 'Starting ngrok tunnel -> http://127.0.0.1:8176...'
        Remove-Item -LiteralPath $ngrokLog, $ngrokErr -Force -ErrorAction SilentlyContinue
        $nproc = Start-Process -FilePath $NgrokExe `
            -ArgumentList @('http', 'http://127.0.0.1:8176', '--inspect=false', '--log=stdout', '--log-format=json') `
            -WorkingDirectory (Split-Path -Parent $NgrokExe) `
            -WindowStyle Hidden `
            -RedirectStandardOutput $ngrokLog `
            -RedirectStandardError $ngrokErr `
            -PassThru
        $state.ngrok_pid = [int]$nproc.Id

        $deadline = (Get-Date).AddSeconds(15)
        $url = $null
        while ((Get-Date) -lt $deadline) {
            $url = Get-NgrokUrlFromLog $ngrokLog
            if ($url) { break }
            if ($nproc.HasExited) { break }
            Start-Sleep -Milliseconds 400
        }
        $state.ngrok_url = $url
        if ($url) {
            Write-Ok "ngrok tunnel live: $url"
        } else {
            Write-Warn "ngrok started (PID $($state.ngrok_pid)) but public URL was not detected yet. Check launcher\logs\ngrok.out.log"
        }
    } else {
        Write-Warn "ngrok.exe not found at $NgrokExe (skipping public tunnel)."
    }

    Save-State $state
    Write-Host ''
    Invoke-Status
}

function Invoke-Status {
    $state = Load-State
    $gemmaPid = Get-ListenerPid 8091
    $gemmaUp  = ($null -ne $gemmaPid) -and (Test-HttpOk 'http://127.0.0.1:8091/health' 2)

    $devPid   = Get-ListenerPid 8000
    $devUp    = ($null -ne $devPid) -and (Test-HttpOk 'http://127.0.0.1:8000/api/v1/health' 2)

    $presPid  = Get-ListenerPid 8177
    $presUp   = ($null -ne $presPid) -and (Test-HttpOk 'http://127.0.0.1:8177/api/v1/health' 2)

    $webPid   = Get-ListenerPid 8176
    $webUp    = ($null -ne $webPid) -and (Test-HttpOk 'http://127.0.0.1:8176/api/v1/health' 2)

    $ngrokProc = Get-CampusConnectNgrokProcess
    $ngrokPid  = if ($ngrokProc) { [int]$ngrokProc.ProcessId } else { $null }
    $ngrokUrl  = if ($ngrokPid) {
        $u = Get-NgrokUrlFromLog (Join-Path $LogsDir 'ngrok.out.log')
        if ($u) { $u } else { $state.ngrok_url }
    } else { $null }

    Write-Host '======================================================================' -ForegroundColor DarkCyan
    Write-Host ' CampusConnect Local Stack Status' -ForegroundColor Cyan
    Write-Host '======================================================================' -ForegroundColor DarkCyan

    $rows = @(
        [pscustomobject]@{ Service = 'Local Gemma 4 AI';         Status = $(if ($gemmaUp) {'UP'} else {'DOWN'}); PID = $gemmaPid; Endpoint = 'http://127.0.0.1:8091' },
        [pscustomobject]@{ Service = 'Laravel Dev/Mobile API';   Status = $(if ($devUp)   {'UP'} else {'DOWN'}); PID = $devPid;   Endpoint = 'http://0.0.0.0:8000/api' },
        [pscustomobject]@{ Service = 'Laravel Presentation API'; Status = $(if ($presUp)  {'UP'} else {'DOWN'}); PID = $presPid;  Endpoint = 'http://127.0.0.1:8177/api' },
        [pscustomobject]@{ Service = 'Presentation Web Proxy';   Status = $(if ($webUp)   {'UP'} else {'DOWN'}); PID = $webPid;   Endpoint = 'http://127.0.0.1:8176' },
        [pscustomobject]@{ Service = 'ngrok Public Tunnel';      Status = $(if ($ngrokPid){'UP'} else {'DOWN'}); PID = $ngrokPid; Endpoint = $(if ($ngrokUrl) {$ngrokUrl} elseif ($ngrokPid) {'(running — URL in logs/ngrok.out.log)'} else {'-'}) }
    )

    $rows | Format-Table -AutoSize
    Write-Host "Logs folder : $LogsDir" -ForegroundColor DarkGray
    Write-Host 'Student login: student@university.edu / password123' -ForegroundColor DarkGray
    Write-Host '======================================================================' -ForegroundColor DarkCyan
}

function Invoke-Seed {
    Write-Info 'Refreshing future EventSeeder dates in both local SQLite databases...'
    $prevConn = $env:DB_CONNECTION
    $prevDb   = $env:DB_DATABASE
    Push-Location $Module12Dir
    try {
        $env:DB_CONNECTION = 'sqlite'
        foreach ($db in @($DevDbPath, $PresDbPath)) {
            if (Test-Path $db) {
                $env:DB_DATABASE = $db
                Write-Info "Seeding $db..."
                & php artisan db:seed --class=EventSeeder --force
            }
        }
        Write-Ok 'Future event dates refreshed.'
    } finally {
        $env:DB_CONNECTION = $prevConn
        $env:DB_DATABASE   = $prevDb
        Pop-Location
    }
}

switch ($Action) {
    'start'       { Invoke-Start }
    'stop'        { Invoke-Stop -PreserveGemma:$KeepGemma.IsPresent }
    'restart'     { Invoke-Stop -PreserveGemma:$false; Invoke-Start }
    'restart-web' { Invoke-Stop -PreserveGemma:$true;  Invoke-Start }
    'status'      { Invoke-Status }
    'seed'        { Invoke-Seed }
}
