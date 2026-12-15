# ool-fast-readtest.ps1 - measures raw device read speed of a file with N parallel unbuffered streams (FILE_FLAG_NO_BUFFERING,
# so the Windows file cache is bypassed and the number is the disk, not RAM). Read-only. Usage: -Path <file> -Threads 4 -GB 8
param([string]$Path, [int]$Threads = 4, [int]$GB = 8)
$env:LIB = $null; $env:LIBPATH = $null
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Threading; using Microsoft.Win32.SafeHandles;
public static class OolReadTest {
    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern SafeFileHandle CreateFileW(string n, uint a, uint s, IntPtr sa, uint c, uint f, IntPtr t);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool ReadFile(SafeFileHandle h, IntPtr b, int n, out int r, ref NativeOverlapped o);
    [DllImport("kernel32.dll")] static extern IntPtr VirtualAlloc(IntPtr a, UIntPtr s, uint t, uint p);
    [DllImport("kernel32.dll")] static extern bool VirtualFree(IntPtr a, UIntPtr s, uint t);
    public static double Run(string path, int threads, long total) {
        const int CH = 8 * 1024 * 1024; long per = total / threads / CH * CH; long[] got = new long[threads];
        Thread[] ts = new Thread[threads]; var sw = System.Diagnostics.Stopwatch.StartNew();
        for (int i = 0; i < threads; i++) { int k = i; ts[k] = new Thread(() => {
            using (var h = CreateFileW(path, 0x80000000, 1, IntPtr.Zero, 3, 0x20000000 | 0x08000000, IntPtr.Zero)) {
                IntPtr buf = VirtualAlloc(IntPtr.Zero, (UIntPtr)CH, 0x3000, 4); long off = k * per;
                for (long d = 0; d < per; d += CH) { var o = new NativeOverlapped(); long p = off + d; o.OffsetLow = (int)(p & 0xffffffff); o.OffsetHigh = (int)(p >> 32); int r; if (!ReadFile(h, buf, CH, out r, ref o) || r <= 0) break; got[k] += r; }
                VirtualFree(buf, UIntPtr.Zero, 0x8000);
            } }); ts[k].Start(); }
        foreach (var t in ts) t.Join(); long sum = 0; foreach (var g in got) sum += g;
        return sum / 1048576.0 / sw.Elapsed.TotalSeconds;
    }
}
'@
'{0} thread(s), {1} GB unbuffered: {2:N0} MB/s' -f $Threads, $GB, [OolReadTest]::Run($Path, $Threads, [int64]$GB * 1GB)
