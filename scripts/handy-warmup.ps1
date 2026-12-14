# Waits for Handy to be up, then runs the guard. Used at logon.
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
for ($i = 0; $i -lt 30; $i++) {
  if (@(Get-Process handy -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle }).Count -ge 1) { break }
  Start-Sleep -Seconds 5
}
& (Join-Path $dir 'handy-guard-all.ps1')