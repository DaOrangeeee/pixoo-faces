# Helpers for driving the real app window against the stand-in Pixoo.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class U { [DllImport("user32")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f); [DllImport("user32")] public static extern bool GetWindowRect(IntPtr h, out R r); [DllImport("user32")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v); [DllImport("user32")] public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int t,bool p); [DllImport("user32")] public static extern bool PostMessage(IntPtr h,uint m,IntPtr a,IntPtr b); [DllImport("user32")] public static extern bool IsWindowVisible(IntPtr h); [DllImport("user32")] public static extern uint GetDpiForWindow(IntPtr h); public struct R { public int L, T, Rt, B; } }
'@
[void][U]::SetProcessDpiAwarenessContext([IntPtr]-4)
$Root = Split-Path $PSScriptRoot; $App = "$Root\build\stage\Pixoo Faces.exe"
$AE = [Windows.Automation.AutomationElement]; $TS = [Windows.Automation.TreeScope]
function New-Rig($dir, $default, $faces) {
    New-Item -ItemType Directory -Force "$dir\data" | Out-Null; Set-Content "$dir\control.txt" 'on'
    $h = Start-Process "$Root\build\fakehost.exe" -ArgumentList "`"$dir`"" -PassThru -WindowStyle Hidden
    $t = Get-Date; while (-not (Test-Path "$dir\port.txt")) { if (((Get-Date) - $t).TotalSeconds -gt 10) { throw 'the stand-in Pixoo did not start' }; Start-Sleep -Milliseconds 50 }; Start-Sleep -Milliseconds 100
    @{ PixooAddress = "localhost:$(Get-Content "$dir\port.txt")"; DefaultFace = $default; FacesFolder = $faces; TrayHintShown = $true; TutorialDone = $true; CheckForUpdates = $false } | ConvertTo-Json | Set-Content "$dir\data\settings.json"
    return $h
}
function Start-App($dir, [string[]]$more) { Start-Process $App -ArgumentList (@('--data', "`"$dir\data`"") + $more) -PassThru }
function Get-Win($p, $sec = 30) { $t = Get-Date; while (((Get-Date) - $t).TotalSeconds -lt $sec) { $p.Refresh(); if ($p.MainWindowHandle -ne 0) { return $AE::FromHandle($p.MainWindowHandle) }; Start-Sleep -Milliseconds 100 }; throw 'no window' }
function Find($w, $name) { $w.FindFirst($TS::Descendants, (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $name)) }
function Click($w, $name) { $e = Find $w $name; if (-not $e) { throw "no '$name'" }; $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Shot($p, $file) { $r = New-Object U+R; [void][U]::GetWindowRect($p.MainWindowHandle, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][U]::PrintWindow($p.MainWindowHandle, $dc, 2); $g.ReleaseHdc($dc); $b.Save($file); $g.Dispose(); $b.Dispose() }
function Until($what, $test, $sec = 20) { $t = Get-Date; while (-not (& $test)) { if (((Get-Date) - $t).TotalSeconds -gt $sec) { throw "never happened: $what" }; Start-Sleep -Milliseconds 100 }; "PASS $what" }
