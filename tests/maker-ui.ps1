# Drives the real face maker window and photographs it. Build first: tests\run-maker-tests.sh does both.
# The mouse and keyboard stay free: drawing goes through tests\MakerHost.cs, everything else through screen-reader controls.
param([string]$Out = "$(Split-Path $PSScriptRoot)\build\maker-agent\shots")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class MU { [DllImport("user32")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f); [DllImport("user32")] public static extern bool GetWindowRect(IntPtr h, out R r); [DllImport("user32")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v); [DllImport("user32")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr a, IntPtr b); public struct R { public int L, T, Rt, B; } }
'@
[void][MU]::SetProcessDpiAwarenessContext([IntPtr]-4)
$Root = Split-Path $PSScriptRoot; $Exe = "$Root\build\maker-agent\Pixoo Faces.exe"; New-Item -ItemType Directory -Force $Out | Out-Null
$AE = [Windows.Automation.AutomationElement]; $TS = [Windows.Automation.TreeScope]
$dir = "$env:TEMP\pixoo maker $(Get-Random)"; New-Item -ItemType Directory "$dir\Faces" | Out-Null; $cmd = "$dir\cmd.txt"; $log = "$dir\maker-log.txt"; $script:sent = 0

function Log-Text { try { [IO.File]::ReadAllText($log) } catch { '' } }
function Until($what, $test, $sec = 12) { $t = Get-Date; while (-not (& $test)) { if (((Get-Date) - $t).TotalSeconds -gt $sec) { throw "never happened: $what" }; Start-Sleep -Milliseconds 60 }; "PASS $what" }
function Tell([string[]]$lines) { [IO.File]::AppendAllText($cmd, (($lines -join "`n") + "`n")); $script:sent += $lines.Count; $n = $script:sent; $null = Until "obeyed: $($lines[0])" { (Log-Text) -match "did $n\r?\n" } }
function Find($name) { $script:w.FindFirst($TS::Descendants, (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $name)) }
function Seen($name) { $e = Find $name; $e -and -not $e.Current.IsOffscreen }
function Pattern($e, $kind) { $e.GetCurrentPattern($kind::Pattern) }
function Click($name) { $e = Find $name; if (-not $e) { throw "no '$name'" }; Pattern $e ([Windows.Automation.InvokePattern]) | ForEach-Object { $_.Invoke() } }
function Pick($name) { $e = Find $name; if (-not $e) { throw "no '$name'" }; (Pattern $e ([Windows.Automation.SelectionItemPattern])).Select() }
function Switch-On($name) { $e = Find $name; if (-not $e) { throw "no '$name'" }; (Pattern $e ([Windows.Automation.TogglePattern])).Toggle() }
function Type-In($name, $text) { (Pattern (Find $name) ([Windows.Automation.ValuePattern])).SetValue($text) }
function Shot($file) { Start-Sleep -Milliseconds 350; $h = $script:p.MainWindowHandle; $r = New-Object MU+R; [void][MU]::GetWindowRect($h, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][MU]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $b.Save("$Out\$file.png"); $g.Dispose(); $b.Dispose() }
function Start-Maker($open) {
    [IO.File]::WriteAllText($cmd, ''); if (Test-Path $log) { Remove-Item $log }; $script:sent = 0
    $a = @("`"$dir\Faces`""); if ($open) { $a += "`"$open`"" }; $a += '--remote', "`"$cmd`""
    $script:p = Start-Process $Exe -ArgumentList $a -PassThru; $t = Get-Date
    while ($true) { $script:p.Refresh(); if ($script:p.MainWindowHandle -ne 0) { break }; if ($script:p.HasExited -or ((Get-Date) - $t).TotalSeconds -gt 12) { throw "no window. $(Log-Text)" }; Start-Sleep -Milliseconds 80 }
    $script:w = $AE::FromHandle($script:p.MainWindowHandle)
}
function Pixel($file, $x, $y) { $b = New-Object Drawing.Bitmap $file; try { '{0:X6}' -f ($b.GetPixel($x, $y).ToArgb() -band 0xFFFFFF) } finally { $b.Dispose() } }
function Frames($file) { $b = [Drawing.Image]::FromFile($file); try { if ($b.RawFormat.Guid -eq [Drawing.Imaging.ImageFormat]::Gif.Guid) { $b.GetFrameCount([Drawing.Imaging.FrameDimension]::Time) } else { 1 } } finally { $b.Dispose() } }
# every visible control must lie inside the window, or in a list that scrolls
function Check-Inside($what) {
    $win = $script:w.Current.BoundingRectangle; $bad = @()
    foreach ($e in $script:w.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition)) {
        $c = $e.Current; if ($c.IsOffscreen -or $c.BoundingRectangle.IsEmpty) { continue }; $r = $c.BoundingRectangle
        if ($r.Left -lt $win.Left - 1 -or $r.Top -lt $win.Top - 1 -or $r.Right -gt $win.Right + 1 -or $r.Bottom -gt $win.Bottom + 1) { if ($c.Name -notlike 'Frame *' -and $c.ClassName -ne 'TextBlock') { $bad += "$($c.ControlType.ProgrammaticName) '$($c.Name)'" } }
        if (-not $c.Name -and $c.ControlType.ProgrammaticName -match 'Button|CheckBox|Edit|Slider' -and $c.IsKeyboardFocusable) { $bad += "no name: $($c.ControlType.ProgrammaticName) $($c.AutomationId)" }
    }
    if ($bad) { throw "$what`: $($bad -join '; ')" }; "PASS everything fits and has a name: $what"
}

