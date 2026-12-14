# Full Handy check set: guard (check only, never kills/starts/writes settings) + language enforcement.
$ErrorActionPreference = 'SilentlyContinue'
$d = Split-Path -Parent $MyInvocation.MyCommand.Path
& (Join-Path $d 'handy-guard.ps1')
& (Join-Path $d 'handy-lang.ps1')
