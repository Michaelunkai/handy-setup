# ool mission - honest benchmark probe against the live llama-server (no engine restart).
# Usage: powershell -NoProfile -File ool-bench.ps1 -Label before -Runs 3 -Port 21449
param([string]$Label = 'run', [int]$Runs = 3, [int]$Port = 21449, [int]$Predict = 256, [int]$WaitIdleSec = 0)
$T = 'F:\backup\AI\aireb-tools'
$out = Join-Path $T "ool-mission-bench-$Label.json"
$prompt = 'You are a helpful coding assistant. Write a PowerShell 5.1 function that watches a folder for new log files, parses each line as JSON, collects the "level" field counts, and writes a summary CSV every 60 seconds. Include error handling and comments.'
function Test-Idle {
  try { $sl = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/slots" -TimeoutSec 3; $arr = $sl; if ($sl.PSObject.Properties['value']) { $arr = $sl.value }; return (@($arr | Where-Object { $_.is_processing }).Count -eq 0) } catch { return $false }
}
function Get-Vram { try { [int]((& nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>$null | Select-Object -First 1)) } catch { -1 } }
function Get-GpuUtil { try { [int]((& nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null | Select-Object -First 1)) } catch { -1 } }
$w = 0; while (-not (Test-Idle)) { if ($w -ge $WaitIdleSec) { Write-Host "engine still busy after $w s - aborting"; exit 2 }; Start-Sleep -Seconds 10; $w += 10 }
Add-Type -AssemblyName System.Net.Http
$hc = New-Object System.Net.Http.HttpClient; $hc.Timeout = [TimeSpan]::FromMinutes(10)
$results = @()
for ($i = 1; $i -le $Runs; $i++) {
  while (-not (Test-Idle)) { Start-Sleep -Seconds 10 }
  $v0 = Get-Vram; $os = Get-CimInstance Win32_OperatingSystem; $freeGB = [math]::Round($os.FreePhysicalMemory/1MB,1)
  $body = @{ prompt = $prompt; n_predict = $Predict; temperature = 0.7; cache_prompt = $false; ignore_eos = $true; stream = $true } | ConvertTo-Json
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $ttftMs = -1; $promptMs = -1; $predMs = -1; $promptN = -1; $predN = -1; $promptTps = -1; $predTps = -1
  try {
    $content = New-Object System.Net.Http.StringContent($body, [Text.Encoding]::UTF8, 'application/json')
    $resp = $hc.PostAsync("http://127.0.0.1:$Port/completion", $content).Result
    $stream = $resp.Content.ReadAsStreamAsync().Result
    $sr = New-Object IO.StreamReader($stream)
    while (-not $sr.EndOfStream) {
      $line = $sr.ReadLine()
      if ($line -notlike 'data:*') { continue }
      $js = $line.Substring(5).Trim(); if ($js -eq '[DONE]') { break }
      $o = $null; try { $o = $js | ConvertFrom-Json } catch { }
      if ($o -and $ttftMs -lt 0 -and $o.content) { $ttftMs = $sw.ElapsedMilliseconds }
      if ($o -and $o.stop -and $o.timings) { $promptN = $o.timings.prompt_n; $promptMs = $o.timings.prompt_ms; $predN = $o.timings.predicted_n; $predMs = $o.timings.predicted_ms; $promptTps = $o.timings.prompt_per_second; $predTps = $o.timings.predicted_per_second }
    }
  } catch { Write-Host "run $i error: $($_.Exception.Message)"; continue }
  $totalMs = $sw.ElapsedMilliseconds
  $v1 = Get-Vram; $gpu = Get-GpuUtil
  $r = [ordered]@{ run = $i; ttft_ms = $ttftMs; total_ms = $totalMs; prompt_n = $promptN; prompt_ms = [math]::Round($promptMs,0); prompt_tps = [math]::Round($promptTps,1); gen_n = $predN; gen_ms = [math]::Round($predMs,0); gen_tps = [math]::Round($predTps,1); vram_mib = $v1; gpu_util_pct = $gpu; free_ram_gb = $freeGB }
  $results += $r
  Write-Host ("run {0}: ttft {1} ms | prompt {2} tok @ {3} t/s | gen {4} tok @ {5} t/s | total {6} ms | vram {7} MiB" -f $i, $ttftMs, $promptN, $r.prompt_tps, $predN, $r.gen_tps, $totalMs, $v1)
}
$rec = [ordered]@{ label = $Label; time = (Get-Date).ToString('o'); port = $Port; predict = $Predict; runs = $results }
$rec | ConvertTo-Json -Depth 4 | Set-Content $out -Encoding UTF8
Write-Host "saved $out"