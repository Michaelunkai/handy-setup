# ool mission - full backup + rollback scaffold (Phase B)
$ErrorActionPreference = 'Continue'
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$dst = "F:\backup\AI\aireb-tools\ool-mission-backup-$ts"
New-Item -ItemType Directory -Force -Path $dst | Out-Null
New-Item -ItemType Directory -Force -Path "$dst\aireb-tools" | Out-Null
New-Item -ItemType Directory -Force -Path "$dst\bin" | Out-Null
$copied = @()
foreach ($f in @('F:\backup\AI\AI-Rebuild\aireb-lanes.ps1','F:\backup\AI\AI-Rebuild\config.ps1')) {
  if (Test-Path $f) { Copy-Item $f $dst -Force; $copied += $f }
}
foreach ($f in (Get-ChildItem 'F:\backup\AI\aireb-tools' -File -ErrorAction SilentlyContinue)) {
  Copy-Item $f.FullName "$dst\aireb-tools" -Force; $copied += $f.FullName
}
foreach ($f in @('C:\Users\Admin\.local\bin\ool.ps1','C:\Users\Admin\.local\bin\ool.cmd','C:\Users\Admin\.local\bin\ol.ps1','C:\Users\Admin\.local\bin\ol.cmd','C:\Users\Admin\.local\bin\ool-repair.ps1')) {
  if (Test-Path $f) { Copy-Item $f "$dst\bin" -Force; $copied += $f }
}
foreach ($pf in @("$env:USERPROFILE\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1","$env:USERPROFILE\Documents\WindowsPowerShell\profile.ps1")) {
  if (Test-Path $pf) { Copy-Item $f "$dst\bin" -Force; Copy-Item $pf "$dst\profile-$(Split-Path $pf -Leaf)" -Force; $copied += $pf }
}
# state capture
Get-Process | Select-Object Name,Id,CPU,WorkingSet64 | ConvertTo-Json -Depth 2 | Set-Content "$dst\state-processes.json"
Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object {$_.LocalPort -in 21435,21439,21449,21455,21459,21465,21467,8767,8768,11434} | Select-Object LocalPort,OwningProcess | ConvertTo-Json | Set-Content "$dst\state-ports.json"
Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'" -ErrorAction SilentlyContinue | ForEach-Object { $_.CommandLine } | Set-Content "$dst\state-engine-cmdline.txt"
Get-ChildItem Env: | Where-Object {$_.Name -match '^(OL_|OOL|ANTHROPIC|CLAUDE)'} | Select-Object Name,Value | ConvertTo-Json | Set-Content "$dst\state-env-process.json"
$uenv = foreach ($k in 'OL_MODEL','OL_ENGINE','OL_LLAMA_JSON','OL_WARM_MIN','OLLAMA_MODELS') { "$k = $([Environment]::GetEnvironmentVariable($k,'User'))" }; $uenv | Set-Content "$dst\state-env-user.txt"
# rollback script
$rb = @'
# ROLLBACK: restores every ool/ol file from this backup. Run: powershell -NoProfile -ExecutionPolicy Bypass -File ROLLBACK.ps1
$src = $PSScriptRoot
Copy-Item "$src\aireb-lanes.ps1" 'F:\backup\AI\AI-Rebuild\aireb-lanes.ps1' -Force
Copy-Item "$src\config.ps1" 'F:\backup\AI\AI-Rebuild\config.ps1' -Force
Copy-Item "$src\aireb-tools\*" 'F:\backup\AI\aireb-tools' -Force
Copy-Item "$src\bin\ool.ps1" 'C:\Users\Admin\.local\bin\ool.ps1' -Force
Copy-Item "$src\bin\ool.cmd" 'C:\Users\Admin\.local\bin\ool.cmd' -Force
Copy-Item "$src\bin\ol.ps1" 'C:\Users\Admin\.local\bin\ol.ps1' -Force
Copy-Item "$src\bin\ol.cmd" 'C:\Users\Admin\.local\bin\ol.cmd' -Force
Write-Host 'rollback complete: aireb-lanes, aireb-tools, bin wrappers restored' -ForegroundColor Green
'@
Set-Content "$dst\ROLLBACK.ps1" $rb
"BACKUP DIR: $dst"
"FILES COPIED: $($copied.Count)"
$copied | ForEach-Object { "  $_" }