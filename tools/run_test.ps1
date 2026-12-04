# Runs game\sanguo.exe in a window for a few seconds (mouse not captured), optionally posts keys and clicks, closes
# it and prints the windows of the process (catches message boxes), the frames saved by ddraw.dll (game\shots),
# any crash from the event log, our log (ddraw_log.txt), and checks that nothing was written to the registry, the
# Windows folder or VirtualStore.
# Usage: pwsh -File tools/run_test.ps1 [-Seconds 30] [-Shots 3] [-Events "10:Escape;14:click 512,300"]
#        [-Language it|en] [-Mode 800x600] [-GameDir dist\...] [-LogLevel 2]
# Keys and clicks are posted to the game window (WM_KEYDOWN/UP, WM_LBUTTONDOWN/UP); clicks are given in the
# coordinates of the game's screen (-Mode: the display mode it uses then) and posted where that point is shown in
# the window. TRG_TEST_INPUT=1: the game's cursor and mouse buttons follow the posted messages only, so the real
# keyboard, mouse and focus are never touched. "click r 400,300" is a right click.
param([int]$Seconds = 30, [int]$Shots = 3, [string]$Events = "", [string]$Language = "", [string]$Mode = "800x600", [string]$GameDir = "",
      [int]$LogLevel = 2)

$root = Split-Path -Parent $PSScriptRoot
$game = if ($GameDir) { (Resolve-Path $GameDir).Path } else { Join-Path $root "game" }
if (Get-Process -Name sanguo -ErrorAction SilentlyContinue) { Write-Output "sanguo.exe is already running: not starting a test"; exit 1 }

$env:TRG_LOG_LEVEL = $LogLevel
$env:TRG_MODE = "window"
$env:TRG_CAPTURE = "0"
$env:TRG_SHOTS = $Shots
$env:TRG_TEST_INPUT = "1"
if ($Language) { $env:TRG_LANGUAGE = $Language }
Remove-Item (Join-Path $game "shots") -Recurse -ErrorAction SilentlyContinue

Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class K {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
    public struct RECT { public int L, T, R, B; }
    public static void Key(IntPtr h, uint vk, int holdMs) {
        uint sc = MapVirtualKey(vk, 0);
        if ((vk >= 0x21 && vk <= 0x28) || vk == 0x2d || vk == 0x2e) sc |= 0x100;
        PostMessage(h, 0x100, (IntPtr)vk, (IntPtr)(1 | (sc << 16)));
        System.Threading.Thread.Sleep(holdMs);
        PostMessage(h, 0x101, (IntPtr)vk, (IntPtr)(unchecked((int)(1 | (sc << 16) | 0xC0000000u))));
    }
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
    // (x, y) of the vw x vh game screen, shown scaled with its aspect in the middle of the client area
    public static void Click(IntPtr h, int x, int y, int vw, int vh, bool right) {
        RECT c; GetClientRect(h, out c);
        double k = Math.Min((double)c.R / vw, (double)c.B / vh);
        int cx = (int)((c.R - vw * k) / 2 + (x + 0.5) * k), cy = (int)((c.B - vh * k) / 2 + (y + 0.5) * k);
        IntPtr lp = (IntPtr)((cy << 16) | (cx & 0xffff));
        uint down = right ? 0x204u : 0x201u;
        PostMessage(h, 0x200, IntPtr.Zero, lp); System.Threading.Thread.Sleep(100);
        PostMessage(h, down, (IntPtr)(right ? 2 : 1), lp); System.Threading.Thread.Sleep(100);
        PostMessage(h, down + 1, IntPtr.Zero, lp);
    }
    public static List<string> List(uint pid) {
        var res = new List<string>();
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) {
                RECT r; GetWindowRect(h, out r);
                var t = new StringBuilder(256); GetWindowText(h, t, 256);
                var c = new StringBuilder(256); GetClassName(h, c, 256);
                res.Add(string.Format("[{0}] '{1}' {2}x{3} at {4},{5}", c, t, r.R - r.L, r.B - r.T, r.L, r.T));
            }
            return true; }, IntPtr.Zero);
        return res;
    }
}
"@

