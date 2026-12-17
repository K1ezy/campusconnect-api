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

$GemmaStartScript   = Join-Path $Module12Dir 'start-gemma4.ps1'
$PresentationScript = Join-Path $Module16Dir 'presentation.mjs'
$NgrokExe = if ($env:NGROK_EXE -and (Test-Path $env:NGROK_EXE)) { $env:NGROK_EXE } else { 'D:\Libre-Library\ngrok.exe' }

$XamppDir    = 'C:\xampp'
$XamppMysqld = Join-Path $XamppDir 'mysql\bin\mysqld.exe'
$XamppMyIni  = Join-Path $XamppDir 'mysql\bin\my.ini'
$XamppHttpd  = Join-Path $XamppDir 'apache\bin\httpd.exe'
$MysqlPort   = 3307
$ApachePort  = 80
$MysqlDbName = 'campusconnect_module12'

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

function Test-TcpPort([string]$HostName, [int]$Port, [int]$TimeoutMs = 1000) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $client.BeginConnect($HostName, $Port, $null, $null)
        if ($iar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $client.EndConnect($iar)
            return $true
        }
        return $false
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Wait-TcpPort([string]$HostName, [int]$Port, [int]$Seconds = 15) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-TcpPort $HostName $Port 800) { return $true }
        Start-Sleep -Milliseconds 350
    }
    return $false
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
            if ($raw) {
                $obj = $raw | ConvertFrom-Json
                return [pscustomobject]@{
                    gemma_pid        = $obj.gemma_pid
                    laravel_pres_pid = $obj.laravel_pres_pid
                    pres_web_pid     = $obj.pres_web_pid
                    ngrok_pid        = $obj.ngrok_pid
                    ngrok_url        = $obj.ngrok_url
                }
            }
        } catch {}
    }
    return [pscustomobject]@{
        gemma_pid        = $null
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

function Ensure-XamppServices {
    # 1. XAMPP MySQL (:3307)
    if (Test-TcpPort '127.0.0.1' $MysqlPort) {
        $mpid = Get-ListenerPid $MysqlPort
        Write-Ok "XAMPP MySQL already running on :$MysqlPort (PID $mpid)."
    } elseif (Test-Path $XamppMysqld) {
        Write-Info "Starting XAMPP MySQL on 127.0.0.1:$MysqlPort..."
        Start-Process -FilePath $XamppMysqld `
            -ArgumentList @("--defaults-file=$XamppMyIni", '--standalone') `
            -WorkingDirectory $XamppDir `
            -WindowStyle Hidden | Out-Null
        if (Wait-TcpPort '127.0.0.1' $MysqlPort 15) {
            $mpid = Get-ListenerPid $MysqlPort
            Write-Ok "XAMPP MySQL ready on :$MysqlPort (PID $mpid)."
        } else {
            Write-Err "XAMPP MySQL did not start on :$MysqlPort. Check C:\xampp\mysql\data\mysql_error.log or XAMPP Control Panel."
        }
    } else {
        Write-Warn "XAMPP mysqld.exe not found at $XamppMysqld. Start MySQL manually in XAMPP Control Panel."
    }

    # 2. XAMPP Apache / phpMyAdmin (:80)
    if (Test-TcpPort '127.0.0.1' $ApachePort) {
        $apid = Get-ListenerPid $ApachePort
        Write-Ok "XAMPP Apache / phpMyAdmin already running on :$ApachePort (PID $apid)."
    } elseif (Test-Path $XamppHttpd) {
        Write-Info "Starting XAMPP Apache on :$ApachePort (for phpMyAdmin)..."
        Start-Process -FilePath $XamppHttpd `
            -WorkingDirectory $XamppDir `
            -WindowStyle Hidden | Out-Null
        if (Wait-HttpOk 'http://127.0.0.1/phpmyadmin/' 10) {
            $apid = Get-ListenerPid $ApachePort
            Write-Ok "XAMPP Apache / phpMyAdmin ready on :$ApachePort (PID $apid)."
        } else {
            Write-Warn "XAMPP Apache started, but http://127.0.0.1/phpmyadmin/ did not respond yet. Check XAMPP Control Panel."
        }
    } else {
        Write-Warn "XAMPP httpd.exe not found at $XamppHttpd. Start Apache manually in XAMPP Control Panel."
    }
}

function Start-PhpServer([string]$BindAddress, [string]$LogBaseName) {
    $phpExe = (Get-Command php -ErrorAction Stop).Source
    $outLog = Join-Path $LogsDir "$LogBaseName.out.log"
    $errLog = Join-Path $LogsDir "$LogBaseName.err.log"

    $proc = Start-Process -FilePath $phpExe `
        -ArgumentList @('-S', $BindAddress, '-t', 'public', 'public/index.php') `
        -WorkingDirectory $Module12Dir `
        -WindowStyle Hidden `
        -RedirectStandardOutput $outLog `
        -RedirectStandardError $errLog `
        -PassThru
    return [int]$proc.Id
}

function Invoke-Stop([bool]$PreserveGemma) {
    $state = Load-State
    Write-Info 'Stopping CampusConnect services...'

    # 1. Stop tracked PIDs (never touch XAMPP mysqld.exe or httpd.exe)
    $trackedKeys = @('ngrok_pid', 'pres_web_pid', 'laravel_pres_pid')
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
            $_.CommandLine -match ':8177\b' -or
            $_.CommandLine -match '--port=8177\b'
        }
    foreach ($p in $phpProcs) { Stop-ProcessTree ([int]$p.ProcessId) }

    foreach ($port in 8177, 8176) {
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
    $portsToCheck = if ($PreserveGemma) { @(8177, 8176) } else { @(8177, 8176, 8091) }
    $deadline = (Get-Date).AddSeconds(6)
    while ((Get-Date) -lt $deadline) {
        $busy = $portsToCheck | Where-Object { Get-ListenerPid $_ }
        if (-not $busy) { break }
        Start-Sleep -Milliseconds 250
    }

    Save-State $state
    if ($PreserveGemma) {
        Write-Ok 'Stopped Presentation API, Web Proxy, and ngrok (Gemma 4 kept warm).'
    } else {
        Write-Ok 'All CampusConnect app services stopped.'
    }
    Write-Info "XAMPP MySQL (:$MysqlPort) and Apache (:$ApachePort) left running safely (stop via XAMPP Control Panel if needed)."
}

function Invoke-Start {
    $state = Load-State

    # 1. XAMPP MySQL (:3307) & Apache (:80)
    Ensure-XamppServices

    # 2. Local Gemma 4 (:8091)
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

    # Clear cached Laravel config/routes once so latest code & .env always take effect
    Push-Location $Module12Dir
    try {
        & php artisan config:clear 2>$null | Out-Null
        & php artisan route:clear 2>$null | Out-Null
    } finally {
        Pop-Location
    }

    # 3. Single Laravel Presentation API (127.0.0.1:8177 -> XAMPP MySQL campusconnect_module12)
    if (Test-HttpOk 'http://127.0.0.1:8177/api/v1/health' 2) {
        $state.laravel_pres_pid = Get-ListenerPid 8177
        Write-Ok "Laravel Presentation API already running on :8177 (PID $($state.laravel_pres_pid))."
    } else {
        Write-Info "Starting Laravel Presentation API on 127.0.0.1:8177 (XAMPP MySQL $MysqlDbName)..."
        $state.laravel_pres_pid = Start-PhpServer '127.0.0.1:8177' 'laravel-pres-8177'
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

    $mysqlPid  = Get-ListenerPid $MysqlPort
    $mysqlUp   = ($null -ne $mysqlPid) -and (Test-TcpPort '127.0.0.1' $MysqlPort)

    $apachePid = Get-ListenerPid $ApachePort
    $apacheUp  = ($null -ne $apachePid) -and (Test-HttpOk 'http://127.0.0.1/phpmyadmin/' 2)

    $gemmaPid  = Get-ListenerPid 8091
    $gemmaUp   = ($null -ne $gemmaPid) -and (Test-HttpOk 'http://127.0.0.1:8091/health' 2)

    $presPid   = Get-ListenerPid 8177
    $presUp    = ($null -ne $presPid) -and (Test-HttpOk 'http://127.0.0.1:8177/api/v1/health' 2)

    $webPid    = Get-ListenerPid 8176
    $webUp     = ($null -ne $webPid) -and (Test-HttpOk 'http://127.0.0.1:8176/api/v1/health' 2)

    $ngrokProc = Get-CampusConnectNgrokProcess
    $ngrokPid  = if ($ngrokProc) { [int]$ngrokProc.ProcessId } else { $null }
    $ngrokUrl  = if ($ngrokPid) {
        $u = Get-NgrokUrlFromLog (Join-Path $LogsDir 'ngrok.out.log')
        if ($u) { $u } else { $state.ngrok_url }
    } else { $null }

    Write-Host '======================================================================' -ForegroundColor DarkCyan
    Write-Host ' CampusConnect Local Stack Status (XAMPP MySQL + Gemma 4 + ngrok)' -ForegroundColor Cyan
    Write-Host '======================================================================' -ForegroundColor DarkCyan

    $rows = @(
        [pscustomobject]@{ Service = 'XAMPP MySQL';              Status = $(if ($mysqlUp)  {'UP'} else {'DOWN'}); PID = $mysqlPid;  Endpoint = "127.0.0.1:$MysqlPort ($MysqlDbName)" },
        [pscustomobject]@{ Service = 'XAMPP Apache / phpMyAdmin'; Status = $(if ($apacheUp) {'UP'} else {'DOWN'}); PID = $apachePid; Endpoint = 'http://localhost/phpmyadmin/' },
        [pscustomobject]@{ Service = 'Local Gemma 4 AI';         Status = $(if ($gemmaUp)  {'UP'} else {'DOWN'}); PID = $gemmaPid;  Endpoint = 'http://127.0.0.1:8091' },
        [pscustomobject]@{ Service = 'Laravel Presentation API'; Status = $(if ($presUp)   {'UP'} else {'DOWN'}); PID = $presPid;   Endpoint = 'http://127.0.0.1:8177/api' },
        [pscustomobject]@{ Service = 'Presentation Web Proxy';   Status = $(if ($webUp)    {'UP'} else {'DOWN'}); PID = $webPid;    Endpoint = 'http://127.0.0.1:8176' },
        [pscustomobject]@{ Service = 'ngrok Public Tunnel';      Status = $(if ($ngrokPid) {'UP'} else {'DOWN'}); PID = $ngrokPid;  Endpoint = $(if ($ngrokUrl) {$ngrokUrl} elseif ($ngrokPid) {'(running — URL in logs/ngrok.out.log)'} else {'-'}) }
    )

    $rows | Format-Table -AutoSize
    Write-Host "Logs folder : $LogsDir" -ForegroundColor DarkGray
    Write-Host 'Accounts    : admin@university.edu / admin@2025 | msantos@university.edu / faculty@2025 | student@university.edu / password123' -ForegroundColor DarkGray
    Write-Host '======================================================================' -ForegroundColor DarkCyan
}

function Invoke-Seed {
    Ensure-XamppServices
    Write-Info "Refreshing future EventSeeder dates in XAMPP MySQL ($MysqlDbName on :$MysqlPort)..."
    Push-Location $Module12Dir
    try {
        & php artisan db:seed --class=EventSeeder --force
        Write-Ok 'Future event dates refreshed in XAMPP MySQL.'
    } finally {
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
