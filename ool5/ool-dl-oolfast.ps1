$ErrorActionPreference = 'Continue'
$dst = 'F:\backup\AI\aireb-tools\models\ool-fast'
New-Item -ItemType Directory -Force -Path "$dst\ngram" | Out-Null
$f1 = "$dst\Swift-Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf"
$f2 = "$dst\ngram\Qwen4-35B-A3B-ngram-BF16.gguf_file"
$u1 = 'https://huggingface.co/ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main/Swift-Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf'
$u2 = 'https://huggingface.co/ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main/ngram/Qwen4-35B-A3B-ngram-BF16.gguf_file'
"start $(Get-Date -f s)" | Set-Content "$dst\download.log"
& curl.exe -L -f -s -o $f1 $u1
"shard1 done $(Get-Date -f s) size $((Get-Item $f1 -ErrorAction SilentlyContinue).Length)" | Add-Content "$dst\download.log"
& curl.exe -L -f -s -o $f2 $u2
"ngram done $(Get-Date -f s) size $((Get-Item $f2 -ErrorAction SilentlyContinue).Length)" | Add-Content "$dst\download.log"
$h1 = (Get-FileHash $f1 -Algorithm SHA256).Hash
$h2 = (Get-FileHash $f2 -Algorithm SHA256).Hash
"sha shard1: $h1 (expect F16BC2BD2FEC98D1B9157920E7D02CD7AA7AA5F6D7FA950D97E5A02CA3EC1A8C)" | Add-Content "$dst\download.log"
"sha ngram:  $h2 (expect 7ACAC59CC1BC60D702B85CB99BEE81F9912A011B91E6051F836AF5D45F70AD49)" | Add-Content "$dst\download.log"
if ($h1 -eq 'F16BC2BD2FEC98D1B9157920E7D02CD7AA7AA5F6D7FA950D97E5A02CA3EC1A8C' -and $h2 -eq '7ACAC59CC1BC60D702B85CB99BEE81F9912A011B91E6051F836AF5D45F70AD49') { "VERIFIED OK" | Add-Content "$dst\download.log" } else { "HASH MISMATCH - DO NOT USE" | Add-Content "$dst\download.log" }