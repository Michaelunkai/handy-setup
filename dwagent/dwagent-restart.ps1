# dwagent-restart.ps1 - silent, fast, non-blocking DWAgent recovery. No UI, no popups.
$ErrorActionPreference = 'SilentlyContinue'
$svc = Get-Service -Name DWAgent -ErrorAction SilentlyContinue
if (-not $svc) { 'dwagent-restart: service not found'; return }
$sw = [Diagnostics.Stopwatch]::StartNew()
if ($svc.StartType -ne 'Automatic') { sc.exe config DWAgent start= auto | Out-Null }
$state = $svc.Status.ToString()
if ($state -eq 'Running') {
    sc.exe stop DWAgent | Out-Null
    for ($i = 0; $i -lt 15; $i++) { if ((Get-Service DWAgent).Status -eq 'Stopped') { break }; Start-Sleep -Milliseconds 200 }
}
sc.exe start DWAgent | Out-Null
$t = Get-ScheduledTask -TaskName 'DWAgent Watchdog Minute' -ErrorAction SilentlyContinue
if ($t -and $t.State -eq 'Disabled') { Enable-ScheduledTask -TaskName 'DWAgent Watchdog Minute' | Out-Null }
$sw.Stop()
'dwagent-restart: ' + $state + ' -> start issued in ' + $sw.ElapsedMilliseconds + 'ms'