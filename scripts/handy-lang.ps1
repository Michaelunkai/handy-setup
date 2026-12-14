# Enforces English-only for Handy (settings and app language). Log: %LOCALAPPDATA%\handy-lang.log
$ErrorActionPreference = 'SilentlyContinue'
$log = Join-Path $env:LOCALAPPDATA 'handy-lang.log'
$settings = Join-Path $env:APPDATA 'com.pais.handy\settings_store.json'
$exe = Join-Path $env:LOCALAPPDATA 'Handy\handy.exe'
$t = [IO.File]::ReadAllText($settings)
$bad = @()
if ($t -notmatch '"selected_language"\s*:\s*"en"') { $bad += 'selected_language' }
if ($t -notmatch '"app_language"\s*:\s*"en-US"') { $bad += 'app_language' }
if ($t -notmatch '"spoken_languages"\s*:\s*\[\s*"en"\s*\]') { $bad += 'spoken_languages' }
if ($bad.Count -eq 0) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ok already english" | Out-File -Append -Encoding utf8 $log; return }
Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2
Copy-Item $settings "$settings.bak-$(Get-Date -Format yyyyMMdd-HHmmss)" -Force
$n = $t
$n = ([regex]'"selected_language"\s*:\s*"[^"]*"').Replace($n, '"selected_language": "en"', 1)
$n = ([regex]'"app_language"\s*:\s*"[^"]*"').Replace($n, '"app_language": "en-US"', 1)
$n = ([regex]'"spoken_languages"\s*:\s*\[[^\]]*\]').Replace($n, '"spoken_languages": ["en"]', 1)
[IO.File]::WriteAllText($settings, $n)
Start-Process $exe
"$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') fixed: $($bad -join ',')" | Out-File -Append -Encoding utf8 $log