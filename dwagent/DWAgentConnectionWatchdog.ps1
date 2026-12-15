# DWAgent connection watchdog. Silent, headless, no pop-ups, minimal work.
$ErrorActionPreference = 'SilentlyContinue'
$dir = 'F:\study\projects\DWAgent'
$log = Join-Path $dir 'watchdog.log'
$mark = Join-Path $dir 'watchdog.start-attempt'
$svc = Get-Service -Name 'DWAgent'
$proc = Get-Process -Name 'dwagent'
$line = (Get-Date).ToString('s') + ' service=' + $svc.Status + ' proc=' + [bool]$proc
if ($svc.Status -ne 'Running') {
    $last = if (Test-Path $mark) { (Get-Item $mark).LastWriteTime } else { [datetime]::MinValue }
    if (((Get-Date) - $last).TotalMinutes -gt 3) { Start-Service -Name 'DWAgent'; New-Item -ItemType File -Path $mark -Force | Out-Null; $line += ' -> start attempted' }
}
elseif (-not $proc) {
    Restart-Service -Name 'DWAgent' -Force
    $line += ' -> restarted (agent process missing)'
}
Add-Content -LiteralPath $log -Value $line
if ((Get-Item $log).Length -gt 200000) { (Get-Content $log | Select-Object -Last 400) | Set-Content -LiteralPath $log }
