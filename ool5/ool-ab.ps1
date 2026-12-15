# ool mission - exclusive A/B benchmark. Runs ONLY when no live ol session exists.
# Always restores the original engine afterwards. Writes ool-mission-ab.json + .log
$ErrorActionPreference = 'Continue'
$T = 'F:\backup\AI\aireb-tools'
$log = "$T\ool-mission-ab.log"
$outJson = "$T\ool-mission-ab.json"
$blob = 'F:\backup\windowsapps\installed\ollama\models\blobs\sha256-15de1f950864ffa55ab2dcfe1da06addb69cff87e83538afed2165024d329e05'
$exeOld = 'F:\backup\AI\llama-b13036-cuda13.5\llama-bench.exe'
$exeNew = 'F:\backup\AI\llama-b13171-cuda13.5\llama-bench.exe'
$srvNew = 'F:\backup\AI\llama-b13171-cuda13.5\llama-server.exe'
$mtp = 'F:\backup\AI\aireb-tools\mtp-Qwen4-35B-A3B-Uncensored-Q4_K_M.gguf'
function L($s) { "$(Get-Date -f s) $s" | Add-Content $log }
function Test-SessionsAlive {
  foreach ($f in @(Get-ChildItem -LiteralPath "$T\ol-sessions" -File -ErrorAction SilentlyContinue)) { if (Get-Process -Id ([int]$f.Name) -ErrorAction SilentlyContinue) { return $true } }
  return $false
}
function Test-EngineIdle { try { $sl = Invoke-RestMethod -Uri 'http://127.0.0.1:21449/slots' -TimeoutSec 3; return (@($sl | Where-Object {$_.is_processing}).Count -eq 0) } catch { return $true } }
L 'ab: waiting for a free window (no live sessions)'
$w = 0
while ($true) {
  if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { Start-Sleep -Seconds 90; if (-not (Test-SessionsAlive) -and (Test-EngineIdle)) { break } }
  Start-Sleep -Seconds 30; $w += 30
  if ($w -gt 14400) { L 'ab: no free window in 4h - giving up'; exit 3 }
}
L 'ab: window free - starting'
$origCmd = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | Select-Object -First 1).CommandLine
$origExe = (Get-Process llama-server -ErrorAction SilentlyContinue | Select-Object -First 1).Path
L "ab: original engine: $origCmd"
$results = @()
function Restore-Engine {
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 5
  if ($origCmd) {
    L 'ab: restoring original engine'
    $exe = $origExe; $argstr = $origCmd
    # strip the quoted exe path prefix
    if ($argstr -match '^"([^"]+)"\s*(.*)$') { $exe = $Matches[1]; $argstr = $Matches[2] }
    Start-Process -WindowStyle Hidden -FilePath $exe -ArgumentList $argstr -RedirectStandardError "$T\llama-server-ol.log" -RedirectStandardOutput "$T\llama-server-ol.out"
    L 'ab: original engine respawned'
  }
}
try {
  # stop the engine for exclusive GPU
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 8
  for ($i = 0; $i -lt 24; $i++) { $vu = 0; try { $vu = [int]((& nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null | Select-Object -First 1)) } catch {}; if ($vu -lt 3000) { break }; Start-Sleep -Seconds 5 }
  L 'ab: engine stopped, running llama-bench matrix'
  $common = @('-m', $blob, '-fa', '1', '-ctk', 'q8_0', '-ctv', 'q8_0', '-ngl', '99', '--n-cpu-moe', '16', '-p', '512', '-n', '128', '-r', '2', '--no-warmup')
  $cases = @(
    @{ id = 'old-ub256-t7';  exe = $exeOld; extra = @('-b','2048','-ub','256','-t','7') },
    @{ id = 'old-ub1024-t7'; exe = $exeOld; extra = @('-b','2048','-ub','1024','-t','7') },
    @{ id = 'old-ub2048-t7'; exe = $exeOld; extra = @('-b','2048','-ub','2048','-t','7') },
    @{ id = 'old-ub2048-t8'; exe = $exeOld; extra = @('-b','2048','-ub','2048','-t','8') },
    @{ id = 'new-ub2048-t7'; exe = $exeNew; extra = @('-b','2048','-ub','2048','-t','7') },
    @{ id = 'new-ub2048-t8'; exe = $exeNew; extra = @('-b','2048','-ub','2048','-t','8') }
  )
  foreach ($c in $cases) {
    if (Test-SessionsAlive) { L "ab: a session appeared - aborting before $($c.id)"; break }
    L "ab: bench $($c.id)"
    $o = & $c.exe @common @($c.extra) 2>&1 | Out-String
    $o | Add-Content $log
    $pp = $null; $tg = $null
    foreach ($line in ($o -split "`n")) {
      if ($line -match 'pp512.*\|\s*([0-9.]+)\s*\+\-') { $pp = [double]$Matches[1] }
      if ($line -match 'tg128.*\|\s*([0-9.]+)\s*\+\-') { $tg = [double]$Matches[1] }
    }
    $results += [ordered]@{ case = $c.id; pp512_tps = $pp; tg128_tps = $tg }
    L "ab: $($c.id) pp512=$pp tg128=$tg"
  }
} finally {
  Restore-Engine
}
[ordered]@{ time = (Get-Date).ToString('o'); results = $results; original_cmdline = $origCmd } | ConvertTo-Json -Depth 4 | Set-Content $outJson -Encoding UTF8
L 'ab: done'