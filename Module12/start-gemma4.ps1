param(
    [string]$ModelDirectory = $env:GEMMA4_HOME
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($ModelDirectory)) {
    $ModelDirectory = 'D:\Libre-Library\models\Gemma4-Libre-Library'
}

$runtime = Join-Path $ModelDirectory 'runtime\llama-server.exe'
$model = Join-Path $ModelDirectory 'gemma-4-E4B_q4_0-it.gguf'
$draft = Join-Path $ModelDirectory 'gemma-4-E4B-it-qat-q4_0-assistant.gguf'
$alias = 'libre-gemma4-e4b'
$port = 8091
$endpoint = "http://127.0.0.1:$port"
$logs = Join-Path $PSScriptRoot 'storage\logs'

function Test-GemmaReady {
    try {
        $response = Invoke-RestMethod -Uri "$endpoint/v1/models" -TimeoutSec 2
        return $response.data.id -contains $alias
    } catch {
        return $false
    }
}

function Start-GemmaServer([string[]]$serverArguments, [string]$logName) {
    $errorLog = Join-Path $logs "$logName.log"
    $process = Start-Process -FilePath $runtime -ArgumentList $serverArguments `
        -WorkingDirectory (Split-Path $runtime) -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $logs "$logName.out.log") `
        -RedirectStandardError $errorLog

    $deadline = [DateTime]::UtcNow.AddSeconds(90)
    $ready = $false

    try {
        while ([DateTime]::UtcNow -lt $deadline) {
            if ($process.HasExited) {
                throw "Gemma exited with code $($process.ExitCode). See $errorLog."
            }

            $ready = Test-GemmaReady
            if ($ready) {
                Write-Host "Gemma 4 is ready at $endpoint (PID $($process.Id)). Log: $errorLog"
                return
            }

            Start-Sleep -Milliseconds 500
        }

        throw "Gemma did not become ready within 90 seconds. See $errorLog."
    } finally {
        if (!$ready -and !$process.HasExited) {
            Stop-Process -InputObject $process
            $process.WaitForExit()
        }
    }
}

if (Test-GemmaReady) {
    Write-Host "Gemma 4 is already ready at $endpoint."
    return
}

if (Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue) {
    throw "Port $port is occupied by a server that has not reported model $alias."
}

foreach ($requiredFile in @($runtime, $model)) {
    if (!(Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Missing required file: $requiredFile"
    }
}

New-Item -ItemType Directory -Path $logs -Force | Out-Null

$serverArguments = @(
    '--model', ('"{0}"' -f $model),
    '--host', '127.0.0.1', '--port', $port, '--alias', $alias,
    '--ctx-size', '8192', '--parallel', '1', '--batch-size', '256', '--ubatch-size', '128',
    '--fit', 'on', '--fit-target', '384', '--reasoning', 'off', '--no-ui',
    '--cors-origins', $endpoint
)

if (Test-Path -LiteralPath $draft -PathType Leaf) {
    $draftArguments = @(
        '--spec-type', 'draft-mtp', '--spec-draft-model', ('"{0}"' -f $draft),
        '--spec-draft-n-max', '2'
    )

    try {
        Start-GemmaServer ($serverArguments + $draftArguments) 'gemma4-draft'
        return
    } catch {
        Write-Warning "$($_.Exception.Message) Retrying with the main model."
    }
}

Start-GemmaServer $serverArguments 'gemma4'
