# ool4-verify.ps1 - end-to-end verification of the ool4 kit
$ErrorActionPreference = 'Continue'
. 'F:/backup/AI/AI-Rebuild/aireb-lanes.ps1'
. 'F:/backup/AI/aireb-tools/ool4-watchdog.ps1'

$failures = @()

# --- Test 1: Test-Ool4Kit returns true
if (-not (Test-Ool4Kit)) { $failures += 'Test-Ool4Kit returned false' }
else { Write-Host 'PASS: Test-Ool4Kit' -ForegroundColor Green }

# --- Test 2: Start-Ool4Watchdog starts and responds
$wd = Start-Ool4Watchdog -Model 'ollama-cloud/claude-opus-4-5-20251101' -Engine 'claude' -Port 4016
if (-not $wd) { $failures += 'Start-Ool4Watchdog returned null' }
else {
    Start-Sleep -Seconds 2
    $ok = Test-Ool4Guard -Port 4016 -TimeoutMs 3000
    if ($ok) { Write-Host 'PASS: watchdog started and guard responds' -ForegroundColor Green }
    else { $failures += 'guard not responding after start' }
    Stop-Ool4Watchdog -Watchdog $wd
}

# --- Test 3: Resolve-Ool4Model returns a model name
$m = Resolve-Ool4Model -Engine 'claude'
if ($m) { Write-Host "PASS: Resolve-Ool4Model -> $m" -ForegroundColor Green }
else { $failures += 'Resolve-Ool4Model returned null' }

# --- Test 4: Get-Ool4Status returns status
$s = Get-Ool4Status
if ($s) { Write-Host "PASS: Get-Ool4Status -> $($s | ConvertTo-Json -Compress)" -ForegroundColor Green }
else { $failures += 'Get-Ool4Status returned null' }

# --- Test 5: ool4 function exists and is callable
if (Get-Command ool4 -ErrorAction SilentlyContinue) { Write-Host 'PASS: ool4 function exists' -ForegroundColor Green }
else { $failures += 'ool4 function not found' }

# --- Summary
if ($failures.Count -eq 0) {
    Write-Host "`nALL TESTS PASSED" -ForegroundColor Green
} else {
    Write-Host "`nFAILURES:" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
}