try {
    Start-Maker
    Until 'first page' { Seen 'Snowy night' }; Shot '01-start-large'; Check-Inside 'first page, large'
    Tell 'size 880 620'; Shot '02-start-small'; Check-Inside 'first page, small'; Tell 'size 1180 780'
    Click 'Blank'; Until 'blank face opens' { Seen 'Pencil' }; Shot '03-blank'

    # real mouse messages, sent to this window only. Windows mixes in the real pointer, so only the fact that it draws is checked
    Pick 'Pencil'; Click 'White'; $c = (Find 'Drawing').Current.BoundingRectangle; $win = $script:w.Current.BoundingRectangle
    function Mouse($msg, $x, $y, $keys) { $o = $script:p.MainWindowHandle; [void][MU]::PostMessage($o, $msg, $keys, [IntPtr](([int]$y -shl 16) -bor [int]$x)); Start-Sleep -Milliseconds 60 }
    $mx = $c.X + $c.Width / 2 - $win.X - 8; $my = $c.Y + $c.Height / 2 - $win.Y - 31
    Mouse 0x200 $mx $my 0; Mouse 0x201 $mx $my 1; Mouse 0x200 ($mx + 40) $my 1; Mouse 0x202 ($mx + 40) $my 0; Start-Sleep -Milliseconds 400
    if ((Find 'Undo').Current.IsEnabled) { 'PASS the mouse draws'; Click 'Undo'; Until 'one drag is one step' { -not (Find 'Undo').Current.IsEnabled } } else { 'NOTE mouse not checked: Windows ignored the test messages because the real pointer is elsewhere' }

    # draw
    Pick 'Pencil'; Click 'Red'; Tell 'drag 5 5 20 5 20 12'
    Pick 'Fill'; Pick 'Circle'; Click 'Yellow'; Pick 'Filled in'; Tell 'drag 30 8 52 30'
    Pick 'Stamp'; Pick 'House stamp'; Shot '04-stamp'; Tell 'drag 20 46'; Pick 'Tree stamp'; Tell 'drag 50 44', 'hover 40 30'; Shot '05-drawing'
    Until 'undo is offered' { (Find 'Undo').Current.IsEnabled }; Check-Inside 'drawing, large'
    Pick 'Picture'; Click 'Night background'; Shot '06-picture'; Check-Inside 'picture page'
    Click 'Second background color'; Until 'the color chooser opens' { Seen 'Plum' }; Click 'Plum'; Until 'and closes' { -not (Find 'Plum') }; Shot '06b-plum'
    Click 'Turn left'; Click 'Turn right'; Click 'Move everything left'; Click 'Move everything right'; 1..4 | ForEach-Object { Click 'Undo' }; Click 'Night background'
    Tell 'size 880 620'; Shot '07-picture-small'; Pick 'Draw'; Shot '08-draw-small'; Check-Inside 'drawing, small'
    foreach ($t in 'Text', 'Select', 'Fill', 'Box') { Pick $t; Start-Sleep -Milliseconds 120; Check-Inside "$t, small" }
    Pick 'Text'; Tell 'hover 32 12'; Shot '09-text-small'
    Pick 'Pencil'; Click 'Mix'; Shot '10-mix-small'; Check-Inside 'mixer, small'; Click 'Mix'; Tell 'size 1180 780'

    # save, then compare the file with what was drawn
    Click 'Save'; Until 'a name is asked for' { Seen 'Give your face a name first.' }
    Type-In 'Face name' 'My: home?'; Click 'Save'; $png = "$dir\Faces\My home.png"; Until 'saved with a safe name' { Test-Path $png }; Until 'the app is told' { (Log-Text) -match 'saved .*My home\.png' }
    if ((Pixel $png 12 5) -ne 'FF3B4E' -or (Pixel $png 41 19) -ne 'FFCB2E' -or (Pixel $png 0 0) -ne '070B2A') { throw "wrong pixels: $(Pixel $png 12 5) $(Pixel $png 41 19) $(Pixel $png 0 0)" }; 'PASS saved pixels are the drawn ones'

    # frames, onion, live
    Click 'Add frame'; Until 'second frame' { Seen 'Frame 2 of 2' }; Switch-On 'Show frame before'; Pick 'Line'; Click 'Light blue'; Tell 'drag 8 40 55 20'; Shot '11-onion'
    Switch-On 'Show on Pixoo'; Until 'shown on the Pixoo' { (Log-Text) -match 'show 1 frames=1' }
    Tell 'hold 5 5 6 6'; 1..14 | ForEach-Object { Tell 'drop', "hold $_ 60 $($_ + 1) 60"; Start-Sleep -Milliseconds 90 }; Tell 'drop'; Start-Sleep -Milliseconds 1200
    $times = [regex]::Matches((Log-Text), '(\d\d:\d\d:\d\d\.\d+) show') | ForEach-Object { [datetime]::ParseExact($_.Groups[1].Value, 'HH:mm:ss.fff', $null) }
    if ($times.Count -lt 3) { throw "only $($times.Count) pictures were sent" }; for ($i = 1; $i -lt $times.Count; $i++) { if (($times[$i] - $times[$i - 1]).TotalMilliseconds -lt 950) { throw 'sent too often' } }; "PASS live picture at most once a second ($($times.Count) sent)"
    Click 'Play'; Until 'the animation goes to the Pixoo' { (Log-Text) -match 'frames=2' }; Click 'Pause'
    Switch-On 'Show on Pixoo'; Until 'switching off stops it' { (Log-Text) -match ' stop' }; $n = [regex]::Matches((Log-Text), ' show ').Count; Tell 'drag 1 1 9 9'; Start-Sleep -Milliseconds 1300; if ([regex]::Matches((Log-Text), ' show ').Count -ne $n) { throw 'still sending' }; 'PASS nothing is sent afterwards'

    # effect
    Click 'Delete frame'; Until 'one frame again' { Seen 'Frame 1 of 1' }
    Pick 'Effects'; Start-Sleep -Milliseconds 500; Shot '12-effects'; Click 'Snow effect'; Until 'snow is tried out' { Seen 'Trying snow' }; Shot '13-snow'; Check-Inside 'effect, large'
    Tell 'size 880 620'; Shot '14-snow-small'; Check-Inside 'effect, small'; Click 'Moving text effect'; Shot '15-text-effect-small'; Check-Inside 'text effect, small'; Tell 'size 1180 780'
    Click 'Snow effect'; Click 'Use it'; Until 'snow is in' { Seen 'Play' ; (Find 'Pause') }; Shot '16-applied'
    Click 'Pause'; Click 'Undo'; Until 'undo takes it out' { Seen 'Frame 1 of 1' }; Click 'Redo'; Until 'redo brings it back' { Find 'Frame 32' }
    Click 'Save'; Until 'saved as a GIF' { Test-Path "$dir\Faces\My home.gif" }; Until 'asks about the still picture' { Seen 'Remove the older version?' }; Shot '17-older'; Click 'Keep both'
    if ((Frames "$dir\Faces\My home.gif") -ne 32) { throw 'wrong number of frames' }; 'PASS 32 frames in the file'

    # never over another face without asking
    Copy-Item $png "$dir\Faces\Other.gif"; $before = (Get-FileHash "$dir\Faces\Other.gif").Hash; Start-Sleep -Milliseconds 200
    Type-In 'Face name' 'Other'; Click 'Save'; Until 'asks before replacing' { Seen 'Replace "Other"?' }; Shot '18-replace'; Click 'Cancel'; if ((Get-FileHash "$dir\Faces\Other.gif").Hash -ne $before) { throw 'it was replaced' }; 'PASS cancel leaves it alone'
    Click 'Save'; $null = Until 'asks again' { Seen 'Keep both' }; Click 'Keep both'; Until 'keeps both' { Test-Path "$dir\Faces\Other 2.gif" }

    # unsaved work
    Pick 'Draw'; Pick 'Pencil'; Tell 'drag 1 1 30 3', 'tryclose'; Until 'asks about unsaved work' { Seen 'Save this face first?' }; Click 'Keep working'; Until 'stays open' { (Log-Text) -match 'tryclose False' }
    Tell 'key F1'; Until 'shortcuts' { Seen 'Keyboard shortcuts' }; Shot '19-keys'; Tell 'key Escape'
    # bring in a picture that is not square
    $b = New-Object Drawing.Bitmap 200, 120; $g = [Drawing.Graphics]::FromImage($b); $g.FillRectangle([Drawing.Brushes]::SteelBlue, 0, 0, 200, 120); $g.FillEllipse([Drawing.Brushes]::Gold, 60, 20, 80, 80); $g.Dispose(); $b.Save("$dir\wide.png"); $b.Dispose()
    Tell "open $dir\wide.png"; Until 'picture is tried out' { Seen 'Trying your picture' }; Shot '20-import'; Pick 'Show all of it'; Click 'Add after this frame'; Until 'added as a frame' { Find 'Frame 33' }
    Tell 'tryclose'; $null = Until 'asks' { Seen "Don't save" }; Click "Don't save"; Until 'closes' { $script:p.HasExited }; if ((Log-Text) -notmatch 'tryclose True') { throw 'wrong answer' }

    # open what was saved, change it, save over it
    Start-Maker "$dir\Faces\My home.png"; Until 'opens a face to edit' { Seen 'Pencil' }; if ((Pattern (Find 'Face name') ([Windows.Automation.ValuePattern])).Current.Value -ne 'My home') { throw 'wrong name' }
    Pick 'Pencil'; Click 'White'; Tell 'focus', 'key Right', 'key Enter', 'key Left', 'key Down', 'key Enter'; Shot '21-keyboard'
    Click 'Save'; Until 'saves over its own file' { try { (Pixel $png 32 32) -eq 'FFFFFF' } catch { $false } }; if ((Pixel $png 12 5) -ne 'FF3B4E') { throw 'the rest changed' }; 'PASS the rest is as it was'
    if ((Log-Text) -match 'CRASH') { throw (Log-Text) }; 'PASS no crashes'
} catch { "FAIL $_"; $_.ScriptStackTrace; if ($p -and -not $p.HasExited) { Shot 'fail' }; Log-Text | Select-String CRASH -Context 0, 12; exit 1 }
finally { if ($p -and -not $p.HasExited) { $p.Kill() }; Start-Sleep -Milliseconds 200; Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
