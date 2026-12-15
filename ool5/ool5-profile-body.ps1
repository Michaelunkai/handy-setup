if (-not (Test-Ool5Kit)) { Write-Host 'ool: kit is incomplete - not starting (see the lines above)' -ForegroundColor Red; $global:LASTEXITCODE = 1; return 1 }
    $keys = 'OL_MODEL', 'OL_LLAMA_JSON', 'OL_ENGINE', 'OL_LEAN', 'OL_GUARD_PORT', 'OL_LLAMA_CFG', 'OL_SHIM_INNER', 'OL_NO_FALLBACK', 'OL_WARM_MIN'
    $prev = @{}; foreach ($k in $keys) { $prev[$k] = [Environment]::GetEnvironmentVariable($k, 'Process') }
    # ralp s2b (user: ool must begin ~10 s after sending): keep the engine WARM 120 min after ool exits (a cold 20 GB model load takes ~40 s); OOL5_WARM_MIN=<min> overrides, 0 = stop at exit
    if ($env:OOL5_WARM_MIN -match '^\d+$') { $env:OL_WARM_MIN = $env:OOL5_WARM_MIN } elseif (-not $env:OL_WARM_MIN) { $env:OL_WARM_MIN = '120' }   # user 15:27: keep WARM 120 min after exit (cold 20 GB load = 33-40 s)
    # in-run watchdog (started before the guard so its probes already run without CPU hogs): demotes CPU hogs,
    # keeps llama High, frees dwm's leaked VRAM - keeps the engine >= 60 tok/s while this ool session runs
    $wd = $null; if ($env:OOL5_GUARD -ne '0') { try { $wd = Start-Process powershell.exe -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'F:\backup\AI\aireb-tools\ool5-watchdog.ps1', '-ParentPid', $PID; Start-Sleep -Milliseconds 300 } catch { } }
    Write-OolTrace 'engine check: watchdog started'
    $tierJson = Select-Ool5Tier
    Write-OolTrace 'engine check: tier selected'
    $env:OL_MODEL = 'hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K'; $env:OL_LLAMA_JSON = $tierJson; $env:OL_ENGINE = 'llama'; $env:OL_NO_FALLBACK = '1'
    $env:OL_LEAN = '0'; if ($env:OOL5_LEAN -eq '1') { $env:OL_LEAN = '1' }; $env:OL_GUARD_PORT = '21466'
    try { Write-OolTrace 'engine check: ol lane'; ol @args }
    finally { if ($wd) { Set-Content -LiteralPath 'F:\backup\AI\aireb-tools\ool5-watchdog.stop' -Value 1; Write-OolTrace 'closing watchdog'; for ($wi = 0; $wi -lt 12 -and -not $wd.HasExited; $wi++) { Start-Sleep -Milliseconds 500; if ($wi % 2) { Write-OolTick 'closing watchdog' ([int](($wi + 1) / 2)) } }; Write-Host ''; if (-not $wd.HasExited) { Stop-Process -Id $wd.Id -Force -ErrorAction SilentlyContinue } }; foreach ($k in $keys) { [Environment]::SetEnvironmentVariable($k, $prev[$k], 'Process') } }
