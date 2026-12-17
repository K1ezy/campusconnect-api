$Host.UI.RawUI.WindowTitle = 'CampusConnect | Gemma 4 Monitor'
$logDirectory = Join-Path $PSScriptRoot 'storage\logs'
$healthUrl = 'http://127.0.0.1:8091/health'
$reader = $null
$firstLog = $true
$nextHealthCheck = [datetime]::MinValue
$lastHealth = $null

function Write-MonitorLine([string]$Message, [ConsoleColor]$Color = 'Gray') {
    Write-Host "[$(Get-Date -Format 'HH:mm:ss')] $Message" -ForegroundColor $Color
}

Write-Host 'CampusConnect | Gemma 4 Monitor' -ForegroundColor Cyan
Write-Host 'Watch requests, token counts, and speed here. Press Ctrl+C to close the monitor.'

try {
    while ($true) {
        if ((Get-Date) -ge $nextHealthCheck) {
            try {
                $health = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 2 -UseBasicParsing
                $ready = $health.status -eq 'ok'
            } catch {
                $ready = $false
            }
            if ($ready -ne $lastHealth) {
                if ($ready) {
                    Write-MonitorLine 'Gemma API is ready.' Green
                } else {
                    Write-MonitorLine 'Gemma API is unavailable or loading.' Yellow
                }
                $lastHealth = $ready
            }
            $nextHealthCheck = (Get-Date).AddSeconds(5)
        }

        $log = Get-Item -LiteralPath @(
            (Join-Path $logDirectory 'gemma4-draft.log'),
            (Join-Path $logDirectory 'gemma4.log')
        ) -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1

        if ($log -and (!$reader -or $log.FullName -ne $logPath -or
                $log.CreationTimeUtc -ne $logCreated -or $log.Length -lt $stream.Position)) {
            if ($reader) { $reader.Dispose() }
            $stream = [IO.File]::Open($log.FullName, 'Open', 'Read', 'ReadWrite, Delete')
            $reader = [IO.StreamReader]::new($stream)
            $logPath = $log.FullName
            $logCreated = $log.CreationTimeUtc
            if ($firstLog) { [void]$stream.Seek(0, 'End') }
            $firstLog = $false
            Write-MonitorLine "Watching $($log.Name)" Cyan
        }

        while ($reader -and $null -ne ($line = $reader.ReadLine())) {
            if ($line -match '\| task (\d+) \| processing task') {
                Write-MonitorLine "Request $($Matches[1]) started." Cyan
            } elseif ($line -match '\| task (\d+) \|\s+(prompt eval|eval|total) time =\s+([\d.]+) ms /\s+(\d+) tokens(?:\s+\([\d. ]+ms per token,\s+([\d.]+) tokens per second\))?$') {
                $labels = @{ 'prompt eval' = 'Prompt evaluated'; eval = 'Reply generated'; total = 'Inference total' }
                $rate = if ($Matches[5]) { " at $($Matches[5]) tokens/sec" } else { '' }
                Write-MonitorLine "Request $($Matches[1]) | $($labels[$Matches[2]]) | $($Matches[4]) tokens in $($Matches[3]) ms$rate" Green
            } elseif ($line -match '\| task (\d+) \| stop processing: n_tokens = \d+, truncated = (\d+)') {
                $detail = if ($Matches[2] -eq '0') { '' } else { ' Context was truncated.' }
                Write-MonitorLine "Request $($Matches[1]) finished.$detail" Cyan
            } elseif ($line -match '^\S+\s+[EW]\s+') {
                Write-MonitorLine "Gemma logged a warning or error. Details in $($log.Name)." Yellow
            }
        }

        Start-Sleep -Milliseconds 250
    }
} finally {
    if ($reader) { $reader.Dispose() }
}
