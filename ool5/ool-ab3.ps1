# ool mission - A/B round 3: live-server probe matrix (spec decoding arms) on port 21499.
# Chained: waits for ab2 to finish first. Runs ONLY when no live ol session exists. Always restores the original engine.
$ErrorActionPreference = 'Continue'
$T = 'F:\backup\AI\aireb-tools'
$log = "$T\ool-mission-ab3.log"
$outJson = "$T\ool-mission-ab3.json"
$blob = 'F:\backup\windowsapps\installed\ollama\models\blobs\sha256-15de1f950864ffa55ab2dcfe1da06addb69cff87e83538afed2165024d329e05'
$srv = 'F:\backup\AI\llama-b13171-cuda13.5\llama-server.exe'
$mtpQ4 = 'F:\backup\AI\aireb-tools\mtp-Qwen4-35B-A3B-Uncensored-Q4_K_M.gguf'
$mtpQ8 = 'F:\backup\AI\aireb-tools\mtp-Qwen4-35B-A3B-Uncensored-Q8_0.gguf'
function L($s) { "$(Get-Date -f s) $s" | Add-Content $log }
function Test-SessionsAlive {
  foreach ($f in @(Get-ChildItem -LiteralPath "$T\ol-sessions" -File -ErrorAction SilentlyContinue)) { if (Get-Process -Id ([int]$f.Name) -ErrorAction SilentlyContinue) { return $true } }
  return $false
}
function Test-EngineIdle { try { $sl = Invoke-RestMethod -Uri 'http://127.0.0.1:21449/slots' -TimeoutSec 3; return (@($sl | Where-Object {$_.is_processing}).Count -eq 0) } catch { return $true } }
if (Test-Path $log) { Remove-Item $log -Force }
# chain behind ab2
$w = 0
while (-not (Test-Path "$T\ool-mission-ab2.json")) { Start-Sleep -Seconds 60; $w += 60; if ($w -gt 14400) { L 'ab3: ab2 never landed - giving up'; exit 3 } }
L 'ab3: ab2 done; waiting for a free window'
$w = 0
while ($true) {
  if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { Start-Sleep -Seconds 90; if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { break } }
  Start-Sleep -Seconds 30; $w += 30
  if ($w -gt 14400) { L 'ab3: no free window in 4h - giving up'; exit 3 }
}
$origCmd = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Select-Object -First 1).CommandLine
$origExe = (Get-Process llama-server -ErrorAction SilentlyContinue | Select-Object -First 1).Path
L 'ab3: original engine captured'
function Restore-Engine {
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 5
  if ($origCmd) {
    $exe = $origExe; $argstr = $origCmd
    if ($argstr -match '^"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $argstr = $Matches[2] }
    Start-Process -WindowStyle Hidden -FilePath $exe -ArgumentList $argstr -RedirectStandardError "$T\llama-server-ol.log" -RedirectStandardOutput "$T\llama-server-ol.out"
    L 'ab3: original engine respawned'
  }
}
$ub = '1024'; try { $ab2 = Get-Content "$T\ool-mission-ab2.json" -Raw | ConvertFrom-Json; $best = $ab2.results | Sort-Object -Descending pp512_tps | Select-Object -First 1; if ($best.case -match 'ub(\d+)') { $ub = $Matches[1] } } catch { }
L "ab3: using ub=$ub from ab2 winner"
$base = @('--model', $blob, '--alias', 'ab3', '--port', '21499', '--no-repack', '--load-mode', 'none', '-tb', '8', '--host', '127.0.0.1', '--no-webui', '--metrics', '--offline', '-c', '32768', '-np', '1', '--cache-type-k', 'q8_0', '--cache-type-v', 'q8_0', '--flash-attn', 'on', '-b', '2048', '-ub', $ub, '-t', '7', '--prio', '0', '-ngl', '99', '--n-cpu-moe', '16', '-fitt', '1536', '--jinja')
$arms = @(
  @{ id = 'base-ngram';    extra = @('--spec-type', 'ngram-mod') },
  @{ id = 'mtp-builtin-d2'; extra = @('--spec-type', 'draft-mtp', '--spec-draft-n-max', '2') },
  @{ id = 'mtp-q8-d1';     extra = @('-md', $mtpQ8, '--spec-type', 'draft-mtp', '--spec-draft-n-max', '1') },
  @{ id = 'mtp-q8-d2';     extra = @('-md', $mtpQ8, '--spec-type', 'draft-mtp', '--spec-draft-n-max', '2', '-ctkd', 'q8_0', '-ctvd', 'q8_0') },
  @{ id = 'mtp-q4-d2';     extra = @('-md', $mtpQ4, '--spec-type', 'draft-mtp', '--spec-draft-n-max', '2', '-ctkd', 'q8_0', '-ctvd', 'q8_0') }
)
$results = @()
function Stop-ProbeServer { Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match '--port 21499' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Start-Sleep -Seconds 6 }
try {
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 8
  for ($i = 0; $i -lt 24; $i++) { $vu = 0; try { $vu = [int]((& nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null | Select-Object -First 1)) } catch {}; if ($vu -lt 3000) { break }; Start-Sleep -Seconds 5 }
  foreach ($arm in $arms) {
    if (Test-SessionsAlive) { L "ab3: a session appeared - aborting before $($arm.id)"; break }
    L "ab3: starting arm $($arm.id)"
    $elog = "$T\ool-ab3-$($arm.id).log"
    $la = $base + @($arm.extra)
    $p = Start-Process -PassThru -WindowStyle Hidden -FilePath $srv -ArgumentList $la -RedirectStandardError $elog -RedirectStandardOutput "$T\ool-ab3-$($arm.id).out"
    $ok = $false; for ($i = 0; $i -lt 360 -and -not $p.HasExited; $i++) { try { if ((Invoke-RestMethod 'http://127.0.0.1:21499/health' -TimeoutSec 2).status -eq 'ok') { $ok = $true; break } } catch { }; Start-Sleep -Milliseconds 500 }
    if (-not $ok) { L "ab3: arm $($arm.id) FAILED TO START (see $elog)"; $results += [ordered]@{ arm = $arm.id; error = 'no-start' }; Stop-ProbeServer; continue }
    # dmon capture during the bench for the clock-drop check (first arm only)
    $dmon = $null
    if ($arm.id -eq 'base-ngram') { $dmon = Start-Process -PassThru -WindowStyle Hidden -FilePath nvidia-smi -ArgumentList 'dmon','-s','pucm','-d','1','-c','60' -RedirectStandardOutput "$T\ool-ab3-dmon.txt" }
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$T\ool-bench.ps1" -Label "ab3-$($arm.id)" -Runs 2 -Port 21499 -WaitIdleSec 60 | Out-Null
    if ($dmon) { Stop-Process -Id $dmon.Id -Force -ErrorAction SilentlyContinue }
    $bj = "$T\ool-mission-bench-ab3-$($arm.id).json"
    $gen = $null; $ttft = $null; $pp = $null
    if (Test-Path $bj) { $r = Get-Content $bj -Raw | ConvertFrom-Json; $gen = ($r.runs | Measure-Object gen_tps -Average).Average; $ttft = ($r.runs | Measure-Object ttft_ms -Average).Average; $pp = ($r.runs | Measure-Object prompt_tps -Average).Average }
    $acc = $null; try { $al = Get-Content $elog -Raw; $m = [regex]::Matches($al, 'accept[^\n]*?([0-9]+\.?[0-9]*)\s*%'); if ($m.Count) { $acc = $m[$m.Count-1].Groups[1].Value } } catch { }
    $results += [ordered]@{ arm = $arm.id; gen_tps_avg = [math]::Round($gen,1); ttft_ms_avg = [math]::Round($ttft,0); prompt_tps_avg = [math]::Round($pp,1); draft_accept_pct = $acc }
    L "ab3: $($arm.id) gen=$([math]::Round($gen,1)) ttft=$([math]::Round($ttft,0))ms pp=$([math]::Round($pp,1)) accept=$acc"
    Stop-ProbeServer
  }
} finally {
  Stop-ProbeServer
  Restore-Engine
}
[ordered]@{ time = (Get-Date).ToString('o'); ub = $ub; results = $results } | ConvertTo-Json -Depth 4 | Set-Content $outJson -Encoding UTF8
L 'ab3: done'