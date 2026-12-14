# OPTIONAL: move the Handy app and its data to another drive and link the standard paths to it,
# so no real bytes stay on C:. Handy is stopped first, folders are copied, then replaced by junctions.
# EDIT $Target below, then run this in an elevated PowerShell.
$Target = 'F:\Handy'
$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Run this in an elevated PowerShell.'; return }
Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 3
New-Item -ItemType Directory -Force $Target | Out-Null
$map = [ordered]@{'
  (Join-Path $env:LOCALAPPDATA 'Handy') = Join-Path $Target 'App'
  (Join-Path $env:APPDATA 'com.pais.handy') = Join-Path $Target 'Data\roaming\com.pais.handy'
  (Join-Path $env:LOCALAPPDATA 'com.pais.handy') = Join-Path $Target 'Data\local\com.pais.handy'
}
foreach ($src in $map.Keys) {
  $dst = $map[$src]
  if (Test-Path $src) {
    $it = Get-Item $src -Force
    if ($it.Attributes.ToString().Contains('ReparsePoint')) { cmd /c rmdir "$src" }
    else { robocopy $src $dst /MOVE /E /NFL /NDL /NJH /NJS | Out-Null; Remove-Item $src -Recurse -Force -ErrorAction SilentlyContinue }
  }
  New-Item -ItemType Directory -Force $dst | Out-Null
  cmd /c mklink /J "$src" "$dst" | Out-Null
  Write-Host "$src -> $dst"
}
[Environment]::SetEnvironmentVariable('HF_HOME', (Join-Path $Target 'Data\huggingface'), 'User')
Write-Host 'Moved. Run install.ps1 again to refresh settings, startup and the guard.' -ForegroundColor Green