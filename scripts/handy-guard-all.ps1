# Full Handy check set, self-healing: if a companion script is missing or empty, fetch it from the repo.
$ErrorActionPreference = 'SilentlyContinue'
$d = Split-Path -Parent $MyInvocation.MyCommand.Path
$log = Join-Path $env:LOCALAPPDATA 'handy-guard.log'
function G($m) { try { Add-Content -Path $log -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $m) } catch {} }
$raw = 'https://raw.githubusercontent.com/Michaelunkai/handy-setup/main/scripts'
foreach ($f in 'handy-guard.ps1','handy-lang.ps1','handy-warmup.ps1','handy-start.ps1') {
  $p = Join-Path $d $f
  if ((-not (Test-Path $p)) -or ((Get-Item $p).Length -lt 100)) {
    try { Invoke-WebRequest "$raw/$f" -OutFile $p -UseBasicParsing -TimeoutSec 60; G ('healed ' + $f) } catch { G ('heal failed ' + $f) }
  }
}
& (Join-Path $d 'handy-guard.ps1')
& (Join-Path $d 'handy-lang.ps1')
