# ool-prefetch.ps1 - reads a model file into the Windows file cache with N parallel streams (hidden; started by
# Start-AirebBlobPrefetch in aireb-lanes.ps1) so llama-server's own sequential read of the same file is served from RAM.
# Measured 2026-12-14 (ool-fast-readtest.ps1): C:\ool-fast on the Samsung 9100 PRO = 13.4 GB/s with 4 streams vs 2.0 GB/s with one;
# F: store (Fanxiang FF951) = 0.97 GB/s with 4 streams vs ~0.5 GB/s for llama-server's single read.
# Read-only, never throws, one instance per file (named mutex). Log: F:\backup\AI\aireb-tools\ool-prefetch.log
param([string]$Path, [int]$Streams = 4)
$ErrorActionPreference = 'SilentlyContinue'
if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { exit 0 }
$mx = New-Object Threading.Mutex($false, ('Global\ool-prefetch-' + ((Split-Path $Path -Leaf) -replace '[^\w-]', '')))
try { if (-not $mx.WaitOne(0)) { exit 0 } } catch [Threading.AbandonedMutexException] { }
$len = (Get-Item -LiteralPath $Path).Length
$chunk = [int64]([math]::Ceiling($len / $Streams / 16MB)) * 16MB
$sw = [Diagnostics.Stopwatch]::StartNew()
$block = {
    param($p, $off, $n)
    $f = New-Object IO.FileStream($p, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite, 1, [IO.FileOptions]::SequentialScan)
    try {
        $null = $f.Seek($off, [IO.SeekOrigin]::Begin); $b = New-Object byte[] 16777216; $left = $n
        while ($left -gt 0) { $r = $f.Read($b, 0, [int][math]::Min([int64]$b.Length, [int64]$left)); if ($r -le 0) { break }; $left -= $r }
    } finally { $f.Dispose() }
}
$jobs = @()
for ($i = 0; $i -lt $Streams; $i++) {
    $off = $i * $chunk; if ($off -ge $len) { break }
    $ps = [powershell]::Create().AddScript($block).AddArgument($Path).AddArgument($off).AddArgument([int64][math]::Min($chunk, $len - $off))
    $jobs += , @($ps, $ps.BeginInvoke())
}
foreach ($j in $jobs) { try { $null = $j[0].EndInvoke($j[1]) } catch { }; $j[0].Dispose() }
Add-Content -LiteralPath 'F:\backup\AI\aireb-tools\ool-prefetch.log' -Value ('{0} {1:N1} GiB in {2:N1} s ({3} streams) {4}' -f (Get-Date -Format s), ($len / 1GB), $sw.Elapsed.TotalSeconds, $jobs.Count, $Path)
try { $mx.ReleaseMutex() } catch { }
