. 'F:/backup/AI/AI-Rebuild/aireb-lanes.ps1'
. 'F:/backup/AI/aireb-tools/ool4-watchdog.ps1'
$ok = 0; $fail = 0
function T($name, $cond) { if ($cond) { $ok++; Write-Host "  ok  $name" -ForegroundColor Green } else { $fail++; Write-Host "  FAIL $name" -ForegroundColor Red } }
T 'Test-Ool4Kit' (Test-Ool4Kit)
T 'ool4' ($null -ne (Get-Command ool4 -ErrorAction SilentlyContinue))
T 'ol' ($null -ne (Get-Command ol -ErrorAction SilentlyContinue))
T 'ol2' ($null -ne (Get-Command ol2 -ErrorAction SilentlyContinue))
T 'oll' ($null -ne (Get-Command oll -ErrorAction SilentlyContinue))
T 'ollama' ($null -ne (Get-Command ollama -ErrorAction SilentlyContinue))
T 'Start-OolTuiTicker' ($null -ne (Get-Command Start-OolTuiTicker -ErrorAction SilentlyContinue))
T 'Stop-OolHeartbeat' ($null -ne (Get-Command Stop-OolHeartbeat -ErrorAction SilentlyContinue))
T 'Write-OolTrace' ($null -ne (Get-Command Write-OolTrace -ErrorAction SilentlyContinue))
T 'Write-OolTick' ($null -ne (Get-Command Write-OolTick -ErrorAction SilentlyContinue))
T 'Test-Ool4Kit' (Test-Ool4Kit)
Write-Host "`n$ok ok, $fail fail"