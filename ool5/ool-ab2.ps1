# ool mission - exclusive A/B round 2: build + ub + threads + moe matrix.
# Runs ONLY when no live ol session exists. Always restores the original engine.
$ErrorActionPreference = 'Continue'
$T = 'F:\backup\AI\aireb-tools'
$log = "$T\ool-mission-ab2.log"
$outJson = "$T\ool-mission-ab2.json"
$blob = 'F:\backup\windowsapps\installed\ollama\models\blobs\sha256-15de1f950864ffa55ab2dcfe1da06addb69cff87e83538afed2165024d329e05'
$exeOld = 'F:\backup\AI\llama-b13036-cuda13.5\llama-bench.exe'
$exeNew = 'F:\backup\AI\llama-b13171-cuda13.5\llama-bench.exe'
function L($s) { "$(Get-Date -f s) $s" | Add-Content $log }
function Test-SessionsAlive {
  foreach ($f in @(Get-ChildItem -LiteralPath "$T\ol-sessions" -File -ErrorAction SilentlyContinue)) { if (Get-Process -Id ([int]$f.Name) -ErrorAction SilentlyContinue) { return $true } }
  return $false
}
function Test-EngineIdle { try { $sl = Invoke-RestMethod -Uri 'http://127.0.0.1:21449/slots' -TimeoutSec 3; return (@($sl | Where-Object {$_.is_processing}).Count -eq 0) } catch { return $true } }
if (Test-Path $log) { Remove-Item $log -Force }
L 'ab2: waiting for a free window (no live sessions)'
$w = 0
while ($true) {
  if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { Start-Sleep -Seconds 90; if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { break } }
  Start-Sleep -Seconds 30; $w += 30
  if ($w -gt 14400) { L 'ab2: no free window in 4h - giving up'; exit 3 }
}
L 'ab2: window free - starting'
$origCmd = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Select-Object -First 1).CommandLine
$origExe = (Get-Process llama-server -ErrorAction SilentlyContinue | Select-Object -First 1).Path
L "ab2: original engine captured"
$results = @()
function Restore-Engine {
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 5
  if ($origCmd) {
    $exe = $origExe; $argstr = $origCmd
    if ($argstr -match '^"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $argstr = $Matches[2] }
    Start-Process -WindowStyle Hidden -FilePath $exe -ArgumentList $argstr -RedirectStandardError "$T\llama-server-ol.log" -RedirectStandardOutput "$T\llama-server-ol.out"
    L 'ab2: original engine respawned'
  }
}
try {
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 8
  for ($i = 0; $i -lt 24; $i++) { $vu = 0; try { $vu = [int]((& nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null | Select-Object -First 1)) } catch {}; if ($vu -lt 3000) { break }; Start-Sleep -Seconds 5 }
  L 'ab2: engine stopped, running matrix'
  $common = @('-m', $blob, '-fa', '1', '-ctk', 'q8_0', '-ctv', 'q8_0', '-ngl', '99', '-p', '512', '-n', '128', '-r', '2', '--no-warmup')
  $cases = @(
    @{ id = 'new-ub512-t7-m16';  exe = $exeNew; extra = @('--n-cpu-moe','16','-b','2048','-ub','512','-t','7') },
    @{ id = 'new-ub1024-t7-m16'; exe = $exeNew; extra = @('--n-cpu-moe','16','-b','2048','-ub','1024','-t','7') },
    @{ id = 'new-ub1024-t8-m16'; exe = $exeNew; extra = @('--n-cpu-moe','16','-b','2048','-ub','1024','-t','8') },
    @{ id = 'new-ub1024-t7-m14'; exe = $exeNew; extra = @('--n-cpu-moe','14','-b','2048','-ub','1024','-t','7') },
    @{ id = 'new-ub1024-t7-m12'; exe = $exeNew; extra = @('--n-cpu-moe','12','-b','2048','-ub','1024','-t','7') },
    @{ id = 'old-ub1024-t7-m16'; exe = $exeOld; extra = @('--n-cpu-moe','16','-b','2048','-ub','1024','-t','7') }
  )
  foreach ($c in $cases) {
    if (Test-SessionsAlive) { L "ab2: a session appeared - aborting before $($c.id)"; break }
    L "ab2: bench $($c.id)"
    $o = & $c.exe @common @($c.extra) 2>&1 | Out-String
    $pp = $null; $tg = $null
    foreach ($line in ($o -split "`n")) {
      if ($line -match 'pp512') { if ($line -match '\|\s*([0-9]+(?:\.[0-9]+)?)') { $pp = [double]$Matches[1] } }
      if ($line -match 'tg128') { if ($line -match '\|\s*([0-9]+(?:\.[0-9]+)?)') { $tg = [double]$Matches[1] } }
    }
    $results += [ordered]@{ case = $c.id; pp512_tps = $pp; tg128_tps = $tg }
    L "ab2: $($c.id) pp512=$pp tg128=$tg"
  }
} finally {
  Restore-Engine
}
[ordered]@{ time = (Get-Date).ToString('o'); results = $results } | ConvertTo-Json -Depth 4 | Set-Content $outJson -Encoding UTF8
L 'ab2: done'