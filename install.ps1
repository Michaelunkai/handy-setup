# Handy STT permanent setup for Windows - one line:
#   irm https://raw.githubusercontent.com/Michaelunkai/handy-setup/main/install.ps1 | iex
$ErrorActionPreference = 'Stop'
$raw = 'https://raw.githubusercontent.com/Michaelunkai/handy-setup/main'
$dir = Join-Path $env:LOCALAPPDATA 'handy-setup'
New-Item -ItemType Directory -Force $dir | Out-Null
Write-Host 'Handy STT permanent setup' -ForegroundColor Cyan
$exe = Join-Path $env:LOCALAPPDATA 'Handy\handy.exe'
if (-not (Test-Path $exe)) {
  Write-Host 'Handy not found - installing...'
  if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget install --id cjpais.Handy --accept-source-agreements --accept-package-agreements --silent
  } else {
    $setup = Join-Path $env:TEMP 'Handy_0.10.3_x64-setup.exe'
    Invoke-WebRequest 'https://github.com/cjpais/Handy/releases/download/v0.10.3/Handy_0.10.3_x64-setup.exe' -OutFile $setup
    Start-Process $setup -Wait
  }
  Start-Sleep -Seconds 5
}
if (-not (Test-Path $exe)) { Write-Warning 'Handy still not found - finish its installation, then re-run this script.'; return }
foreach ($f in 'handy-guard.ps1','handy-lang.ps1','handy-guard-all.ps1','handy-warmup.ps1') {
  Invoke-WebRequest "$raw/scripts/$f" -OutFile (Join-Path $dir $f)
}
[Environment]::SetEnvironmentVariable('HANDY_DISABLE_UPDATER','1','User')
$cfg = Join-Path $env:APPDATA 'com.pais.handy'
$settings = Join-Path $cfg 'settings_store.json'
$modelDir = Join-Path $cfg 'models\handy-computer\whisper-large-v3-turbo-gguf'
$model = Join-Path $modelDir 'whisper-large-v3-turbo-Q8_0.gguf'Get-Process handy -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep -Seconds 3
Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2
if (-not (Test-Path $settings)) { New-Item -ItemType Directory -Force $cfg | Out-Null; '{"settings":{}}' | Set-Content -Encoding utf8 $settings }
Copy-Item $settings "$settings.bak-$(Get-Date -Format yyyyMMdd-HHmmss)" -Force -ErrorAction SilentlyContinue
$t = [IO.File]::ReadAllText($settings)
$t = ([regex]'"selected_model"\s*:\s*"[^"]*"').Replace($t, '"selected_model": "handy-computer/whisper-large-v3-turbo-gguf/whisper-large-v3-turbo-Q8_0.gguf"', 1)
$t = ([regex]'"spoken_languages"\s*:\s*\[[^\]]*\]').Replace($t, '"spoken_languages": ["en"]', 1)
$t = ([regex]'"selected_language"\s*:\s*"[^"]*"').Replace($t, '"selected_language": "en"', 1)
$t = ([regex]'"app_language"\s*:\s*"[^"]*"').Replace($t, '"app_language": "en-US"', 1)
$t = ([regex]'"model_unload_timeout"\s*:\s*"[^"]*"').Replace($t, '"model_unload_timeout": "never"', 1)
$t = ([regex]'"reliable_paste"\s*:\s*(true|false)').Replace($t, '"reliable_paste": true', 1)
$t = ([regex]'"paste_method"\s*:\s*"[^"]*"').Replace($t, '"paste_method": "ctrl_v"', 1)
$t = ([regex]'"onboarding_completed"\s*:\s*(true|false)').Replace($t, '"onboarding_completed": true', 1)
[IO.File]::WriteAllText($settings, $t)
if (-not (Test-Path $model)) {
  New-Item -ItemType Directory -Force $modelDir | Out-Null
  Write-Host 'Downloading whisper-large-v3-turbo Q8_0 (845 MB)...'
  Invoke-WebRequest 'https://huggingface.co/handy-computer/whisper-large-v3-turbo-gguf/resolve/main/whisper-large-v3-turbo-Q8_0.gguf' -OutFile $model
}
$startup = [Environment]::GetFolderPath('Startup')
$cmd = Join-Path $startup '_handy-warmup.cmd'
Set-Content -Path $cmd -Encoding ascii -Value "@echo off`r`npowershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\handy-warmup.ps1`""
$vbs = Join-Path $startup 'handy-warmup-hidden.vbs'
Set-Content -Path $vbs -Encoding ascii -Value "Option Explicit`r`nDim sh`r`nSet sh = CreateObject(`"WScript.Shell`")`r`nsh.Run `"cmd.exe /c `" & Chr(34) & `"$cmd`" & Chr(34), 0, False"
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$dir\handy-guard-all.ps1`""
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(2) -RepetitionInterval (New-TimeSpan -Minutes 15)
Register-ScheduledTask -TaskName 'HandyGuard' -Action $action -Trigger $trigger -Force | Out-Null
& (Join-Path $dir 'handy-guard-all.ps1')
Write-Host 'Done. Press your hotkey, speak, press it again - the text is pasted into the focused window.' -ForegroundColor Green
