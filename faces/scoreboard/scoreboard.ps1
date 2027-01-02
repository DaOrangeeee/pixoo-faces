# A scoreboard for game night, for two to four players. For the Pixoo Faces app. Change the points with the buttons in the app. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'stadium'; $Head = Get-Plain (Get-Setting 'GAME' '')       # stadium, chalk or split
$Colors = @(64, 150, 255), @(255, 84, 84), @(80, 214, 120), @(255, 196, 60); 
$Crown = 'y.y.y', 'yyyyy', 'yyyyy'; $cy = @{ y = (255, 214, 70) }
function Write-Points([string]$t, [int]$at, [int]$y, [int]$room, $c, [int]$most = 3) { $s = $most; while ($s -gt 1 -and ((Get-Width $t $Big) + 1) * $s - $s -gt $room) { $s-- }; $f = if ((((Get-Width $t $Big) + 1) * $s - $s) -gt $room) { $Mid } else { $Big }; Write-Clear $t ($at - [int](((Get-Width $t $f) + 1) * $s / 2) + 1) ($y - [int](3.5 * $s)) $f $c $s }
Start-Live {
    $who = @(foreach ($i in 1..4) { $n = Get-Plain (Get-Setting "NAME$i" $(if ($i -le 2) { @('HOME', 'GUEST')[$i - 1] } else { '' })); if ($n) { @{ N = $n; S = (Get-Number "POINTS$i" 0 -999 99999); C = $Colors[$i - 1] } } }); $best = ($who | ForEach-Object { $_.S } | Measure-Object -Maximum).Maximum; $lead = @($who | Where-Object { $_.S -eq $best }).Count -eq 1; Clear-Face $null; $two = $who.Count -eq 2
    if ($Style -eq 'chalk') {
        Fill-Box 0 0 64 64 (126, 84, 50); Fill-Box 2 2 60 60 (34, 70, 56); for ($k = 0; $k -lt 90; $k++) { Set-Dot (3 + ($k * 37) % 58) (3 + ($k * 23) % 58) (90, 130, 112) 0.35 }; $chalk = 236, 240, 232; $y = 5; if ($Head) { $t = Limit-Name $Head $Small 54; Write-Text $t (Get-Middle $t $Small) $y $Small (255, 226, 130); $y = 13 }
        if ($two) { Fill-Box 31 ($y + 1) 1 (57 - $y) $chalk; Fill-Box 5 ($y + 9) 54 1 $chalk; foreach ($i in 0, 1) { $t = Limit-Text $who[$i].N $Small 25; $m = 17 + 30 * $i; Write-Text $t ($m - [int]((Get-Width $t $Small) / 2)) ($y + 2) $Small (Mix-Color $who[$i].C $chalk 0.5); Write-Points ([string]$who[$i].S) $m ($y + 27) 25 $chalk } }
        else { $row = [int][Math]::Floor((60 - $y) / $who.Count); foreach ($w in $who) { Write-Text (Limit-Text $w.N $Small (50 - (Get-Width ([string]$w.S) $Mid))) 5 ($y + [int]($row / 2) - 3) $Small (Mix-Color $w.C $chalk 0.5); Write-Right ([string]$w.S) 58 ($y + [int]($row / 2) - 4) $Mid $chalk; $y += $row; if ($w -ne $who[-1]) { Fill-Box 5 ($y - 1) 54 1 (110, 146, 130) } } }
    } elseif ($Style -eq 'split' -or -not $two) {
        $wide = if ($two) { 32 } elseif ($who.Count -eq 1) { 64 } else { 32 }; $high = if ($who.Count -gt 2) { 32 } else { 64 }; $i = 0
        foreach ($w in $who) { $x = ($i % 2) * 32; $y = [int][Math]::Floor($i / 2) * 32; $ww = if ($who.Count -eq 3 -and $i -eq 2) { 64 } else { $wide }; Fill-Down $x $y $ww $high (Mix-Color $w.C (0, 0, 0) 0.15) (Mix-Color $w.C (0, 0, 0) 0.6); $t = Limit-Text $w.N $Small ($ww - 3); $m = $x + [int]($ww / 2); Write-Clear $t ($m - [int]((Get-Width $t $Small) / 2)) ($y + $(if ($high -eq 64) { 6 } else { 3 })) $Small $White; Write-Points ([string]$w.S) $m ($y + $(if ($high -eq 64) { 33 } else { 19 })) ($ww - 4) $White $(if ($high -eq 64) { 3 } else { 2 }); if ($lead -and $w.S -eq $best) { Draw-Art $Crown ($m - 2) ($y + $(if ($high -eq 64) { 52 } else { 28 })) $cy }; $i++ }
    } else {
        # a stadium board with lamps
        Fill-Down 0 0 64 64 (26, 30, 52) (10, 12, 24); Fill-Box 2 11 60 42 (4, 5, 10); Fill-Box 2 11 60 1 (90, 98, 130); Fill-Box 2 52 60 1 (40, 44, 66); foreach ($x in 4, 12, 20, 43, 51, 59) { Fill-Disc $x 4.5 2.4 (255, 246, 200); Fill-Disc $x 4.5 4.2 (255, 246, 200) 0.2 }; Fill-Box 31 14 1 36 (50, 56, 84)
        foreach ($i in 0, 1) { $w = $who[$i]; $m = 17 + 30 * $i; $t = Limit-Text $w.N $Small 27; Write-Text $t ($m - [int]((Get-Width $t $Small) / 2)) 14 $Small $w.C; Write-Points ([string]$w.S) $m 35 26 (255, 190, 60); if ($lead -and $w.S -eq $best) { Draw-Art $Crown ($m - 2) 48 $cy } }; $t = if ($Head) { Limit-Name $Head $Small 60 } elseif (-not $lead) { 'TIED' } else { "$([Math]::Abs($who[0].S - $who[1].S)) AHEAD" }; Write-Middle $t 56 $Small $White
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 3600
} { } 'SCOREBOARD' (40, 60, 120) "Can't draw the scoreboard right now."
