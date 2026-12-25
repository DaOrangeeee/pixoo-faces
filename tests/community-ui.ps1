# Logging in, sharing, reviewing, reporting and leaving, clicked through in the real app against stand-ins on this PC.
. "$PSScriptRoot\ui.ps1"
$out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null
$dir = "$env:TEMP\pixoo app community $(Get-Random)"; New-Item -ItemType Directory "$dir\Faces\hello", "$dir\web\gallery" | Out-Null
Copy-Item "$Root\faces\art\fireplace.gif" "$dir\Faces\my-fire.gif"
$b = New-Object Drawing.Bitmap 64, 64; $g = [Drawing.Graphics]::FromImage($b); $g.Clear('DarkSlateBlue'); $g.FillEllipse([Drawing.Brushes]::Gold, 12, 12, 40, 40); $b.Save("$dir\Faces\hello\p.png"); $g.Dispose(); $b.Dispose()
Set-Content "$dir\Faces\hello\hello.ps1" "# Shows the weather`n`$r = Invoke-RestMethod 'https://example.com/weather'`nCopy-Item `"`$PSScriptRoot\p.png`" `$env:FACE_OUTPUT`nwhile (`$true) { Start-Sleep 60 }"
Set-Content "$dir\Faces\hello\face.json" '{"name":"Sunny","description":"A sun for sunny days.","category":"Time and weather","script":"hello.ps1","preview":"p.png"}'
Copy-Item "$Root\gallery\index.json" "$dir\web\gallery"
$s = Start-Process "$Root\build\filehost.exe" -ArgumentList "`"$dir\web`"" -PassThru -WindowStyle Hidden; $cs = Start-Process "$Root\build\communityhost.exe" -ArgumentList "`"$dir`"" -PassThru -WindowStyle Hidden
while (-not (Test-Path "$dir\web\port.txt") -or -not (Test-Path "$dir\community.txt")) { Start-Sleep -Milliseconds 50 }; Start-Sleep -Milliseconds 150
$h = New-Rig $dir '' "$dir\Faces"; $run = @('--gallery-from', "http://localhost:$(Get-Content "$dir\web\port.txt")/gallery", '--community-from', (Get-Content "$dir\community.txt")); $p = Start-App $dir $run
$CT = [Windows.Automation.ControlType]; $script:todo = @()
function Later($e) { $x = [powershell]::Create().AddScript({ param($e) $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }).AddArgument($e); $null = $x.BeginInvoke(); $script:todo += $x }
function Pick($n) { (Find $w $n).GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select() }
# a window of the app by its title, also when it belongs to another one
function Win($title) { $c = New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $title), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, $CT::Window); $d = $w.FindFirst($TS::Descendants, $c); if (-not $d) { $d = $AE::RootElement.FindFirst($TS::Children, $c) }; $d }
function Wait-Win($title) { Until "window: $title" { $script:d = Win $title; $script:d } | Out-Host; Start-Sleep -Milliseconds 250 }
function Any($name) { $c = New-Object Windows.Automation.PropertyCondition $AE::ProcessIdProperty, $p.Id; foreach ($t in $AE::RootElement.FindAll($TS::Children, $c)) { $e = Find $t $name; if ($e) { return $e } } }
function Like($x, $in = $w) { $in.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like $x } }
function Fill($d, $name, $text) { $e = $d.FindFirst($TS::Descendants, (New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $name), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, $CT::Edit))); $e.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue($text) }
function ShotOf($d, $file) { $h = [IntPtr]$d.Current.NativeWindowHandle; $r = New-Object U+R; [void][U]::GetWindowRect($h, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $gr = [Drawing.Graphics]::FromImage($b); $dc = $gr.GetHdc(); [void][U]::PrintWindow($h, $dc, 2); $gr.ReleaseHdc($dc); $b.Save("$out\$file.png"); $gr.Dispose(); $b.Dispose() }
# a menu closes when another program takes the focus, so it is opened again if that happens
function Menu($card, $item) { foreach ($try in 1..5) { Click $w "More for $card"; $t = Get-Date; while (-not ($e = Any $item) -and ((Get-Date) - $t).TotalSeconds -lt 4) { Start-Sleep -Milliseconds 100 }; Start-Sleep -Milliseconds 250; if ($e -and (Any $item)) { try { $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); return } catch [Windows.Automation.ElementNotAvailableException] { } } }; throw "no menu with $item" }
try {
    $w = Get-Win $p; Until 'faces are listed' { (Find $w 'More for My fire') -and (Find $w 'More for Sunny') }
    # share: log in on the way
    Menu 'My fire' 'Share with the community'; Wait-Win 'Log in'; ShotOf $d '50-login'; Click $d 'Continue with Google'
    Wait-Win 'Share My fire'; Fill $d 'What does it show?' 'A cosy fire.'; Fill $d 'Your nickname' 'Ann'; ShotOf $d '51-share'; Later (Find $d 'Share'); Until 'it is sent' { Like 'Sent. "My fire" appears*' }
    Menu 'Sunny' 'Share with the community'; Wait-Win 'Share Sunny'; Until 'nickname is remembered' { ($d.FindAll($TS::Descendants, (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, $CT::Edit)) | Where-Object { $_.Current.Name -eq 'Your nickname' }).GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -eq 'Ann' }; Later (Find $d 'Share'); Until 'script face is sent' { Like 'Sent. "Sunny" appears*' }
    # the account shows them, and has no owner button
    Pick 'Get faces'; Until 'account button' { Find $w 'Account' }; Later (Find $w 'Account'); Wait-Win 'Your account'; Until 'both wait' { @(Like 'Waiting for an answer' $d).Count -eq 2 }; if (Find $d 'Review faces') { if (-not (Find $d 'Review faces').Current.IsOffscreen) { throw 'review button for a normal person' } }; 'PASS no review button for others'
    if (Find $w 'Add My fire') { throw 'shown before it was approved' }; 'PASS nothing appears before approval'
    Later (Find $d 'Log out'); Until 'logged out' { Find $w 'Log in' }
    # the owner
    Later (Find $w 'Log in'); Wait-Win 'Log in'; Click $d 'Continue with GitHub'; Wait-Win 'Your account'; Until 'owner sees how many wait' { Find $w 'Account (2)' }; Until 'review button' { $e = Find $d 'Review faces'; $e -and -not $e.Current.IsOffscreen }; Later (Find $d 'Review faces'); Wait-Win 'Review faces'
    Until 'the first one is open' { Find $d 'Approve' }; Start-Sleep -Milliseconds 400; ShotOf $d '52-review-picture'; Later (Find $d 'Approve'); Until 'the script face is next' { (Find $d 'Copy the code') -and (Find $d 'Approve') -and -not (Find $d 'My fire') }
    Until 'its web address is pointed out' { Like '*hello.ps1, line 2*' $d }; ShotOf $d '53-review-script'; Later (Find $d 'Approve'); Wait-Win 'Approve Sunny'; ShotOf $d '54-approve'; Click $d 'Approve'; $script:d = Win 'Review faces'; Until 'queue is empty' { Find $d 'Nothing is waiting. Well done.' }
    $d.GetCurrentPattern([Windows.Automation.WindowPattern]::Pattern).Close(); Until 'both are in the gallery' { (Find $w 'Add My fire') -and (Find $w 'Add Sunny') }; Start-Sleep 1; Shot $p "$out\55-gallery-shared.png"
    # anyone can add them; shared scripts are always explained
    Click $w 'Add My fire'; Until 'picture is added' { Find $w 'Added My fire' }; Later (Find $w 'Add Sunny'); Wait-Win 'Add Sunny'; Until 'says who made it' { Like '*someone from the community made*' $d }; Click $d 'Add it'; Until 'script face is added' { Find $w 'Added Sunny' }; if (-not (Test-Path "$dir\Faces\sunny\hello.ps1") -or -not (Test-Path "$dir\Faces\my-fire\picture.gif")) { throw "folders: $((Get-ChildItem "$dir\Faces").Name)" }; 'PASS folders have readable names'
    # report, then the owner removes it with a message
    Menu 'Sunny' 'Report this face'; Wait-Win 'Report Sunny'; Fill $d 'What is wrong?' 'Wrong weather'; Click $d 'Report'; Until 'thanks' { Like 'Thank you. A person*' }
    Later (Find $w 'Account'); Wait-Win 'Your account'; Until 'review button again' { $e = Find $d 'Review faces'; $e -and -not $e.Current.IsOffscreen }; Later (Find $d 'Review faces'); Wait-Win 'Review faces'; (Find $d 'Reported').GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select()
    Until 'the report is there' { (Find $d 'Reported: Wrong weather') -and (Find $d 'Remove from gallery') }; ShotOf $d '56-reported'; Later (Find $d 'Remove from gallery'); Wait-Win 'Remove Sunny'; Fill $d 'A message for the sender (optional)' 'It shows the wrong weather'; Click $d 'Remove'; $script:d = Win 'Review faces'; Until 'no reports left' { Find $d 'No reports.' }
    # ban and lift
    (Find $d 'In the gallery').GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select(); Until 'ban button' { Find $d 'Ban sender' }; Later (Find $d 'Ban sender'); Wait-Win 'Ban Ann'; Fill $d 'Why? (only you see this)' 'Testing'; Click $d 'Ban'; $script:d = Win 'Review faces'; Until 'their faces are gone' { Find $d 'Nobody shared a face yet.' }
    (Find $d 'Banned').GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select(); Until 'ban is listed' { (Find $d 'Ann') -and (Find $d 'Lift the ban') }; ShotOf $d '57-banned'; Later (Find $d 'Lift the ban'); Until 'ban is lifted' { Find $d 'Nobody is banned.' }; $d.GetCurrentPattern([Windows.Automation.WindowPattern]::Pattern).Close(); Until 'gone for everyone' { -not (Find $w 'Added My fire') }
    # the login survives a restart; the sender reads why; the account can go
    $p.Kill(); $p.WaitForExit(); $script:p = $p = Start-App $dir $run; $w = Get-Win $p; Click $w 'Settings'; Until 'settings show the account and the star' { (Find $w 'Star on GitHub') -and (Find $w 'Community account') }; Until 'still logged in' { Like 'Account' }; (Find $w 'Star on GitHub').SetFocus(); Start-Sleep -Milliseconds 300; Shot $p "$out\58-settings.png"; Click $w 'Cancel'
    Pick 'Get faces'; Later (Find $w 'Account'); Wait-Win 'Your account'; Later (Find $d 'Log out'); Until 'logged out again' { Find $w 'Log in' }; Later (Find $w 'Log in'); Wait-Win 'Log in'; Click $d 'Continue with Google'; Wait-Win 'Your account'; Until 'the sender reads why' { Like '*It shows the wrong weather' $d }; ShotOf $d '59-account'
    Later (Find $d 'Delete account'); Wait-Win 'Delete your account'; Click $d 'Delete it'; Until 'account is deleted' { Like 'Your account is deleted.' }; if (Test-Path "$dir\data\account.json") { throw 'login file left' }
    'PART community PASSED'
} catch { "FAIL community : $_ $($_.ScriptStackTrace)"; Shot $p "$out\59-community-fail.png"; try { $x = Win 'Review faces'; if ($x) { ShotOf $x '59-community-fail2' } } catch { }; Get-Content "$dir\data\log.txt" | Select-Object -Last 10; exit 1 } finally { foreach ($x in $p, $s, $cs) { if ($x -and -not $x.HasExited) { $x.Kill() } }; Set-Content "$dir\control.txt" 'quit' }
