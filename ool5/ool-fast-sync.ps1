# ool-fast-sync.ps1 - keeps a sha256-verified copy of the ool model blob on the fast NVMe (default C:\ool-fast) so a cold engine
# load reads at ~13 GB/s instead of the F: store's 0.5-1 GB/s (measured 2026-12-14: F: weight load 60-78 s; whole C: copy read 8.5 s
# single stream, 13.4 GB/s with 4 streams). Steps: wait -DelaySec (let a cold engine finish its own F: read first) -> copy to
# <leaf>.part -> sha256 must equal the blob's digest name -> rename -> write <leaf>.ok = "<length> <sha256>".
# Get-AirebFastBlob (aireb-lanes.ps1) uses the copy ONLY with that marker and the same length. Single instance, hidden, low priority.
# Needs blob length + 40 GB free on the target drive. Never writes to the F: store. Log: F:\backup\AI\aireb-tools\ool-fast-sync.log
param([string]$Blob, [string]$Dir = 'C:\ool-fast', [int]$DelaySec = 90)
$ErrorActionPreference = 'Stop'
$log = 'F:\backup\AI\aireb-tools\ool-fast-sync.log'
function W([string]$s) { try { Add-Content -LiteralPath $log -Value ((Get-Date -Format s) + ' ' + $s) } catch { } }
$mx = New-Object Threading.Mutex($false, 'Global\ool-fast-sync')
try { if (-not $mx.WaitOne(0)) { exit 0 } } catch [Threading.AbandonedMutexException] { }
try {
    try { (Get-Process -Id $PID).PriorityClass = 'BelowNormal' } catch { }
    if (-not $Blob -or -not (Test-Path -LiteralPath $Blob)) { W "skip: blob '$Blob' not found"; return }
    $leaf = Split-Path $Blob -Leaf; $sha = ($leaf -replace '^sha256-', '').ToLower(); $len = (Get-Item -LiteralPath $Blob).Length
    if ($sha -notmatch '^[0-9a-f]{64}$') { W "skip: $leaf is not a sha256 blob name"; return }
    $dst = Join-Path $Dir $leaf; $ok = "$dst.ok"
    $isOk = { (Test-Path -LiteralPath $ok) -and (Test-Path -LiteralPath $dst) -and ((Get-Item -LiteralPath $dst).Length -eq $len) -and (([IO.File]::ReadAllText($ok).Trim() -split '\s+')[0] -eq [string]$len) }
    if (& $isOk) { return }
    if ($DelaySec -gt 0) { Start-Sleep -Seconds $DelaySec; if (& $isOk) { return } }
    New-Item -ItemType Directory -Force -Path $Dir | Out-Null
    $free = (Get-PSDrive -Name $Dir.Substring(0, 1)).Free
    if ($free -lt ($len + 40GB)) { W ('skip: only {0:N0} GB free on {1}' -f ($free / 1GB), $Dir); return }
    Remove-Item -LiteralPath $ok -ErrorAction SilentlyContinue
    W "copy $Blob -> $dst"; $sw = [Diagnostics.Stopwatch]::StartNew()
    $part = "$dst.part"; [IO.File]::Copy($Blob, $part, $true)
    $h = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash.ToLower()
    if ($h -ne $sha) { Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue; W "FAILED: copy hash $h <> $sha - copy removed"; return }
    Move-Item -LiteralPath $part -Destination $dst -Force
    Set-Content -LiteralPath $ok -Value "$len $sha" -Encoding ASCII
    W ('ok: {0:N1} GiB copied + verified in {1:N0} s' -f ($len / 1GB), $sw.Elapsed.TotalSeconds)
} catch { W ('error: ' + $_.Exception.Message) } finally { try { $mx.ReleaseMutex() } catch { } }
