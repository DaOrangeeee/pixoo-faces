# Tests of the finished app window against the stand-in Pixoo. Run each part on its own: -Part window | default | lost | buttons | menus | extras
param([Parameter(Mandatory)][string]$Part)
. "$PSScriptRoot\ui.ps1"
$dir = "$env:TEMP\pixoo app $Part $(Get-Random)"; New-Item -ItemType Directory "$dir\Faces\live" | Out-Null
Copy-Item "$Root\faces\art\*.gif" "$dir\Faces"
Set-Content "$dir\Faces\live\face.json" '{"name":"Live","script":"run.ps1"}'
Set-Content "$dir\Faces\live\run.ps1" @'
Add-Type -AssemblyName System.Drawing
$b = New-Object Drawing.Bitmap 64, 64; $b.SetPixel(1, 1, 'Red'); $b.Save($env:FACE_OUTPUT)
$c = Start-Process ping.exe '-t', '127.0.0.1' -WindowStyle Hidden -PassThru
Set-Content "$PSScriptRoot\pids.txt" "$PID $($c.Id)"
while ($true) { Start-Sleep 1 }
'@
function Status { try { [IO.File]::ReadAllText("$dir\status.txt") } catch { '' } }
function Pids { $null = Until 'script and its child are running' { (Get-Content "$dir\Faces\live\pids.txt" -ErrorAction SilentlyContinue) -match '\d+ \d+' }; (Get-Content "$dir\Faces\live\pids.txt") -split ' ' }
function Gone($ids) { -not (Get-Process -Id $ids -ErrorAction SilentlyContinue) }
$h = New-Rig $dir $(if ($Part -in 'window', 'lost') { 'live' } else { '' }) "$dir\Faces"; $p = Start-App $dir @()
try {
    $w = Get-Win $p
    if ($Part -eq 'window') {
        $ids = Pids; $hw = $p.MainWindowHandle
        [void][U]::PostMessage($hw, 0x10, 0, 0); Until 'closing hides the window' { -not [U]::IsWindowVisible($hw) }
        Start-Sleep 1; if ($p.HasExited -or (Gone $ids)) { throw 'it did not keep running' }; 'PASS app and script keep running'
        $second = Start-App $dir @(); if (-not $second.WaitForExit(8000)) { throw 'two copies' }; 'PASS second copy exits'
        Until 'and opens the first one' { [U]::IsWindowVisible($hw) }
        $w = $AE::FromHandle($hw); Click $w 'Settings'; Start-Sleep -Milliseconds 300; Click $w 'Quit Pixoo Faces'
        if (-not $p.WaitForExit(8000)) { throw 'did not quit' }; 'PASS quit'; Until 'script and child ended with it' { Gone $ids } 5
    }
    if ($Part -eq 'buttons') {
        # the buttons under the preview
        New-Item -ItemType Directory "$dir\Faces\score" | Out-Null; Copy-Item "$dir\Faces\live\run.ps1" "$dir\Faces\score"
        Set-Content "$dir\Faces\score\face.json" '{"name":"Score","script":"run.ps1","live":true,"settings":[{"name":"WHO","type":"text","default":"Mia"},{"name":"THIRD","type":"text"},{"name":"N","type":"number","default":"4"},{"name":"DONE","type":"switch"}],"buttons":[{"label":"{WHO}","add":"N"},{"label":"{THIRD}","add":"N"},{"label":"Milk","flip":"DONE"},{"label":"New game","set":{"N":"0"}},{"label":"Hey","press":"HEY"}]}'
        function Kept($t) { try { (Get-Content "$dir\data\face-settings.json" -Raw) -match $t } catch { $false } }
        Until 'the face is there' { Find $w 'Show Score now' }; if (Find $w 'Mia plus') { throw 'buttons of a face that is not on' }; Click $w 'Show Score now'; Until 'its buttons come' { Find $w 'Mia plus' }; if (Find $w ' plus') { throw 'a button without a name' }; 'PASS a button without a name is hidden'
        Click $w 'Mia plus'; Until 'plus' { Kept '"N":"5"' }; Click $w 'Mia minus'; Until 'minus' { Kept '"N":"4"' }; (Find $w 'Milk').GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle(); Until 'switch' { Kept '"DONE":"1"' }; Click $w 'New game'; Until 'sets a value' { Kept '"N":"0"' }; Until 'the number in the window' { Find $w '0' }
        Click $w 'Hey'; $live = { Get-ChildItem $dir -Recurse -Filter live.json | ForEach-Object { [IO.File]::ReadAllText($_.FullName) } }; Until 'the script is told' { "$(& $live)" -match 'HEY' }; Click $w 'Show Live now'; Until 'they go with the face' { -not (Find $w 'Mia plus') }
    }
    if ($Part -eq 'lost') {
        $ids = Pids; $p.Kill(); Until 'script and child end even when the app is killed' { Gone $ids } 5
    }
    if ($Part -eq 'default') {
        $null = Until 'cards listed' { Find $w 'Make Fireplace the default' }
        Start-Sleep 1; if ((Status) -notmatch 'pictures=0') { throw 'showed something without being asked' }; 'PASS nothing is shown before a choice'
        Click $w 'Make Fireplace the default'; Until 'default is shown' { (Status) -match 'pictures=1 frames=24' }
        Click $w 'Show Rainy city now'; Until 'show now' { (Status) -match 'pictures=2 frames=24' }
        $box = Find $w 'Search faces'; $box.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue('rain'); Until 'search' { (Find $w 'More for Rainy city') -and -not (Find $w 'More for Fireplace') }
        $p.Kill(); $p.WaitForExit(); $script:p = $p = Start-App $dir @('--tray'); Until 'default comes back at the next start' { (Status) -match 'pictures=3 frames=24' }
        $p.Refresh(); if ($p.MainWindowHandle -ne 0) { throw 'window opened with --tray' }; 'PASS starts quietly'
        Set-Content "$dir\control.txt" 'off'; Until 'power cut' { (Status) -match '^off' }; Start-Sleep 12; Set-Content "$dir\control.txt" 'on'; Until 'picture is sent again' { (Status) -match 'pictures=4 frames=24' } 25
    }
    if ($Part -eq 'menus') {
        Add-Type @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class M { delegate bool P(IntPtr h, IntPtr l); [DllImport("user32")] static extern bool EnumWindows(P p, IntPtr l); [DllImport("user32")] static extern uint GetWindowThreadProcessId(IntPtr h, out int p); [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n); [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
 public static IntPtr[] All(int pid, string cls, bool visible) { var r = new List<IntPtr>(); EnumWindows((h, l) => { int p; GetWindowThreadProcessId(h, out p); var s = new StringBuilder(200); GetClassName(h, s, 200); if (p == pid && s.ToString().StartsWith(cls) && (!visible || IsWindowVisible(h))) r.Add(h); return true; }, IntPtr.Zero); return r.ToArray(); } }
'@
        $out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null; $hw = $p.MainWindowHandle
        function ShotOf($h, $file) { $r = New-Object U+R; [void][U]::GetWindowRect($h, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][U]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $b.Save($file); $g.Dispose(); $b.Dispose() }
        function Popups { [M]::All($p.Id, 'HwndWrapper', $true) | Where-Object { $_ -ne $hw } }
        function MenuItem($name) { foreach ($h in Popups) { $e = Find ($AE::FromHandle($h)) $name; if ($e) { return $e } } }
        $null = Until 'connected' { Find $w 'Pixoo connected' }
        $null = Until 'card is there' { Find $w 'Make Fireplace the default' }; Click $w 'Make Fireplace the default'; $null = Until 'default' { (Status) -match 'pictures=1' }
        Click $w 'More for Fireplace'; Until 'card menu opens' { MenuItem 'Stop using as default' }; Start-Sleep -Milliseconds 300; ShotOf @(Popups)[0] "$out\5-card-menu.png"
        (MenuItem 'Stop using as default').GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); Until 'default can be cleared' { Find $w 'Make Fireplace the default' }
        # what Windows sends when the icon by the clock is right-clicked
        foreach ($h in [M]::All($p.Id, 'WindowsForms10', $false)) { 1..3 | ForEach-Object { [void][U]::PostMessage($h, 0x800, $_, 0x205) } }
        Until 'tray menu opens' { MenuItem 'Show a face' }
        (MenuItem 'Show a face').GetCurrentPattern([Windows.Automation.ExpandCollapsePattern]::Pattern).Expand(); Until 'faces listed in it' { MenuItem 'Rainy city' }; Start-Sleep -Milliseconds 400; $i = 0; foreach ($h in Popups) { $i++; ShotOf $h "$out\6-tray-$i.png" }
        (MenuItem 'Rainy city').GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); Until 'tray switches the face' { (Status) -match 'pictures=2' }
        Click $w 'Settings'; $n = Find $w 'Turn the Pixoo screen off at night'; $n.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle(); $now = Get-Date
        $n = Find $w 'Screen off from'; $n.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue('late'); Click $w 'Save'; Until 'bad time is explained' { Find $w 'Type both times, like 11:00 PM and 7:00 AM.' }
        $n.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue($now.AddMinutes(-60).ToShortTimeString()); (Find $w 'Screen on again at').GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue($now.AddMinutes(60).ToShortTimeString()); Click $w 'Save'
        Until 'night turns the screen off' { (Status) -match 'screen=0' }; Start-Sleep -Milliseconds 500; Shot $p "$out\7-night.png"
    }
    if ($Part -eq 'extras') {
        $out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null
        function Any($name) { $c = New-Object Windows.Automation.PropertyCondition $AE::ProcessIdProperty, $p.Id; foreach ($t in $AE::RootElement.FindAll($TS::Children, $c)) { $e = Find $t $name; if ($e) { return $e } } }
        function Press($name) { (Any $name).GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
        $null = Until 'connected' { Find $w 'Pixoo connected' }
        $null = Until 'card is there' { Find $w 'More for Live' }; Click $w 'More for Live'; Until 'background switch is in the menu' { Any 'Run in background' }; Press 'Run in background'; $ids = Pids; Until 'card says so' { Find $w 'Running in the background' }
        Click $w 'Show Fireplace now'; Until 'another face is on' { (Status) -match 'frames=24' }; if (Gone $ids) { throw 'background script ended' }; 'PASS script keeps running behind it'
        Set-Content "$dir\Faces\live\face.json" '{"name":"Live","script":"run.ps1","keys":["TEST_TOKEN"]}'
        Until 'card asks to be set up' { Find $w 'Set up Live' }
        Start-Sleep -Milliseconds 400; Shot $p "$out\8-needs-key.png"
        # the window waits for an answer, so its button is pressed from another thread
        $job = [powershell]::Create().AddScript({ param($e) $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }).AddArgument((Find $w 'Set up Live')); $null = $job.BeginInvoke()
        $isKeys = New-Object Windows.Automation.PropertyCondition $AE::NameProperty, 'Set up Live'
        Until 'set-up window opens' { $script:dlg = $AE::RootElement.FindFirst($TS::Children, $isKeys); if (-not $script:dlg) { $script:dlg = $w.FindFirst($TS::Children, (New-Object Windows.Automation.AndCondition $isKeys, (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, ([Windows.Automation.ControlType]::Window)))) }; $script:dlg }; Start-Sleep -Milliseconds 400
        $box = $dlg.FindFirst($TS::Descendants, (New-Object Windows.Automation.PropertyCondition $AE::IsPasswordProperty, $true)); $box.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue('made-up-123')
        $h2 = [IntPtr]$dlg.Current.NativeWindowHandle; $r = New-Object U+R; [void][U]::GetWindowRect($h2, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][U]::PrintWindow($h2, $dc, 2); $g.ReleaseHdc($dc); $b.Save("$out\9-keys.png")
        Click $dlg 'Save'; Until 'script runs with its key and is shown' { Find $w 'Show Live again' }
        # color calibration: three rounds on the Pixoo, then the check picture and saving
        function Sent { [int]([regex]::Match((Status), 'pictures=(\d+)').Groups[1].Value) }
        function Round($press, $what) { $before = Sent; Click $dlg $press; Until $what { (Sent) -gt $before }; Start-Sleep -Milliseconds 300 }
        function Bar($n) { $dlg.FindFirst($TS::Descendants, (New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $n), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, ([Windows.Automation.ControlType]::Slider)))) }
        function ShotDlg($file) { $h2 = [IntPtr]$dlg.Current.NativeWindowHandle; $r = New-Object U+R; [void][U]::GetWindowRect($h2, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][U]::PrintWindow($h2, $dc, 2); $g.ReleaseHdc($dc); $b.Save($file) }
        Click $w 'Settings'; $job = [powershell]::Create().AddScript({ param($e) $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }).AddArgument((Find $w 'Calibrate the colors')); $null = $job.BeginInvoke()
        $isCal = New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, 'Color calibration'), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, ([Windows.Automation.ControlType]::Window))
        Until 'calibration opens' { $script:dlg = $w.FindFirst($TS::Children, $isCal); if (-not $script:dlg) { $script:dlg = $AE::RootElement.FindFirst($TS::Children, $isCal) }; $script:dlg }; Start-Sleep -Milliseconds 400; ShotDlg "$out\10-color-1.png"
        Round 'Start' 'nine boxes are on the Pixoo'; ShotDlg "$out\10-color-2.png"; Shot $p "$out\10-color-boxes.png"; Round 'Box 6' 'second round'; Shot $p "$out\10-color-boxes2.png"; Round 'Box 5' 'third round'; Round 'Box 5' 'check picture'; ShotDlg "$out\10-color-3.png"; Shot $p "$out\10-color-check.png"
        Until 'sliders took it over' { (Bar 'Blue').GetCurrentPattern([Windows.Automation.RangeValuePattern]::Pattern).Current.Value -eq 66 }; $before = Sent; (Bar 'Green').GetCurrentPattern([Windows.Automation.RangeValuePattern]::Pattern).SetValue(80); Until 'a slider changes the picture' { (Sent) -gt $before }
        Click $dlg 'Save'; Until 'colors are kept' { (Get-Content "$dir\data\settings.json" -Raw -ErrorAction SilentlyContinue) -match '"ColorRed":100,"ColorGreen":80,"ColorBlue":66' }; Until 'settings say so' { Find $w 'On: red 100%, green 80%, blue 66%' }; Shot $p "$out\10-color-settings.png"; Click $w 'Cancel'; Until 'the face is back' { Find $w 'Show Live again' }
        if ((Get-Content "$dir\data\keys.json" -Raw) -match 'made-up') { throw 'key is readable' }; 'PASS key is encrypted'
    }
    if ((Status) -notmatch 'errors=\s*$') { throw (Status) }
    "PART $Part PASSED"
} catch { "FAIL $Part : $_"; Get-Content "$dir\data\log.txt" | Select-Object -Last 8; exit 1 }
finally { if (-not $p.HasExited) { $p.Kill() }; Set-Content "$dir\control.txt" 'quit' }
