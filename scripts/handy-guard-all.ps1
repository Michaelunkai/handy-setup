# Runs the guard then the language enforcement.
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
& (Join-Path $dir 'handy-guard.ps1')
& (Join-Path $dir 'handy-lang.ps1')