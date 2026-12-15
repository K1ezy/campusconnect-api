$ErrorActionPreference = 'Stop'
$modelDir = 'D:\Libre-Library\models\Gemma4-Libre-Library'
$server = Join-Path $modelDir 'runtime\llama-server.exe'
$model = Join-Path $modelDir 'gemma-4-E4B_q4_0-it.gguf'

if (-not (Test-Path $server)) {
    throw "llama-server.exe not found at $server"
}
if (-not (Test-Path $model)) {
    throw "Gemma 4 GGUF model not found at $model"
}

Write-Host "Starting local Gemma 4 server on http://127.0.0.1:8091 ..."
& $server `
    --model $model `
    --host 127.0.0.1 `
    --port 8091 `
    --ctx-size 8192 `
    --n-gpu-layers 99 `
    --no-webui
