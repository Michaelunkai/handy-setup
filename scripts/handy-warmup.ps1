# Handy starter: starts Handy after logon, proves the hotkey answers and the model is warm.
param(
  [int]$InitialWaitSec = 15,
  [int]$Attempts = 3,
  [string]$Exe = 'F:\backup\windowsapps\installed\handy\App\handy.exe',
  [string]$AppLog = 'F:\backup\windowsapps\installed\handy\Data\local\com.pais.handy\logs\handy.log',
  [string]$LogPath = 'F:\diag\handy-start.log'
)
$ErrorActionPreference = 'SilentlyContinue'
function W($m) { try { Add-Content -Path $LogPath -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $m) } catch {} }
function Tail([int]$n) { try { return ((Get-Content $AppLog -Tail $n -ErrorAction SilentlyContinue) -join "`n") } catch { return '' } }
function Running { return (@(Get-Process handy -ErrorAction SilentlyContinue).Count -gt 0) }
function Recording { $t = Tail 400; return ($t.LastIndexOf('Recording request accepted') -gt $t.LastIndexOf('Recording stopped and samples retrieved')) }
function Warm {
  try {
    Add-Type -Namespace W -Name K -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, System.UIntPtr dwExtraInfo);'
    [W.K]::keybd_event(0x11,0,0,[UIntPtr]::Zero); [W.K]::keybd_event(0x12,0,0,[UIntPtr]::Zero)
    Start-Sleep -Milliseconds 120
    [W.K]::keybd_event(0x12,0,2,[UIntPtr]::Zero); [W.K]::keybd_event(0x11,0,2,[UIntPtr]::Zero)
    return $true
  } catch { return $false }
}
W 'starter begin'
Start-Sleep -Seconds $InitialWaitSec
for ($i = 1; $i -le $Attempts; $i++) {
  if (-not (Running)) { W ('starting handy, attempt ' + $i); Start-Process -FilePath $Exe | Out-Null; Start-Sleep -Seconds 20 }
  $before = Tail 200
  Warm | Out-Null
  Start-Sleep -Seconds 12
  $after = Tail 200
  $ok = ($after -ne $before) -and ($after -match 'Recording request accepted|Loaded transcribe-cpp model')
  if ($ok) { W ('hotkey answered on attempt ' + $i); break }
  W ('no answer on attempt ' + $i)
  if (Recording) { W 'recording in progress, not restarting'; break }
  if ($i -lt $Attempts) { Get-Process handy -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 5 }
}
W 'starter end'

# Cancel any recording the warm-up press may have started (Escape is Handy's cancel binding).
try {
  [W.K]::keybd_event(0x1B,0,0,[UIntPtr]::Zero)
  Start-Sleep -Milliseconds 80
  [W.K]::keybd_event(0x1B,0,2,[UIntPtr]::Zero)
  W 'warm-up recording cancelled'
} catch { W 'cancel failed' }
