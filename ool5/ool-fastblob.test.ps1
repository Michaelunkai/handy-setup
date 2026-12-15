# ool-fastblob.test.ps1 - no-model harness for the 2026-12-14 fast-blob change in aireb-lanes.ps1. Never starts an engine.
# Checks: Get-AirebFastBlob 3 cases on fake blobs, real ool blob resolves to the verified C:\ool-fast copy, live-engine reuse predicate
# still matches (alias + args, not the --model path), Write-OolKillLog writes a line, Start-AirebBlobPrefetch -Path runs ool-prefetch.ps1.
$ErrorActionPreference = 'Stop'; $fail = 0
function Check([string]$name, [bool]$ok, [string]$info = '') { if ($ok) { "PASS $name $info" } else { "FAIL $name $info"; $script:fail++ } }
. 'F:\backup\ai\AI-Rebuild\aireb-lanes.ps1' *> $null
$td = Join-Path $env:TEMP ('ool-fastblob-' + [guid]::NewGuid().ToString('N')); $st = "$td\store"; $fd = "$td\fast"
New-Item -ItemType Directory -Force $st, $fd | Out-Null
$leaf = 'sha256-' + ('a' * 64); $blob = "$st\$leaf"; [IO.File]::WriteAllBytes($blob, (New-Object byte[] 4096))
$env:OOL_FAST_DIR = $fd
Check 'no copy -> store blob' ((Get-AirebFastBlob $blob) -eq $blob)
[IO.File]::WriteAllBytes("$fd\$leaf", (New-Object byte[] 4096))
Check 'copy without .ok marker -> store blob' ((Get-AirebFastBlob $blob) -eq $blob)
Set-Content -LiteralPath "$fd\$leaf.ok" -Value "4096 $('a' * 64)" -Encoding ASCII
Check 'copy + marker + same length -> fast copy' ((Get-AirebFastBlob $blob) -eq "$fd\$leaf")
[IO.File]::WriteAllBytes("$fd\$leaf", (New-Object byte[] 2048))
Check 'length mismatch (half copy) -> store blob' ((Get-AirebFastBlob $blob) -eq $blob)
Set-Content -LiteralPath "$fd\$leaf.ok" -Value "2048 $('a' * 64)" -Encoding ASCII
Check 'marker for another length -> store blob' ((Get-AirebFastBlob $blob) -eq $blob)
$env:OOL_FAST_DIR = 'off'; [IO.File]::WriteAllBytes("$fd\$leaf", (New-Object byte[] 4096)); Set-Content -LiteralPath "$fd\$leaf.ok" -Value "4096 x" -Encoding ASCII
Check 'OOL_FAST_DIR=off -> store blob' ((Get-AirebFastBlob $blob) -eq $blob)
Remove-Item Env:OOL_FAST_DIR
Remove-Item -LiteralPath $td -Recurse -Force
$m = 'hf.co/OpenUncensored/Qwen4-35B-A3B-Uncensored-GGUF:Q4_K_M'
$rb = Get-AirebModelBlob $m
Check 'real ool blob -> C:\ool-fast copy' ($rb -like 'C:\ool-fast\sha256-*') $rb
$ob = Get-Ool4Blob $m
Check 'Get-Ool4Blob -> same fast copy (no sync started)' ($ob -eq $rb) $ob
$lc = Get-Content -LiteralPath 'F:\backup\AI\aireb-tools\ool4-llama-t1.json' -Raw | ConvertFrom-Json
$cl = (Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" | Where-Object { $_.CommandLine -match "--port $([int]$lc.port)( |$)" } | Select-Object -First 1).CommandLine
if ($cl) { Check 'live engine still reusable (alias+args match, F: --model path ignored)' ($cl.Contains($m) -and (Test-Ool4SameArgs $cl $lc)) ("engine cmd model: " + ([regex]::Match($cl, '--model\s+(\S+)').Groups[1].Value)) } else { '(no live tier-1 engine to check the reuse predicate on)' }
$kl = 'F:\backup\AI\aireb-tools\ool-engine-kills.log'; $before = @(Get-Content -LiteralPath $kl -ErrorAction SilentlyContinue).Count
Write-OolKillLog 'harness-selftest' @([pscustomobject]@{ Id = 999999 })
$lines = @(Get-Content -LiteralPath $kl); Check 'Write-OolKillLog writes one line' ($lines.Count -eq $before + 1 -and $lines[-1] -match 'harness-selftest .* killed llama-server 999999') $lines[-1]
Set-Content -LiteralPath $kl -Value @($lines | Where-Object { $_ -notmatch 'harness-selftest' }) -Encoding UTF8   # keep the real log clean
$pl = 'F:\backup\AI\aireb-tools\ool-prefetch.log'; $pb = @(Get-Content -LiteralPath $pl -ErrorAction SilentlyContinue).Count
Start-AirebBlobPrefetch -Path $rb
for ($i = 0; $i -lt 60 -and @(Get-Content -LiteralPath $pl -ErrorAction SilentlyContinue).Count -le $pb; $i++) { Start-Sleep -Milliseconds 500 }
$pt = @(Get-Content -LiteralPath $pl)[-1]; Check 'Start-AirebBlobPrefetch -Path -> ool-prefetch.ps1 read the C: copy' ($pt -match [regex]::Escape($rb)) $pt
"fails: $fail"; exit $fail
