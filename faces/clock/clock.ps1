# A clock for the Pixoo Faces app. Sends a new picture once a minute, right when the minute changes.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Use24 = (Get-Setting 'HOURS' '12') -eq '24'
$Theme = Get-Setting 'THEME' 'sunset'
$ShowDate = (Get-Setting 'DATE' '1') -eq '1'

# top and bottom colour of the digits, colour of the small text, background
$Themes = @{
    sunset = @((255, 214, 90), (255, 84, 112), (255, 170, 120), (20, 10, 30))
    ocean  = @((140, 245, 255), (40, 120, 255), (120, 190, 255), (4, 14, 34))
    forest = @((210, 255, 120), (40, 190, 100), (140, 220, 140), (6, 22, 14))
    candy  = @((255, 150, 230), (150, 110, 255), (230, 170, 255), (24, 8, 34))
    white  = @((255, 255, 255), (200, 206, 220), (150, 156, 176), (0, 0, 0))
    night  = @((190, 30, 20), (130, 16, 12), (120, 20, 14), (0, 0, 0))
}
if (-not $Themes.ContainsKey($Theme)) { $Theme = 'sunset' }
$From, $To, $Soft, $Back = $Themes[$Theme]

# Digits 6 wide and 10 high, drawn at double size
$Digits = @{}
Add-Font $Digits @'
0 .####. ###### ##..## ##..## ##..## ##..## ##..## ##..## ###### .####.
1 ..##.. .###.. ####.. ..##.. ..##.. ..##.. ..##.. ..##.. ###### ######
2 .####. ###### ##..## ....## ...### ..###. .###.. ###... ###### ######
3 #####. ###### ....## ....## .####. .####. ....## ....## ###### #####.
4 ##..## ##..## ##..## ##..## ###### ###### ....## ....## ....## ....##
5 ###### ###### ##.... #####. ###### ....## ....## ##..## ###### .####.
6 .####. #####. ##.... ##.... #####. ###### ##..## ##..## ###### .####.
7 ###### ###### ....## ....## ...##. ...##. ..##.. ..##.. ..##.. ..##..
8 .####. ###### ##..## ##..## .####. .####. ##..## ##..## ###### .####.
9 .####. ###### ##..## ##..## ###### .##### ....## ....## .##### .####.
'@
function Get-Shade($row) { $f = $row / 9; return , @(0..2 | ForEach-Object { [int]($From[$_] + ($To[$_] - $From[$_]) * $f) }) }
function Show-Clock([datetime]$t) {
    Clear-Face $Back
    $h = if ($Use24) { $t.ToString('HH', $Inv) } else { $t.ToString('%h', $Inv) }; $text = $h + $t.ToString('mm', $Inv)
    $y = if ($ShowDate) { 22 } elseif ($Use24) { 22 } else { 17 }
    $x = [Math]::Floor((64 - ($text.Length * 14 + 4)) / 2) + 1         # digits 12 wide with gaps of 2, the colon takes 4 more
    for ($i = 0; $i -lt $text.Length; $i++) {
        if ($i -eq $h.Length) { Fill-Box $x ($y + 5) 3 3 (Get-Shade 3); Fill-Box $x ($y + 12) 3 3 (Get-Shade 6); $x += 4 }
        $g = $Digits[[string]$text[$i]]
        for ($r = 0; $r -lt 10; $r++) { $c = Get-Shade $r; for ($k = 0; $k -lt 6; $k++) { if ($g[$r][$k] -eq '#') { Fill-Box ($x + $k * 2) ($y + $r * 2) 2 2 $c } } }
        $x += 14
    }
    $half = $t.ToString('tt', $Inv)
    if ($ShowDate) {
        $day = $t.ToString('dddd', $Inv).ToUpperInvariant()
        if ($Use24) { Write-Middle $day 9 $Mid $Soft }
        else { if ((Get-Width $day $Mid) -gt 47) { $day = $t.ToString('ddd', $Inv).ToUpperInvariant() }; Write-Text $day 3 9 $Mid $Soft; Write-Right $half 60 9 $Mid $To }
        $date = if ($DayFirst) { $t.ToString('d MMM', $Inv) } else { $t.ToString('MMM d', $Inv) }
        Write-Middle $date.ToUpperInvariant() 48 $Big $Soft
    } elseif (-not $Use24) { Write-Middle $half 43 $Big $Soft }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- RUN ----------------
if ($env:PIXOO_FACE_NOW) { Show-Clock ([datetime]::Parse($env:PIXOO_FACE_NOW, $Inv)); Write-Output 'ok'; exit 0 }      # automated tests: draw this time once
$shown = ''
while ($true) {
    $now = [datetime]::Now; $minute = $now.ToString('yyyy-MM-dd HH:mm', $Inv)
    if ($minute -ne $shown) { [TimeZoneInfo]::ClearCachedData(); $now = [datetime]::Now; Show-Clock $now; $shown = $minute; Write-Output 'ok' }
    # short waits, so the clock is right soon after the PC wakes up or its time changes
    Start-Sleep -Milliseconds ([Math]::Max(20, [Math]::Min(1000, 60010 - ([datetime]::Now.Second * 1000 + [datetime]::Now.Millisecond))))
}
