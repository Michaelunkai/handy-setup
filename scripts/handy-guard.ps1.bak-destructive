# Handy guard - enforces one main instance, English only, and a working hotkey.
# Runs every 15 minutes and at every logon. Log: %LOCALAPPDATA%\handy-guard.log
$ErrorActionPreference = 'SilentlyContinue'
$ChordKeys = @(0xA2, 0xA4, 0x5B)   # left ctrl, left alt, left win - edit if your hotkey differs
$log = Join-Path $env:LOCALAPPDATA 'handy-guard.log'
$exe = Join-Path $env:LOCALAPPDATA 'Handy\handy.exe'
$cfg = Join-Path $env:APPDATA 'com.pais.handy'
$settings = Join-Path $cfg 'settings_store.json'
$applog = Join-Path $env:LOCALAPPDATA 'com.pais.handy\logs\handy.log'
$model = Join-Path $cfg 'models\handy-computer\whisper-large-v3-turbo-gguf\whisper-large-v3-turbo-Q8_0.gguf'
$status = 'OK'; $notes = @()
Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, System.UIntPtr dwExtraInfo);' -Name KBG -Namespace WG
function MainCount { @(Get-Process handy -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle }).Count }
function Chord {
  foreach ($k in $ChordKeys) { [WG.KBG]::keybd_event([byte]$k, 0, 0, [UIntPtr]::Zero) }
  Start-Sleep -Milliseconds 450
  for ($i = $ChordKeys.Count - 1; $i -ge 0; $i--) { [WG.KBG]::keybd_event([byte]$ChordKeys[$i], 0, 2, [UIntPtr]::Zero) }
}
$mc = MainCount
if ($mc -eq 0) { Start-Process $exe; $status = 'REPAIRED'; $notes += 'no main instance: started'; Start-Sleep -Seconds 20 }
elseif ($mc -gt 1) { Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3; Start-Process $exe; $status = 'DEDUP'; $notes += ('killed ' + $mc + ' mains, started one'); Start-Sleep -Seconds 20 }
if (-not (Test-Path $model)) { $status = 'FAIL'; $notes += 'model file missing' }$raw = [IO.File]::ReadAllText($settings)
$bad = @()
if ($raw -notmatch 'whisper-large-v3-turbo-Q8_0') { $bad += 'model' }
if ($raw -notmatch '"selected_language"\s*:\s*"en"') { $bad += 'language' }
if ($raw -notmatch '"app_language"\s*:\s*"en-US"') { $bad += 'applang' }
if ($raw -notmatch '"spoken_languages"\s*:\s*\[\s*"en"\s*\]') { $bad += 'spoken' }
if ($raw -notmatch '"model_unload_timeout"\s*:\s*"never"') { $bad += 'unload' }
if ($raw -notmatch '"reliable_paste"\s*:\s*true') { $bad += 'paste' }
if ($raw -notmatch '"paste_method"\s*:\s*"ctrl_v"') { $bad += 'pastemethod' }
if ($bad.Count -gt 0) {
  $tail = (Get-Content $applog -Tail 6) -join "`n"
  if ($tail -notmatch 'tray_idle') { if ($status -eq 'OK') { $status = 'WARN' }; $notes += ('settings wrong but busy: ' + ($bad -join ',')) }
  else {
    Get-Process handy -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
    Start-Sleep -Seconds 4
    Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2
    Copy-Item $settings "$settings.bak-$(Get-Date -Format yyyyMMdd-HHmmss)" -Force -ErrorAction SilentlyContinue
    $n = $raw
    $n = ([regex]'"selected_model"\s*:\s*"[^"]*"').Replace($n, '"selected_model": "handy-computer/whisper-large-v3-turbo-gguf/whisper-large-v3-turbo-Q8_0.gguf"', 1)
    $n = ([regex]'"spoken_languages"\s*:\s*\[[^\]]*\]').Replace($n, '"spoken_languages": ["en"]', 1)
    $n = ([regex]'"selected_language"\s*:\s*"[^"]*"').Replace($n, '"selected_language": "en"', 1)
    $n = ([regex]'"app_language"\s*:\s*"[^"]*"').Replace($n, '"app_language": "en-US"', 1)
    $n = ([regex]'"model_unload_timeout"\s*:\s*"[^"]*"').Replace($n, '"model_unload_timeout": "never"', 1)
    $n = ([regex]'"reliable_paste"\s*:\s*(true|false)').Replace($n, '"reliable_paste": true', 1)
    $n = ([regex]'"paste_method"\s*:\s*"[^"]*"').Replace($n, '"paste_method": "ctrl_v"', 1)
    [IO.File]::WriteAllText($settings, $n)
    Start-Process $exe; Start-Sleep -Seconds 20
    if ($status -eq 'OK') { $status = 'SETTINGS' }
    $notes += ('rewrote settings: ' + ($bad -join ','))
  }
}
$before = @(Get-Content $applog -Tail 400 | Select-String 'Transcription completed in').Count
Chord; Start-Sleep -Seconds 2; Chord
$ok = $false
for ($i = 0; $i -lt 15; $i++) { Start-Sleep -Seconds 2; $after = @(Get-Content $applog -Tail 400 | Select-String 'Transcription completed in').Count; if ($after -gt $before) { $ok = $true; break } }
if (-not $ok) {
  if ($status -eq 'OK') { $status = 'REWARM' }
  $notes += 'hotkey self-test failed: restarting'
  Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3; Start-Process $exe; Start-Sleep -Seconds 20
  Chord; Start-Sleep -Seconds 2; Chord
}
"$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $status $($notes -join '; ') mains=$(MainCount) procs=$(@(Get-Process handy -ErrorAction SilentlyContinue).Count) hotkey=$ok" | Out-File -Append -Encoding utf8 $log
