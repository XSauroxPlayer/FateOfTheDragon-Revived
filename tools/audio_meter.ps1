# Prints how loud a process plays, from the Windows audio session meter (the same as the volume mixer): one line
# every -Interval ms with the peak (0..1) of its sessions on the default output device, and each session's volume
# and mute (the per-app slider of the Windows volume mixer). Waits for the process.
# Usage: pwsh -File tools/audio_meter.ps1 [-Name sanguo] [-Seconds 40] [-Interval 500]
# Start it next to tools/run_test.ps1 (e.g. as a background job) to see whether menus, music or voices are heard.
param([string]$Name = "sanguo", [int]$Seconds = 40, [int]$Interval = 500)

Add-Type @"
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int NotUsed(); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice dev); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioSessionManager2 { int NotUsed1(); int NotUsed2(); [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator e); }
[ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioSessionEnumerator { [PreserveSig] int GetCount(out int n); [PreserveSig] int GetSession(int i, out IAudioSessionControl2 s); }
[ComImport, Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioSessionControl2 {
    int N1(); int N2(); int N3(); int N4(); int N5(); int N6(); int N7(); int N8(); int N9(); int N10(); int N11();
    [PreserveSig] int GetProcessId(out uint pid);
}
[ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioMeterInformation { [PreserveSig] int GetPeakValue(out float peak); }
[ComImport, Guid("87CE5498-68D6-44E5-9215-6DA47EF883D8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface ISimpleAudioVolume { int N1(); [PreserveSig] int GetMasterVolume(out float v); int N2(); [PreserveSig] int GetMute(out int m); }
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator { }
public static class Meter {
    public static float Peak(uint pid, out int sessions, out string volume) {
        sessions = 0; volume = "";
        var en = (IMMDeviceEnumerator)new MMDeviceEnumerator();
        IMMDevice dev; en.GetDefaultAudioEndpoint(0, 1, out dev);
        Guid iid = typeof(IAudioSessionManager2).GUID; object o;
        dev.Activate(ref iid, 23, IntPtr.Zero, out o);
        IAudioSessionEnumerator e; ((IAudioSessionManager2)o).GetSessionEnumerator(out e);
        int n; e.GetCount(out n);
        float best = 0;
        for (int i = 0; i < n; i++) {
            IAudioSessionControl2 s; e.GetSession(i, out s);
            uint p; s.GetProcessId(out p);
            if (p != pid) continue;
            sessions++;
            float v; ((IAudioMeterInformation)s).GetPeakValue(out v);
            if (v > best) best = v;
            float sv; int mute; var sav = (ISimpleAudioVolume)s; sav.GetMasterVolume(out sv); sav.GetMute(out mute);
            volume += string.Format(" volume {0:0.00}{1}", sv, mute != 0 ? " MUTED" : "");
        }
        return best;
    }
}
"@

$t0 = Get-Date
$p = $null
while (-not $p -and ((Get-Date) - $t0).TotalSeconds -lt 30) { $p = Get-Process $Name -ErrorAction SilentlyContinue | Select-Object -First 1; if (-not $p) { Start-Sleep -Milliseconds 100 } }
if (-not $p) { Write-Output "$Name not started"; exit 1 }
$t0 = $p.StartTime
while (-not $p.HasExited -and ((Get-Date) - $t0).TotalSeconds -lt $Seconds) {
    $n = 0; $vol = ""
    $peak = [Meter]::Peak([uint32]$p.Id, [ref]$n, [ref]$vol)
    Write-Output ("{0,5:n1}s peak {1:n3} ({2} sessions{3}) {4}" -f ((Get-Date) - $t0).TotalSeconds, $peak, $n, $vol, ("#" * [int]($peak * 40)))
    Start-Sleep -Milliseconds $Interval
}
