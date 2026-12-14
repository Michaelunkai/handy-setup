# Ensure the ol lane client is up (llama mode). CPU only; the engine starts on demand.
$ErrorActionPreference = 'SilentlyContinue'
$log = 'F:\backup\AI\aireb-tools\ol-shim-ensure.log'
function L($m) { Add-Content -Path $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $m) }
$up = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -eq 21435 }
if ($up) { exit 0 }
$env:OL_ENGINE='llama'
$env:OL_LLAMA_CFG='F:\backup\AI\aireb-tools\ool5-llama-inkling.json'
$env:OL_LLAMA_MODEL='F:\backup\windowsapps\installed\ollama\models\blobs\sha256-a502159b19bc58ad4b06ad4976676de5b16f1cbbe11c99640adf7816faafab06'
$env:OL_SHIM_LOG='F:\backup\AI\aireb-tools\ol-shim.log'
$env:OL_SHIM_STALL_MS='900000'
Start-Process -FilePath 'node' -ArgumentList 'F:\backup\AI\aireb-tools\ol-shim.cjs','21435','21449' -WindowStyle Hidden
L 'started ol-shim (llama mode)'

