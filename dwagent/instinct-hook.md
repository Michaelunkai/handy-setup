# instinct hook (applied to Microsoft.PowerShell_profile.ps1 on 2026-12-15)

The lazy stub for `instinct` was extended so that, after its normal job (force-restart
PcRelayPoller), it also issues a fast, silent DWAgent restart:

```powershell
function global:instinct {
    Invoke-ProfileLazyFunction -Name 'instinct' -BoundParameters $PSBoundParameters -Arguments $args
    try { & ''F:\backup\AI\aireb-tools\dwagent-restart.ps1'' } catch { }
}
```

The helper issues `sc.exe stop`/`sc.exe start` (non-blocking, ~1s) and re-enables the
`DWAgent Watchdog Minute` task if it was disabled. No UI, no popups.