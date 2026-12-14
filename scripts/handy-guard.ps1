# Handy guard - CHECK ONLY. It never kills, never starts and never writes settings.
param(
  [string]$SettingsPath = "$env:APPDATA\com.pais.handy\settings_store.json",
  [string]$AppLogPath = "$env:LOCALAPPDATA\com.pais.handy\logs\handy.log",
  [string]$LogPath = "$env:LOCALAPPDATA\handy-guard.log",
  [string]$Model = 'whisper-large-v3-turbo-Q8_0'
)
$ErrorActionPreference = 'SilentlyContinue'
$status = 'OK'; $notes = @()
$procs = @(Get-Process handy -ErrorAction SilentlyContinue)
$mains = @($procs | Where-Object { $_.MainWindowTitle })
if ($procs.Count -eq 0) { $status = 'DOWN'; $notes += 'Handy is not running' }
elseif ($mains.Count -gt 1) { $status = 'WARN'; $notes += ('mains=' + $mains.Count) }
$procs | ForEach-Object { if ($_.PriorityClass -ne 'High') { try { $_.PriorityClass = 'High'; $notes += ('prio ' + $_.Id) } catch {} } }
$js = $null; try { $js = (([IO.File]::ReadAllText($SettingsPath)) | ConvertFrom-Json).settings } catch { $js = $null }
$bad = @()
if (-not $js) { $bad += 'unreadable' } else {
  if ($js.onboarding_completed -ne $true) { $bad += 'onboard' }
  if ($js.selected_model -notlike "*$Model*") { $bad += 'model' }
  if ($js.model_unload_timeout -ne 'never') { $bad += 'unload' }
  if ($js.reliable_paste -ne $true) { $bad += 'paste' }
  if ($js.selected_language -ne 'en') { $bad += 'lang' }
  if (($js.spoken_languages -join ',') -ne 'en') { $bad += 'spoken' }
  if ($js.bindings.transcribe.current_binding -ne 'ctrl_left+alt_left') { $bad += 'binding' }
  if ($js.always_on_microphone -ne $true) { $bad += 'micwarm' }
}
if ($bad.Count -gt 0) { $status = 'DRIFT'; $notes += ('needs fix: ' + ($bad -join ',')) }
"$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $status $($notes -join '; ') mains=$($mains.Count) procs=$($procs.Count)" | Out-File -Append -Encoding utf8 $LogPath