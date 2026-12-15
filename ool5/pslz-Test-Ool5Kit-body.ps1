# 2026-12-14 SELF-HEAL: F:\backup once lost the whole kit (tools dir, tier files, engine, model) and ool spewed 40 red errors.
    # Missing piece -> ool-repair.ps1 (F: copy, else the C:\Users\Admin\.local\bin copy) restores it; still missing -> $false.
    $T = 'F:\backup\AI\aireb-tools'
    $kit = @('F:\backup\AI\AI-Rebuild\aireb-lanes.ps1', "$T\ool4-llama-t1.json", "$T\ool4-llama-t2.json", "$T\ool4-llama-t3.json", "$T\ol-shim.cjs", "$T\ol-shim-guard.cjs", "$T\ol-mcp.json", "$T\ool4-watchdog.ps1", 'F:\backup\AI\llama-b13036-cuda13.5\llama-server.exe')
    $miss = @($kit | Where-Object { -not (Test-Path -LiteralPath $_) })
    $blob = $null; try { $blob = Get-Ool4Blob 'hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K' } catch { }
    if (-not $blob -or -not (Test-Path -LiteralPath $blob)) { $miss += 'model blob' }
    if ($miss -contains 'model blob') {
        Write-Host "ool5: the Q2_K model is not pulled yet - run: ollama pull hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K" -ForegroundColor Yellow
        return $false
    }
    if (-not $miss.Count) { return $true }
    Write-Host ('ool: kit incomplete (' + (($miss | ForEach-Object { Split-Path $_ -Leaf }) -join ', ') + ') - self-repair...') -ForegroundColor Yellow
    $rp = "$T\ool-repair.ps1"; if (-not (Test-Path -LiteralPath $rp)) { $rp = Join-Path $env:USERPROFILE '.local\bin\ool-repair.ps1' }
    if (-not (Test-Path -LiteralPath $rp)) { $rp = 'C:\Users\Admin\.local\bin\ool-repair.ps1' }
    if (Test-Path -LiteralPath $rp) { & powershell -NoProfile -ExecutionPolicy Bypass -File $rp | Out-Host; return ($LASTEXITCODE -eq 0) }
    Write-Host 'ool: ool-repair.ps1 not found anywhere - cannot self-repair' -ForegroundColor Red; return $false
