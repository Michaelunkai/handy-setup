$ErrorActionPreference='Stop'
$d='F:\backup\AI\aireb-tools'
$bf="$d\ool4-llama-fast65k.json"; Copy-Item $bf "$bf.bak-ool5fast-20261214" -Force
$j=Get-Content $bf -Raw|ConvertFrom-Json; $a=@($j.args); $n=0
for($i=0;$i -lt $a.Count-1;$i++){
  if($a[$i] -eq '-ub' -and $a[$i+1] -eq '256'){$a[$i+1]='2048';$n++}
  if($a[$i] -eq '-b' -and $a[$i+1] -eq '2048'){$a[$i+1]='4096';$n++}
}
$j.args=$a; $j._note=$j._note+' | 2026-12-14 ool5 sweep: ub 2048, b 4096 (gen +94%, prefill +28% at 32k, measured)'
($j|ConvertTo-Json -Depth 6)|Set-Content $bf -Encoding UTF8
"base_changed=$n"
$g="$d\ool4-gen-tiers.ps1"; Copy-Item $g "$g.bak-ool5fast-20261214" -Force
$out=New-Object System.Collections.Generic.List[string]
foreach($ln in (Get-Content $g)){
  if($ln -match '@\{ n = 1;'){ $out.Add("    @{ n = 1; c = '32768'; t = '7'; cm = '12'; fitt = '768'; note = 'ool4 tier 1: 32k ctx, -t 7, n-cpu-moe 12, fitt 768, ub 2048, b 4096 (2026-12-14 ool5 sweep: prefill 4361 vs 630 tok/s, gen 27.9 vs 14.8, VRAM 15613 MiB)' },"); continue }
  if($ln -match '@\{ n = 3;'){ $out.Add("    @{ n = 3; c = '32768'; t = '7'; cm = '12'; fitt = '768'; note = 'ool4 tier 3: 32k ctx, -t 7, n-cpu-moe 12, fitt 768, ub 2048, b 4096 (2026-12-14 ool5 sweep)' },"); continue }
  $out.Add($ln)
  if($ln -match 'Set-Arg \$a ''--n-cpu-moe'' \$t\.cm'){ $out.Add('    if ($t.fitt) { $a = Set-Arg $a ''-fitt'' $t.fitt }') }
}
[IO.File]::WriteAllLines($g,$out,(New-Object System.Text.UTF8Encoding $false))
'gen_patched=1'
& powershell -NoProfile -ExecutionPolicy Bypass -File $g | ForEach-Object { "  $_" }
foreach($f in 't1','t2','t3'){
  $p="$d\ool4-llama-$f.json"; $x=Get-Content $p -Raw|ConvertFrom-Json; $A=@($x.args)
  "$f ctx=" + $A[($A.IndexOf('-c')+1)] + " ub=" + $A[($A.IndexOf('-ub')+1)] + " b=" + $A[($A.IndexOf('-b')+1)] + " moe=" + $A[($A.IndexOf('--n-cpu-moe')+1)] + " fitt=" + $A[($A.IndexOf('-fitt')+1)]
}