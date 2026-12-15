$ErrorActionPreference = 'Continue'
$exe   = 'F:\backup\AI\llama-b13036-cuda13.5\llama-server.exe'
$model = 'F:\backup\windowsapps\installed\ollama\models\blobs\sha256-8821e1198a55f978f5daf140220c684e2c553bb5e99ae2d7a4b766784cb1e7b5'
$port  = 21460
$res   = 'F:\backup\AI\aireb-tools\ool5-sweep-results.json'
$logd  = 'F:\backup\AI\aireb-tools\sweep-logs'
New-Item -ItemType Directory -Force -Path $logd | Out-Null
Set-Content -LiteralPath $res -Value '[' -NoNewline
$first = $true

$common = @('--no-repack','--load-mode','none','-tb','8','--host','127.0.0.1','--no-webui','--offline','-np','1',
            '--cache-type-k','q8_0','--cache-type-v','q8_0','--flash-attn','on','-t','7','--prio','0','-ngl','99',
            '--jinja','--spec-type','ngram-mod','--checkpoint-min-step','1024')

$cfgs = @(
  @{n='A_base';           c=32768; ub=256;  b=2048; moe=16; fitt=1536},
  @{n='B_ub2048';         c=32768; ub=2048; b=4096; moe=16; fitt=1536},
  @{n='C_ub2048_moe14';   c=32768; ub=2048; b=4096; moe=14; fitt=1024},
  @{n='D_ub2048_moe12';   c=32768; ub=2048; b=4096; moe=12; fitt=768},
  @{n='E_moe14_c16k';     c=16384; ub=2048; b=4096; moe=14; fitt=1024},
  @{n='F_moe13_c16k_ub1k';c=16384; ub=1024; b=2048; moe=13; fitt=1024}
)

$longPrompt = ('The quick brown fox jumps over the lazy dog while a copper kettle boils on the stove and a distant train rolls through the valley. ' * 70)
$promptA = 'Explain in detail how a database index works internally, including B-trees, page layout, and why write amplification happens.'
$promptB = 'Describe the water cycle step by step and explain how each stage depends on the previous one in a closed system.'

function Get-Tps($nPred, $prompt) {
  $b = @{ prompt = $prompt; n_predict = $nPred; temperature = 0.7; stream = $false; cache_prompt = $false } | ConvertTo-Json
  try {
    $r = Invoke-RestMethod -Uri "http://127.0.0.1:$port/completion" -Method Post -ContentType 'application/json' -Body $b -TimeoutSec 180
    return @{ gen = [math]::Round($r.timings.predicted_per_second,1); pre = [math]::Round($r.timings.prompt_per_second,1); n = $r.timings.predicted_n }
  } catch { return $null }
}

foreach ($cfg in $cfgs) {
  $t0 = Get-Date
  Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 5
  $args = @('--model', $model, '--port', $port, '-c', $cfg.c, '-b', $cfg.b, '-ub', $cfg.ub, '--n-cpu-moe', $cfg.moe, '-fitt', $cfg.fitt) + $common
  $out = Join-Path $logd ("$($cfg.n).out.log"); $err = Join-Path $logd ("$($cfg.n).err.log")
  $p = Start-Process -FilePath $exe -ArgumentList $args -PassThru -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err
  $ok = $false
  for ($i = 0; $i -lt 90; $i++) {
    Start-Sleep -Seconds 2
    try { $h = Invoke-RestMethod -Uri "http://127.0.0.1:$port/health" -TimeoutSec 5; if ($h.status -eq 'ok') { $ok = $true; break } } catch { }
    if ($p.HasExited) { break }
  }
  $rec = [ordered]@{ name = $cfg.n; ctx = $cfg.c; ub = $cfg.ub; moe = $cfg.moe; fitt = $cfg.fitt; loaded = $ok; load_s = [math]::Round(((Get-Date) - $t0).TotalSeconds,0) }
  if ($ok) {
    $null = Get-Tps 8 'warm up'
    $vram = (nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits) -join ''
    $rec.vram_mib = $vram.Trim()
    $a1 = Get-Tps 256 $promptA; $a2 = Get-Tps 256 $promptB
    $rec.gen1 = $a1.gen; $rec.gen2 = $a2.gen
    if ($a1 -and $a2) { $rec.gen_min = [math]::Min($a1.gen, $a2.gen) }
    $pf = Get-Tps 16 $longPrompt
    if ($pf) { $rec.prefill_tps = $pf.pre }
    try {
      $srv = Invoke-RestMethod -Uri "http://127.0.0.1:$port/props" -TimeoutSec 10
    } catch { }
  } else {
    $rec.error = (Get-Content -LiteralPath $err -Tail 6 -ErrorAction SilentlyContinue) -join ' | '
  }
  Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
  $json = $rec | ConvertTo-Json -Compress
  if ($first) { Set-Content -LiteralPath $res -Value ("`n" + $json) -NoNewline; $first = $false }
  else { Add-Content -LiteralPath $res -Value ("," + "`n" + $json) -NoNewline }
}
Add-Content -LiteralPath $res -Value "`n]" -NoNewline
Get-Process llama-server -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

