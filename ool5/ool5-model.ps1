# ool5-model.ps1 - switch the ool5 lane model through the pins the launcher actually reads:
#   OL_MODEL      = model tag, resolved to a blob from the Ollama manifest
#   OL_LLAMA_JSON = the engine args profile for that model
# Usage: ool5-model status          (show what each model resolves to)
#        ool5-model qwen -Apply     (back to the tuned Qwen model)
#        ool5-model inkling -Apply  (Inkling 2 Mini; needs a new shell, then ool5)
param(
  [ValidateSet('status','qwen','inkling')][string]$Model = 'status',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$t = 'F:\backup\AI\aireb-tools'
$qwen = @{ name = 'hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K'; json = "$t\ol-llama.json" }
$ink  = @{ name = 'hf.co/AtomicChat/Inkling-2-Mini-Uncensored-GGUF:AD-IQ4_XS'; json = "$t\ol-llama-inkling.json" }
function Resolve-Blob([string]$model) {
  $store = [Environment]::GetEnvironmentVariable('OLLAMA_MODELS','User')
  if (-not $store) { $store = 'F:\backup\windowsapps\installed\ollama\models' }
  $parts = $model -split ':', 2
  foreach ($md in 'manifests','manifests-v2') {
    $mf = Join-Path $store ($md + '\' + ($parts[0] -replace '/','\') + '\' + $parts[1])
    if (-not (Test-Path -LiteralPath $mf)) { continue }
    $j = Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json
    $layer = $j.layers | Where-Object { $_.mediaType -like '*image.model*' } | Select-Object -First 1
    if (-not $layer) { $layer = $j.layers | Select-Object -First 1 }
    $b = Join-Path $store ('blobs\' + (([string]$layer.digest) -replace ':','-'))
    if (Test-Path -LiteralPath $b -PathType Leaf) { return $b }
  }
  return $null
}
foreach ($m in @($qwen, $ink)) {
  $b = Resolve-Blob $m.name
  $state = if ($b) { 'blob ok ' + [int]((Get-Item -LiteralPath $b).Length / 1GB) + 'GB' } else { 'BLOB MISSING' }
  '{0} -> {1} | args {2} exists={3}' -f $m.name, $state, (Split-Path $m.json -Leaf), (Test-Path $m.json)
}
'--- current pins ---'
'OL_MODEL      = ' + [Environment]::GetEnvironmentVariable('OL_MODEL','User')
'OL_LLAMA_JSON = ' + [Environment]::GetEnvironmentVariable('OL_LLAMA_JSON','User')
if ($Model -ne 'status' -and $Apply) {
  $target = if ($Model -eq 'inkling') { $ink } else { $qwen }
  [Environment]::SetEnvironmentVariable('OL_MODEL', $target.name, 'User')
  [Environment]::SetEnvironmentVariable('OL_LLAMA_JSON', $target.json, 'User')
  'APPLIED: ' + $target.name + ' with ' + (Split-Path $target.json -Leaf) + '. Open a NEW PowerShell window, then run ool5.'
}
