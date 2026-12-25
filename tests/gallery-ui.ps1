# The Get faces page against a stand-in gallery on this PC: browse, add, set up, update, share window, server gone.
. "$PSScriptRoot\ui.ps1"
$out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null
$dir = "$env:TEMP\pixoo app gallery $(Get-Random)"; $g = "$dir\web\gallery"; New-Item -ItemType Directory "$dir\Faces", "$g\faces" | Out-Null
$art = Get-Content "$Root\faces\art\art.json" -Raw | ConvertFrom-Json
foreach ($n in $art.PSObject.Properties) { $t = "$g\faces\$($n.Name)"; New-Item -ItemType Directory $t | Out-Null; Copy-Item "$Root\faces\art\$($n.Name).gif" $t; @{ name = $n.Value.name; description = $n.Value.description; category = 'Art'; author = 'Pixoo Faces'; picture = "$($n.Name).gif"; gallery = @{ added = '2026-12-25'; revision = 1 } } | ConvertTo-Json | Set-Content "$t\face.json" }
$t = "$g\faces\hello"; New-Item -ItemType Directory $t | Out-Null
function Put-Hello($rev, $color) {
    Set-Content "$t\hello.ps1" "Add-Type -AssemblyName System.Drawing; `$b = New-Object Drawing.Bitmap 64, 64; `$g = [Drawing.Graphics]::FromImage(`$b); `$g.Clear([Drawing.Color]::FromName('$color')); `$b.Save(`$env:FACE_OUTPUT); Write-Output `"problem: hello `$env:FACE_SET_WHO $rev `$env:FACE_SET_STYLE`"; while (`$true) { Start-Sleep 1 }"
    @{ name = 'Hello'; description = 'Says hello to someone.'; category = 'Other'; author = 'Sam'; script = 'hello.ps1'; preview = 'p.png'; gallery = @{ added = '2026-12-25'; revision = $rev }; settings = @(@{ name = 'WHO'; label = 'Who'; type = 'text'; required = $true }, @{ name = 'STYLE'; label = 'Style'; type = 'choice'; default = 'plain'; options = @(@{ value = 'plain'; label = 'Plain look'; picture = 'p.png' }, @{ value = 'fancy'; label = 'Fancy look'; picture = 'p.png' }) }) } | ConvertTo-Json -Depth 5 | Set-Content "$t\face.json"
    if (-not (Test-Path "$t\p.png")) { $b = New-Object Drawing.Bitmap 64, 64; $b.SetPixel(5, 5, 'Red'); $b.Save("$t\p.png"); $b.Dispose() }
    $r = powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$Root\tools\gallery-index.ps1" -Gallery $g; if ($LASTEXITCODE) { throw "index: $r" }
}
Put-Hello 1 'Red'
$s = Start-Process "$Root\build\filehost.exe" -ArgumentList "`"$dir\web`"" -PassThru -WindowStyle Hidden; while (-not (Test-Path "$dir\web\port.txt")) { Start-Sleep -Milliseconds 50 }; Start-Sleep -Milliseconds 100
# someone already has their own folder with that name, so the gallery's goes beside it
New-Item -ItemType Directory "$dir\Faces\hello" | Out-Null; Copy-Item "$t\p.png" "$dir\Faces\hello\p.png"; Set-Content "$dir\Faces\hello\face.json" '{"name":"Mine","picture":"p.png"}'
$h = New-Rig $dir '' "$dir\Faces"; $p = Start-App $dir @('--gallery-from', "http://localhost:$(Get-Content "$dir\web\port.txt")/gallery")
function Later($e) { $null = [powershell]::Create().AddScript({ param($e) $e.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }).AddArgument($e).BeginInvoke() }
function Pick($n) { (Find $w $n).GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select() }
function Dialog($title) { $c = New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, $title), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, ([Windows.Automation.ControlType]::Window)); $d = $AE::RootElement.FindFirst($TS::Children, $c); if (-not $d) { $d = $w.FindFirst($TS::Children, $c) }; $d }
function Like($x) { $w.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like $x } }
function Any($name) { $c = New-Object Windows.Automation.PropertyCondition $AE::ProcessIdProperty, $p.Id; foreach ($t in $AE::RootElement.FindAll($TS::Children, $c)) { $e = Find $t $name; if ($e) { return $e } } }
# a menu closes when another program takes the focus, so it is opened again if that happens
function Open-Menu($card, $item) { foreach ($try in 1..5) { Click $w "More for $card"; $t = Get-Date; while (-not (Any $item) -and ((Get-Date) - $t).TotalSeconds -lt 4) { Start-Sleep -Milliseconds 100 }; Start-Sleep -Milliseconds 250; if (Any $item) { return } }; throw "no menu with $item" }
function ShotOf($h, $file) { $r = New-Object U+R; [void][U]::GetWindowRect($h, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $gr = [Drawing.Graphics]::FromImage($b); $dc = $gr.GetHdc(); [void][U]::PrintWindow($h, $dc, 2); $gr.ReleaseHdc($dc); $b.Save($file); $gr.Dispose(); $b.Dispose() }
try {
    $w = Get-Win $p; Until 'own face is listed' { Find $w 'More for Mine' }
    Pick 'Get faces'; Until 'gallery lists faces' { Find $w 'Add Aquarium' }; Start-Sleep 1; Shot $p "$out\40-gallery.png"
    Pick 'Other'; Until 'category filter' { (Find $w 'Add Hello') -and -not (Find $w 'Add Aquarium') }; Pick 'All'
    Click $w 'Add Aquarium'; Until 'picture is added' { Find $w 'Added Aquarium' }
    Later (Find $w 'Add Hello'); Until 'live faces are explained once' { $script:d = Dialog 'Add Hello'; $script:d }; Start-Sleep -Milliseconds 300; ShotOf ([IntPtr]$d.Current.NativeWindowHandle) "$out\42-explain.png"; Click $d 'Add it'; Until 'live face is added' { Find $w 'Added Hello' }
    if (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like "*$dir*hello.ps1*" }) { throw 'it ran by itself' }; 'PASS nothing ran by itself'
    Pick 'My faces'; Until 'both are in My faces' { (Find $w 'Set up Hello') -and (Find $w 'Show Aquarium now') }; Later (Find $w 'Set up Hello'); Until 'set-up window' { $script:d = Dialog 'Set up Hello'; $script:d }; Start-Sleep -Milliseconds 300
    $e = $d.FindFirst($TS::Descendants, (New-Object Windows.Automation.AndCondition (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, 'Who'), (New-Object Windows.Automation.PropertyCondition $AE::ControlTypeProperty, ([Windows.Automation.ControlType]::Edit)))); $e.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue('World'); (Find $d 'Fancy look').GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select(); Click $d 'Save'
    Until 'runs with the setting and the style' { Like 'hello World 1 fancy' }
    if (-not (Test-Path "$dir\Faces\hello-2\hello.ps1") -or (Get-Content "$dir\Faces\hello\face.json") -notlike '*Mine*') { throw 'own face was touched' }; 'PASS own face with that name is untouched'
    Click $w 'Make Hello the default'; Put-Hello 2 'Blue'; Start-Sleep -Milliseconds 300; $p.Kill(); $p.WaitForExit(); $script:p = $p = Start-App $dir @('--gallery-from', "http://localhost:$(Get-Content "$dir\web\port.txt")/gallery"); $w = Get-Win $p; Pick 'Get faces'; Until 'update is offered' { Find $w 'Update Hello' } 15
    Until 'it runs while it is updated' { Like 'hello World 1 fancy' }; Click $w 'Update Hello'; Until 'updated' { Find $w 'Added Hello' }; Pick 'My faces'; Until 'new version keeps the setting and the style' { Like 'hello World 2 fancy' }
    Open-Menu 'Aquarium' 'Copy picture for sharing'; if (Any 'Share with the community') { throw 'offers to share a gallery face' }; 'PASS gallery faces are not offered for sharing'; Start-Sleep -Milliseconds 200
    Copy-Item "$Root\faces\art\fireplace.gif" "$dir\Faces\my-fire.gif"; $null = Until 'own picture' { Find $w 'More for My fire' }; Open-Menu 'My fire' 'Share with the community'; Later (Any 'Share with the community'); Until 'share asks to log in' { $script:d = Dialog 'Log in'; $script:d }; Start-Sleep -Milliseconds 400; ShotOf ([IntPtr]$d.Current.NativeWindowHandle) "$out\41-share.png"; Click $d 'Cancel'
    $s.Kill(); $p.Kill(); $p.WaitForExit(); $script:p = $p = Start-App $dir @('--gallery-from', "http://localhost:$(Get-Content "$dir\web\port.txt")/gallery"); $w = Get-Win $p; Pick 'Get faces'; Until 'list from last time when GitHub is away' { (Find $w 'Added Aquarium') -and (Like "GitHub can't be reached*") } 30
    'PART gallery PASSED'
} catch { "FAIL gallery : $_"; $w.FindAll($TS::Children, [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { if ($_.Current.ClassName -eq 'Window') { "open: $($_.Current.Name)"; $_.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "   " + $_.Current.Name } } }; Shot $p "$out\49-gallery-fail.png"; Get-Content "$dir\data\log.txt" | Select-Object -Last 10; exit 1 } finally { foreach ($x in $p, $s) { if ($x -and -not $x.HasExited) { $x.Kill() } }; Set-Content "$dir\control.txt" 'quit' }
