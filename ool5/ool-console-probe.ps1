# ool-console-probe.ps1 - read-only: which processes share a console with the given pid (FreeConsole -> AttachConsole(pid) ->
# GetConsoleProcessList). Sends no control events. Run elevated when the target is elevated. Output -> -Out file.
param([int]$TargetPid, [string]$Out)
$env:LIB = $null; $env:LIBPATH = $null
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class OolCon {
    [DllImport("kernel32.dll")] public static extern bool FreeConsole();
    [DllImport("kernel32.dll", SetLastError=true)] public static extern bool AttachConsole(uint pid);
    [DllImport("kernel32.dll", SetLastError=true)] public static extern uint GetConsoleProcessList(uint[] list, uint count);
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
}
'@
$r = @()
[void][OolCon]::FreeConsole()
if (-not [OolCon]::AttachConsole([uint32]$TargetPid)) { $r += "AttachConsole($TargetPid) failed, error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()) (6/31 = no console)" }
else {
    $l = New-Object uint32[] 64; $n = [OolCon]::GetConsoleProcessList($l, 64)
    $r += "console window handle: $([OolCon]::GetConsoleWindow())"
    foreach ($id in $l[0..([int]$n - 1)]) { if ($id -eq $PID) { continue }; $p = Get-CimInstance Win32_Process -Filter "ProcessId=$id"; $r += ('{0} {1} parent={2} started={3}' -f $id, $p.Name, $p.ParentProcessId, $p.CreationDate) }
    [void][OolCon]::FreeConsole()
}
Set-Content -LiteralPath $Out -Value $r
