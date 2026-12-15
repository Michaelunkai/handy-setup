# floor 66 on the short empty-context probe: real ool generation runs ~10% below the probe (box5test2: probe 64 -> real 58),
    # so the probe must clear 66 for real work to stay >= 60. Tier 4 (-t 8) measured 7-19 tok/s: dropped from the ladder.
    $T = 'F:\backup\AI\aireb-tools'; $tf = "$T\ool5-tier.txt"; $max = 3; $floor = 66
    $model = 'hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K'
    $tier = 1; try { $tier = [int](Get-Content -LiteralPath $tf -ErrorAction Stop | Select-Object -First 1) } catch { }
    if ($tier -lt 1 -or $tier -gt $max) { $tier = 1 }
    if ($env:OOL4_GUARD -eq '0') { return "$T\ool4-llama-t$tier.json" }
    # 2026-12-07 FAST PATH (ool must begin within 10 s): the engine on the saved tier already serves this model with this tier's args and was
    # proven >= floor in the last 10 minutes (the watchdog keeps it fast while ool runs) -> no dwm restart, no 3 probe generations, return now.
    try {
        $cf = "$T\ool5-lastok.json"; $jf = "$T\ool4-llama-t$tier.json"
        if (Test-Path -LiteralPath $cf) {
            $ok = Get-Content -LiteralPath $cf -Raw | ConvertFrom-Json
            if ([int]$ok.tier -eq $tier -and ((Get-Date) - [datetime]$ok.time).TotalSeconds -lt 3600 -and [double]$ok.tps -ge $floor) {
                $lc0 = Get-Content -LiteralPath $jf -Raw | ConvertFrom-Json; $lp0 = [int]$lc0.port
                $cl0 = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match "--port $lp0( |$)" } | Select-Object -First 1).CommandLine
                # ralp 2317 box6 (measured: 'ok' took 13 s): the saved engine is the SAME process the last session used (port + args + model), so the ~20 GB weights are already resident. Probing it before the first prompt costs 3-6 s of pure waiting - skip the probe when the cache is fresh (<10 min) and trust it; the in-run watchdog re-proves the speed while ool runs. A stale cache (>10 min) still gets the 1-probe check.
                if ($cl0 -and $cl0.Contains($model) -and (Test-Ool4SameArgs $cl0 $lc0)) {
                    # ralp s2b + box6 (measured: 'ok' took 13 s): proven <1 h ago + same engine/args. Proven <10 min ago = the SAME process the last session used, weights already resident -> NO probe at all, start now (the in-run watchdog re-proves the speed while ool runs). A stale cache (>10 min) gets ONE 48-token probe (~1 s) so a slowed engine (dwm leak, CPU hog) still falls to the full ladder; a busy one (another ool session) is kept as is.
                    $q0 = if (((Get-Date) - [datetime]$ok.time).TotalSeconds -lt 600) { -1 } else { Get-Ool4Tps -Port $lp0 -Tokens 48 }
                    if ($q0 -lt 0 -or $q0 -ge $floor) {
                        if ($q0 -ge $floor) { try { @{ tier = $tier; tps = $q0; time = (Get-Date).ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath $cf } catch { } }
                        Write-Host ("ool: engine tier {0} {1} - start now" -f $tier, $(if ($q0 -ge $floor) { "proven {0:N1} tok/s" -f $q0 } else { "cached (fresh, same engine) - not probed" })) -ForegroundColor DarkGray
                        return $jf
                    }
                }
            }
        }
    } catch { }
    # ralp s3 box 6 (user: ool must answer ~10 s after sending): the probe ladder below restarts the 20 GB engine per tier (~40 s each,
    # measured 81 s to answer 'ok'). Default now: reuse ANY loaded tier engine at once; cold = free dwm VRAM, start the saved tier, no probes.
    # The in-run watchdog keeps the speed up while ool runs. OOL4_LADDER=1 = the old full probe ladder.
    if ($env:OOL4_LADDER -ne '1') {
        $run = @(Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | ForEach-Object { $_.CommandLine })
        # ralp s#2: loop variable is $tn - '$t' IS '$T' in PowerShell (case-insensitive) and clobbered the tools folder -> null exe, 15 min hang
        foreach ($tn in @(@($tier) + @(1..$max | Where-Object { $_ -ne $tier }))) {
            $jt = "$T\ool4-llama-t$tn.json"; try { $lct = Get-Content -LiteralPath $jt -Raw -ErrorAction Stop | ConvertFrom-Json } catch { continue }
            $hit = $run | Where-Object { $_ -and $_ -match "--port $([int]$lct.port)( |$)" -and $_.Contains($model) -and (Test-Ool4SameArgs $_ $lct) } | Select-Object -First 1
            if ($hit) { Set-Content -LiteralPath $tf -Value $tn; Write-Host ("ool: engine tier {0} already loaded - start now" -f $tn) -ForegroundColor DarkGray; if ($TpsProbe) { $TpsProbe.TaskArgs = @([int]$lct.port, 128) }; return $jt }
        }
        if (Invoke-Ool4VramReclaim) { $tier = 1 }
        $jt = "$T\ool4-llama-t$tier.json"; Write-Host ("ool: starting engine tier {0}..." -f $tier) -ForegroundColor DarkGray
        Stop-Ool4Engine; if (Start-Ool4Engine $jt $model $TpsProbe) { Set-Content -LiteralPath $tf -Value $tier; return $jt }
        Write-Host "ool: tier $tier engine did not start - trying the ladder" -ForegroundColor Yellow
    }
    # free leaked dwm VRAM first; a freshly freed card runs tier 1 (fastest), so start the ladder there
    if (Invoke-Ool4VramReclaim) { $tier = 1; Stop-Ool4Engine }
    $best = $tier; $bestTps = -1; $reclaimed = $false
    for ($n = 0; $n -lt $max; $n++) {
        $j = "$T\ool4-llama-t$tier.json"; $lc = Get-Content -LiteralPath $j -Raw | ConvertFrom-Json; $lp = [int]$lc.port
        # reuse a running engine only if it serves this model with exactly this tier's args
        $cl = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match "--port $lp( |$)" } | Select-Object -First 1).CommandLine
        $same = $cl -and $cl.Contains($model) -and (Test-Ool4SameArgs $cl $lc)
        if (-not $same) {
            Write-Host ("ool: speed guard - starting engine tier {0} ({1})..." -f $tier, (Split-Path $j -Leaf)) -ForegroundColor DarkGray
            Stop-Ool4Engine
            if (-not (Start-Ool4Engine $j $model $TpsProbe)) { Write-Host "ool: tier $tier engine did not start" -ForegroundColor Yellow; $tier = $tier % $max + 1; continue }
        }
        $a = Get-Ool4Tps -Port $lp; if ($a -lt 0) { Write-Host "ool: engine busy - keeping tier $tier" -ForegroundColor DarkGray; Set-Content -LiteralPath $tf -Value $tier; return $j }
        # first generation on a fresh engine is a fast outlier: judge by the slower of gens 2 and 3
        $b = Get-Ool4Tps -Port $lp; $c = Get-Ool4Tps -Port $lp
        $tps = @(@($b, $c) | Where-Object { $_ -ge 0 }); $tps = if ($tps.Count) { ($tps | Measure-Object -Minimum).Minimum } else { $a }
        if ($tps -lt $floor -and -not $reclaimed -and (Get-Ool4DwmVram) -ge 800) {
            $reclaimed = $true
            if (Invoke-Ool4VramReclaim -Force) { Write-Host ("ool: engine {0:N1} tok/s (< {1}) - freed dwm VRAM, restarting tier {2}" -f $tps, $floor, $tier) -ForegroundColor Yellow; Stop-Ool4Engine; Start-Sleep -Seconds 8; $n--; continue }
        }
        # a reading far below the floor right after a dwm restart / engine start is a settle artefact: settle and re-probe this tier once
        if ($tps -ge 0 -and $tps -lt 40) { Start-Sleep -Seconds 8; $null = Get-Ool4Tps -Port $lp; $r2 = Get-Ool4Tps -Port $lp; if ($r2 -gt $tps) { $tps = $r2 } }
        if ($tps -gt $bestTps) { $bestTps = $tps; $best = $tier }
        if ($tps -ge $floor) {
            try { @{ tier = $tier; tps = $tps; time = (Get-Date).ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath "$T\ool5-lastok.json" } catch { }
            Set-Content -LiteralPath $tf -Value $tier
            if ($TpsProbe) { $TpsProbe.TaskArgs = @([int]$lp, [int]$tps) }
            Write-Host ("ool: engine {0:N1} tok/s (>= {1}, tier {2})" -f $tps, $floor, $tier) -ForegroundColor DarkGray
            return $j
        }
        Write-Host ("ool: engine measured {0:N1} tok/s (< {1}) on tier {2} - restarting on tier {3}" -f $tps, $floor, $tier, ($tier % $max + 1)) -ForegroundColor Yellow
        $tier = $tier % $max + 1
    }
    # no tier reached the floor this time: use the fastest one measured (ol restarts it if needed)
    Set-Content -LiteralPath $tf -Value $best
    if ($TpsProbe) { $TpsProbe.TaskArgs = @([int]$lp, [int]$bestTps) }
    Write-Host ("ool: no tier reached {0} tok/s now (best {1:N1} on tier {2}) - using tier {2}" -f $floor, $bestTps, $best) -ForegroundColor Yellow
    return "$T\ool4-llama-t$best.json"
