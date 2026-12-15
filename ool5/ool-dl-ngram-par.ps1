$ErrorActionPreference = 'Continue'
$log = 'F:\backup\AI\aireb-tools\models\ool-fast\ngram-dl.log'
function L($s) { "$(Get-Date -f s) $s" | Add-Content $log }
$dst = 'F:\backup\AI\aireb-tools\models\ool-fast\ngram\Qwen4-35B-A3B-ngram-BF16.gguf_file'
$url = 'https://huggingface.co/ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main/ngram/Qwen4-35B-A3B-ngram-BF16.gguf_file'
$total = 40960917696  # actual file size (design doc: 40.96 GB decimal)
try { $h = & curl.exe -sIL $url; if ($h -match 'Content-Length:\s*(\d+)') { $total = [int64]$Matches[1] } } catch { }
L "parallel ngram download start, total=$total"
# stop the slow single-stream curl for this file (match command line)
Get-CimInstance Win32_Process -Filter "Name='curl.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'ngram-BF16' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; L "killed slow curl pid $($_.ProcessId)" }
Start-Sleep -Seconds 2
Remove-Item $dst -Force -ErrorAction SilentlyContinue
$parts = 8
$chunk = [math]::Ceiling($total / $parts)
$procs = @()
for ($i = 0; $i -lt $parts; $i++) {
  $start = $i * $chunk; $end = [math]::Min($start + $chunk - 1, $total - 1)
  if ($start -gt $end) { break }
  $pf = "$dst.part$i"
  $procs += Start-Process -WindowStyle Hidden -PassThru -FilePath curl.exe -ArgumentList '-L','-f','-s','-r',"$start-$end",'-o',$pf,$url
  L "part $i started: $start-$end"
}
$procs | ForEach-Object { $_.WaitForExit() }
$sizes = 0; for ($i = 0; $i -lt $parts; $i++) { $pf = "$dst.part$i"; if (Test-Path $pf) { $sizes += (Get-Item $pf).Length } }
L "all parts done, sum=$sizes expected=$total"
if ($sizes -ne $total) { L "SIZE MISMATCH - parts kept"; exit 4 }
if ($sizes -eq $total) {
  $list = (@(0..($parts-1)) | ForEach-Object { "`"$dst.part$_`"" }) -join '+'
  & cmd.exe /c "copy /b $list `"$dst`"" | Out-Null
  L "assembled $dst size $((Get-Item $dst -ErrorAction SilentlyContinue).Length)"
  $sha = (Get-FileHash $dst -Algorithm SHA256).Hash
  L "sha256: $sha (expect 7ACAC59CC1BC60D702B85CB99BEE81F9912A011B91E6051F836AF5D45F70AD49)"
  if ($sha -eq '7ACAC59CC1BC60D702B85CB99BEE81F9912A011B91E6051F836AF5D45F70AD49') { for ($i = 0; $i -lt $parts; $i++) { Remove-Item "$dst.part$i" -Force -ErrorAction SilentlyContinue }; L 'NGRAM VERIFIED OK' } else { L 'NGRAM HASH MISMATCH - parts kept' }
} else { L 'SIZE MISMATCH - parts kept for inspection' }