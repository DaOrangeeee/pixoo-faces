# Installs a made-up version 9.9.9 over a copy of the app, from a stand-in GitHub. Also shows the first-time tutorial.
. "$PSScriptRoot\ui.ps1"
$dir = "$env:TEMP\pixoo app update $(Get-Random)"; $web = "$dir\web"; $home1 = "$dir\Pixoo Faces"; New-Item -ItemType Directory $web, $home1, "$dir\new\Pixoo Faces" | Out-Null
$out = "$Root\build\shots"; New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item "$Root\build\release\Pixoo Faces\Faces" "$home1\Faces" -Recurse; Set-Content "$home1\Faces\mine.txt" 'keep me'
Copy-Item "$Root\build\stage\Pixoo Faces.exe" $home1; Copy-Item "$Root\build\next\Pixoo Faces.exe" "$dir\new\Pixoo Faces"; Set-Content "$dir\new\Pixoo Faces\READ ME.txt" 'new notes'
Compress-Archive "$dir\new\Pixoo Faces" "$web\PixooFaces.zip"
$g = Start-Process "$Root\build\filehost.exe" -ArgumentList "`"$web`"" -PassThru -WindowStyle Hidden; while (-not (Test-Path "$web\port.txt")) { Start-Sleep -Milliseconds 50 }; Start-Sleep -Milliseconds 100; $url = "http://localhost:$(Get-Content "$web\port.txt")"
function Publish($sha) { @{ tag_name = 'v9.9.9'; assets = @(@{ name = 'PixooFaces.zip'; browser_download_url = "$url/PixooFaces.zip"; digest = "sha256:$sha" }) } | ConvertTo-Json -Depth 5 | Set-Content "$web\latest" }
Publish ('0' * 64)
$h = New-Rig $dir '' ''; Set-Content "$dir\data\settings.json" "{`"PixooAddress`":`"$((Get-Content "$dir\data\settings.json" | ConvertFrom-Json).PixooAddress)`"}"; Set-Content "$dir\control.txt" 'off'; Start-Sleep -Milliseconds 300
$exe = "$home1\Pixoo Faces.exe"; $more = '--data', "`"$dir\data`"", '--update-from', "$url/latest"
try {
    $p = Start-Process $exe -ArgumentList ($more + '--tray') -PassThru; Until 'started by the clock, it tells about the update' { (Get-Content "$dir\data\log.txt" -ErrorAction SilentlyContinue) -match 'Offered version 9.9.9 by the clock' }
    $p.Refresh(); if ($p.MainWindowHandle -ne 0) { throw 'window opened by itself' }; $p.Kill(); $p.WaitForExit()
    $p = Start-Process $exe -ArgumentList $more -PassThru
    $w = Get-Win $p; Until 'tutorial opens at the first start' { Find $w 'Connect your Pixoo 64' }; Until 'it helps when no Pixoo is found' { Find $w "If it isn't found" } 25; Start-Sleep -Milliseconds 300; Shot $p "$out\10-tutorial-missing.png"
    $good = (Get-Content "$dir\data\settings.json" -Raw | ConvertFrom-Json).PixooAddress; $box = Find $w 'Pixoo address'; $v = $box.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern); $v.SetValue('hello'); Click $w 'Use this address'; Until 'nonsense address is refused' { $w.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like "That doesn't look like an address*" } }
    if (-not (Find $w 'Find it automatically')) { throw 'no way back to automatic' }; 'PASS there is a way back to automatic'; Set-Content "$dir\control.txt" 'on'; Until 'stand-in is on' { (Get-Content "$dir\status.txt") -match '^on' }; Click $w 'Check again'; Until 'finds it without a restart' { Find $w 'Found your Pixoo' }; Start-Sleep -Milliseconds 300; Shot $p "$out\11-tutorial-found.png"
    Click $w 'Next'; Until 'step 2' { Find $w 'Pick a face' }; Start-Sleep -Milliseconds 300; Click $w 'Make Aquarium the default'; Until 'face is on' { (Get-Content "$dir\status.txt") -match 'frames=32' }; Start-Sleep -Milliseconds 500; Shot $p "$out\12-tutorial-pick.png"
    Click $w 'Next'; Until 'step 3' { Find $w "You're set" }; Start-Sleep -Milliseconds 300; Shot $p "$out\13-tutorial-done.png"; Click $w 'Done'; Until 'tutorial is over' { Find $w 'Add faces' }
    Until 'update is offered, not installed' { Find $w 'Update and restart' }; Start-Sleep -Milliseconds 300; Shot $p "$out\14-update.png"
    Click $w 'Update and restart'; Until 'damaged download is refused' { $w.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like '*damaged*' } }; if ((Get-Item $exe).VersionInfo.FileVersion -eq '9.9.9.0') { throw 'installed a bad file' }
    Publish (Get-FileHash "$web\PixooFaces.zip").Hash.ToLower(); Click $w 'Settings'; Click $w 'Check for updates now'; Until 'Settings says so and stays open' { $w.FindAll($TS::Descendants, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like '*Version 9.9.9 is ready. You*' } }; Click $w 'Cancel'; Until 'found again' { $u = Find $w 'Update and restart'; $u -and $u.Current.IsEnabled }; Start-Sleep -Milliseconds 700
    $n = [int]((Get-Content "$dir\status.txt") -replace '.*pictures=(\d+).*', '$1'); Click $w 'Update and restart'; Until 'old one quits' { $p.HasExited }
    Until 'new version starts by itself' { $script:q = Get-Process 'Pixoo Faces' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }; $script:q }; if ((Get-Item $exe).VersionInfo.FileVersion -ne '9.9.9.0') { throw 'wrong version' }; 'PASS it is version 9.9.9'
    Until 'default face comes back' { [int]((Get-Content "$dir\status.txt") -replace '.*pictures=(\d+).*', '$1') -gt $n }; $w = Get-Win $q; if (Find $w 'Skip tutorial') { throw 'tutorial came back' }; 'PASS settings are kept'
    if ((Get-Content "$home1\Faces\mine.txt") -ne 'keep me' -or (Get-Content "$home1\READ ME.txt") -ne 'new notes') { throw 'files' }; 'PASS faces are untouched'; Until 'old program is cleaned up' { -not (Test-Path "$exe.old") } 12
    'PART update PASSED'
} catch { "FAIL update : $_"; Get-Content "$dir\data\log.txt" | Select-Object -Last 12; exit 1 }
finally { foreach ($x in $p, $q, $g) { if ($x -and -not $x.HasExited) { $x.Kill() } }; Set-Content "$dir\control.txt" 'quit' }
