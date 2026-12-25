# Pictures of the main screens with the starter faces, in build\shots. Those named docs-* are for the project page.
. "$PSScriptRoot\ui.ps1"
$out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null
$dir = "$env:TEMP\pixoo shots $(Get-Random)"; New-Item -ItemType Directory "$dir\web" | Out-Null
Copy-Item "$Root\build\release\Pixoo Faces\Faces" "$dir\Faces" -Recurse; Copy-Item "$Root\gallery" "$dir\web\gallery" -Recurse
$s = Start-Process "$Root\build\filehost.exe" -ArgumentList "`"$dir\web`"" -PassThru -WindowStyle Hidden; while (-not (Test-Path "$dir\web\port.txt")) { Start-Sleep -Milliseconds 50 }; Start-Sleep -Milliseconds 100
$h = New-Rig $dir 'aquarium' "$dir\Faces"; $p = Start-App $dir @('--gallery-from', "http://localhost:$(Get-Content "$dir\web\port.txt")/gallery")
function Pick($n) { (Find $w $n).GetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern).Select() }
function ShotOf($h, $file) { $r = New-Object U+R; [void][U]::GetWindowRect($h, [ref]$r); $b = New-Object Drawing.Bitmap ($r.Rt - $r.L), ($r.B - $r.T), ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $g = [Drawing.Graphics]::FromImage($b); $dc = $g.GetHdc(); [void][U]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $b.Save($file); $g.Dispose(); $b.Dispose() }
function Top($like) { foreach ($t in $AE::RootElement.FindAll($TS::Children, (New-Object Windows.Automation.PropertyCondition $AE::ProcessIdProperty, $p.Id))) { if ($t.Current.Name -like $like) { return $t } } }
try {
    $w = Get-Win $p; Until 'starter face is on' { (Get-Content "$dir\status.txt") -match 'frames=32' }; Start-Sleep 1; Shot $p "$out\docs-window.png"
    foreach ($n in 'Clock', 'NFL', 'Weather', 'Twitch chat', 'Fireplace') { if (-not (Find $w "More for $n")) { throw "$n is missing" } }; 'PASS all starter faces are listed'
    Pick 'Get faces'; Until 'gallery' { Find $w 'Add NBA' }; if (-not (Find $w 'Added Clock')) { throw 'starter faces are not recognized' }; 'PASS starter faces count as added'; Start-Sleep 2; Shot $p "$out\docs-gallery.png"; Pick 'My faces'
    Click $w 'Show Clock now'; Until 'clock runs' { (Get-Content "$dir\status.txt") -match 'frames=1 ' }; Start-Sleep 1; Shot $p "$out\1-clock.png"
    Click $w 'Make a face'; Until 'face maker opens' { $script:m = Top '*ace maker*'; $script:m }; Start-Sleep 1; ShotOf ([IntPtr]$m.Current.NativeWindowHandle) "$out\2-maker-start.png"
    $x = Find $m 'Campfire'; if ($x) { $x.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep 1 }
    ShotOf ([IntPtr]$m.Current.NativeWindowHandle) "$out\docs-maker.png"
    $sw = $m.FindFirst($TS::Descendants, (New-Object Windows.Automation.PropertyCondition $AE::NameProperty, 'Show on Pixoo')); $n = [int]((Get-Content "$dir\status.txt") -replace '.*pictures=(\d+).*', '$1'); $sw.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle(); Until 'maker shows its work on the Pixoo' { [int]((Get-Content "$dir\status.txt") -replace '.*pictures=(\d+).*', '$1') -gt $n }
    $n++; $sw.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle(); Until 'and the clock comes back' { $c = Get-Content "$dir\status.txt"; $c -match 'frames=1 ' -and [int]($c -replace '.*pictures=(\d+).*', '$1') -gt $n }
    Set-Content "$dir\control.txt" 'off'; Until 'offline' { Find $w 'Check again' } 35; $d = [U]::GetDpiForWindow($p.MainWindowHandle) / 96; [void][U]::MoveWindow($p.MainWindowHandle, 40, 40, 880 * $d, 620 * $d, $true); Start-Sleep -Milliseconds 700; Shot $p "$out\3-small-offline.png"
    'PART shots PASSED'
} catch { "FAIL shots : $_"; Shot $p "$out\99-fail.png"; Get-Content "$dir\data\log.txt" | Select-Object -Last 10; exit 1 } finally { foreach ($q in $p, $s) { if (-not $q.HasExited) { $q.Kill() } }; Set-Content "$dir\control.txt" 'quit' }