function Get-Traces {
    $t = @()
    foreach ($k in "HKCU:\Software", "HKLM:\SOFTWARE", "HKLM:\SOFTWARE\WOW6432Node", "HKCU:\Software\Classes\VirtualStore\MACHINE\SOFTWARE") {
        $t += Get-ChildItem $k -ErrorAction SilentlyContinue | ForEach-Object Name
    }
    $t += Get-ChildItem "$env:LOCALAPPDATA\VirtualStore" -Recurse -ErrorAction SilentlyContinue | ForEach-Object FullName
    $t += Get-ChildItem "$env:WINDIR\*.ini" -ErrorAction SilentlyContinue | ForEach-Object FullName
    $t
}
$before = Get-Traces

$t0 = Get-Date
# CreateProcess, not ShellExecute: the TRG_* variables above must reach the game, and its window must not be
# activated (the user may be playing something else meanwhile)
$si = New-Object System.Diagnostics.ProcessStartInfo (Join-Path $game "sanguo.exe")
$si.WorkingDirectory = $game
$si.UseShellExecute = $false
$p = [System.Diagnostics.Process]::Start($si)
$list = @()
foreach ($e in ($Events -split ";" | Where-Object { $_.Trim() })) { $at, $what = $e.Trim() -split ":", 2; $list += [pscustomobject]@{ At = [double]$at; What = $what } }
foreach ($e in ($list | Sort-Object At)) {
    $left = $e.At * 1000 - ((Get-Date) - $t0).TotalMilliseconds
    if ($left -gt 0) { Start-Sleep -Milliseconds ([int]$left) }
    if ($p.HasExited) { break }
    $p.Refresh()
    if ($e.What -like "click *") {
        $arg = $e.What.Substring(6).Trim()
        $right = $arg.StartsWith("r ")
        if ($right) { $arg = $arg.Substring(2) }
        $x, $y = $arg -split ","
        $vw, $vh = $Mode -split "x"
        [K]::Click($p.MainWindowHandle, [int]$x, [int]$y, [int]$vw, [int]$vh, $right)
    } else {
        $name, $hold = $e.What -split "\*", 2
        $ms = if ($hold) { [int]$hold } else { 80 }
        [K]::Key($p.MainWindowHandle, [uint32][System.Windows.Forms.Keys]::Parse([System.Windows.Forms.Keys], $name), $ms)
    }
    Write-Output ("{0,5:n1}s {1}" -f ((Get-Date) - $t0).TotalSeconds, $e.What)
}
$left = $Seconds * 1000 - ((Get-Date) - $t0).TotalMilliseconds
if ($left -gt 0) { Start-Sleep -Milliseconds ([int]$left) }
if ($p.HasExited) { Write-Output ("game exited after {0:n1}s with code 0x{1:X8}" -f ((Get-Date) - $t0).TotalSeconds, $p.ExitCode) }
else {
    Write-Output ("game still running after $Seconds s, CPU {0:n1} s; windows:" -f $p.TotalProcessorTime.TotalSeconds)
    [K]::List([uint32]$p.Id) | ForEach-Object { "  $_" }
    Stop-Process -Id $p.Id -Force
}
Start-Sleep -Seconds 1
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000; StartTime = $t0 } -ErrorAction SilentlyContinue |
    Where-Object { $_.Message -match 'sanguo' } | ForEach-Object { "WER: " + (($_.Message -split "`n")[0..6] -join " | ") }
$after = Get-Traces
$new = Compare-Object @($before) @($after) | Where-Object SideIndicator -eq "=>" | ForEach-Object InputObject
if ($new) { Write-Output "NEW TRACES OUTSIDE THE GAME FOLDER:"; $new } else { Write-Output "no traces outside the game folder" }
$shotPath = Join-Path $game "shots"
if (Test-Path $shotPath) { Get-ChildItem $shotPath | ForEach-Object { "shot $($_.FullName)" } }
$log = Join-Path $game "ddraw_log.txt"
Write-Output "---- $log"
if (Test-Path $log) { Get-Content $log | Select-Object -First 120 }
