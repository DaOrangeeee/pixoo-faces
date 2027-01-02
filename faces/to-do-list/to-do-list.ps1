# Your to-do list, for the Pixoo Faces app. Check things off with the switches in the app. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'paper'       # paper, night or cards
if (-not @(1..5 | Where-Object { Get-Setting "TASK$_" '' }).Count) { Show-SetUp 'TO DO' (230, 150, 40) 'A TASK'; Wait-ForHelp 'Type what you want to do under Set up.' }
$Cards = @(255, 120, 110), @(255, 190, 80), @(110, 206, 130), @(90, 170, 250), @(190, 130, 250)
function Draw-Check($x, $y, [bool]$on, $c) { Fill-Box $x $y 7 7 $c; Fill-Box ($x + 1) ($y + 1) 5 5 $script:Back; if ($on) { Draw-Line ($x + 1) ($y + 3) ($x + 3) ($y + 5) 1.5 (40, 190, 90); Draw-Line ($x + 3) ($y + 5) ($x + 7) ($y - 1) 1.5 (40, 190, 90) } }
Start-Live {
    $list = @(foreach ($i in 1..5) { $t = Get-Setting "TASK$i" ''; if ($t) { @{ T = (Get-Plain $t); D = (Get-Setting "DONE$i" '0') -eq '1' } } }); $done = @($list | Where-Object { $_.D }).Count; Clear-Face $null
    if ($done -eq $list.Count) {
        # everything is done: confetti
        $all = @(); foreach ($k in 0..11) { Clear-Face $null; Fill-Down 0 0 64 64 (40, 90, 160) (16, 26, 70); for ($n = 0; $n -lt 34; $n++) { $y = [int](($n * 29 + 64 * $k / 12.0 * (1 + $n % 2)) % 64); $x = (($n * 23) + [int](2 * [Math]::Sin($k * [Math]::PI / 6 + $n))) % 64; if ($x -ge 0) { Fill-Box $x $y $(if (($k + $n) % 4 -lt 2) { 2 } else { 1 }) 2 $Cards[$n % 5] } }; Fill-Disc 32 22 12.5 (20, 60, 40); Fill-Disc 32 22 11.5 (50, 200, 100); Draw-Line 26 22 30 27 3 $White; Draw-Line 30 27 39 17 3 $White; Write-Clear 'ALL DONE' (Get-Middle 'ALL DONE' $Mid) 42 $Mid $White; $t = "$done OF $done"; Write-Clear $t (Get-Middle $t $Small) 54 $Small $Yellow; if ($k -eq 0) { Save-Face $env:FACE_OUTPUT }; $all += , $script:Px.Clone() }; Save-Loop $all 110; if ($TestWeb) { return 1 }; return 3600
    }
    $y = 10; $n = 0; $order = @($list | Where-Object { -not $_.D }) + @($list | Where-Object { $_.D })
    switch ($Style) { 'night' { $script:Back = 18, 20, 36; Clear-Face $script:Back; Show-Bar 'TO DO' "$done/$($list.Count)" (110, 80, 230) } 'cards' { $script:Back = 250, 250, 250; Clear-Face (28, 30, 44); $w = [int](62 * $done / $list.Count); Fill-Box 1 2 62 4 (60, 64, 90); Fill-Box 1 2 $w 4 (70, 220, 120); $y = 9 } default { $script:Back = 252, 248, 232; Clear-Face $script:Back; for ($j = 18; $j -lt 64; $j += 11) { Fill-Box 0 $j 64 1 (186, 210, 236) }; Fill-Box 9 0 1 64 (240, 150, 150); Write-Text 'TO DO' 12 2 $Small (220, 80, 70); Write-Right "$done/$($list.Count)" 62 2 $Small (150, 140, 130); $y = 10 } }
    foreach ($i in $order) {
        $c = if ($Style -eq 'night') { if ($i.D) { 96, 102, 130 } else { 240, 242, 250 } } elseif ($Style -eq 'cards') { if ($i.D) { 140, 146, 170 } else { 24, 24, 36 } } else { if ($i.D) { 176, 170, 160 } else { 50, 50, 80 } }; $tx = if ($Style -eq 'paper') { 12 } else { 11 }; $lines = Split-Lines $i.T $Small (61 - $tx) $(if ($list.Count -le 2) { 3 } elseif ($list.Count -eq 3) { 2 } else { 1 }); $tall = 7 * ($lines.Count - 1)
        if ($Style -eq 'cards') { Fill-Round 1 $y 62 (10 + $tall) $(if ($i.D) { 54, 58, 80 } else { $Cards[$n % 5] }); $script:Back = if ($i.D) { 54, 58, 80 } else { 250, 250, 250 }; Draw-Check 2 ($y + 2) $i.D $(if ($i.D) { 100, 106, 130 } else { 250, 250, 250 }); $ty = $y + 3 } else { Draw-Check 1 $y $i.D $(if ($Style -eq 'night') { 130, 110, 240 } else { 150, 150, 170 }); $ty = $y + 1 }
        foreach ($t in $lines) { if ($i.D) { Fill-Box ($tx - 1) ($ty + 2) ((Get-Width $t $Small) + 2) 1 (Mix-Color $c $script:Back 0.5) }; Write-Text $t $tx $ty $Small $c; $ty += 7 }; $y += 11 + $tall; $n++
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 3600
} { } 'TO DO' (230, 150, 40) "Can't draw the list right now."
