# Switches the ool5 fast lane back from Inkling 2 Mini to the previous model.
$m = 'F:\backup\windowsapps\installed\ollama\models\blobs\sha256-8821e1198a55f978f5daf140220c684e2c553bb5e99ae2d7a4b766784cb1e7b5'
[Environment]::SetEnvironmentVariable('OL_LLAMA_MODEL', $m, 'User')
[Environment]::SetEnvironmentVariable('OL_LLAMA_CFG', 'F:\backup\AI\aireb-tools\ool4-llama-fast65k.json', 'User')
$p = 'F:\backup\AI\aireb-tools\ol-shim-ensure.ps1'
$r = Get-Content $p -Raw
$r = $r -replace "OL_LLAMA_CFG='[^']*'", "OL_LLAMA_CFG='F:\backup\AI\aireb-tools\ool4-llama-fast65k.json'"
$r = $r -replace "OL_LLAMA_MODEL='[^']*'", "OL_LLAMA_MODEL='$m'"
Set-Content -Path $p -Value $r -Encoding utf8
'Lane reverted to the previous model. Restart the lane or wait for the next task.'
