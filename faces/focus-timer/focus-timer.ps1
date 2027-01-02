# A focus timer: work, take a break, repeat. For the Pixoo Faces app. It starts when you show the face. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'ring'; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'       # ring, tomato or cup
$Work = Get-Number 'WORK' 25 1 180; $Rest = Get-Number 'BREAK' 5 1 60; $Rounds = Get-Number 'ROUNDS' 4 1 12; $LongRest = Get-Number 'LONG' 15 1 90
$WorkColor = 255, 96, 72; $RestColor = 70, 220, 150; $script:Began = Get-Now; $script:Was = ''; $script:Held = $null; if ($env:PIXOO_FACE_BEGAN) { $script:Began = [datetime]::Parse($env:PIXOO_FACE_BEGAN, $Inv) }
function Get-Part([datetime]$now) {
    # where in the day of work we are: @{ Work; Round; Left (seconds); Share (0 to 1) }
    $cycle = $Rounds * $Work + ($Rounds - 1) * $Rest + $LongRest; $m = (($now - $script:Began).TotalMinutes) % $cycle
    for ($r = 1; $r -le $Rounds; $r++) { if ($m -lt $Work) { return @{ Work = $true; Round = $r; Left = ($Work - $m) * 60; Share = $m / $Work } }; $m -= $Work; $b = if ($r -eq $Rounds) { $LongRest } else { $Rest }; if ($m -lt $b) { return @{ Work = $false; Round = $r; Left = ($b - $m) * 60; Share = $m / $b } }; $m -= $b }
    return @{ Work = $true; Round = 1; Left = $Work * 60; Share = 0 }
}
function Format-Clock([double]$s) { if ($s -gt 60) { return [string][int][Math]::Ceiling($s / 60) }; return "0:$('{0:00}' -f [int][Math]::Min(59, [Math]::Ceiling($s)))" }
function Draw-Rounds($p, $y) { $x = 32 - [int]($Rounds * 5 / 2) + 1; for ($i = 1; $i -le $Rounds; $i++) { Fill-Box $x $y 3 3 $(if ($i -lt $p.Round -or ($i -eq $p.Round -and -not $p.Work)) { $WorkColor } elseif ($i -eq $p.Round) { $Yellow } else { 60, 64, 88 }); $x += 5 } }
function Show-Timer($p) {
    $c = if ($p.Work) { $WorkColor } else { $RestColor }; $word = if ($script:Held) { 'PAUSED' } elseif ($p.Work) { 'FOCUS' } else { 'BREAK' }; $t = Format-Clock $p.Left; $unit = if ($t -match ':') { '' } else { 'MIN' }; Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (4, 5, 16) 0.88) (4, 5, 16)
    if ($Style -eq 'tomato') {
        # a tomato that is eaten up from above, or a green one for the break
        $skin = if ($p.Work) { @(236, 56, 44), @(150, 22, 30) } else { @(110, 200, 80), @(40, 110, 50) }; $top = 12 + 40 * $p.Share
        for ($y = 10; $y -lt 56; $y++) { for ($x = 6; $x -lt 58; $x++) { $dx = ($x - 31.5) / 24.5; $dy = ($y - 33.5) / 21; $d = $dx * $dx + $dy * $dy; if ($d -gt 1) { continue }; $m = [Math]::Min(1.0, ($d * 0.8 + ($dx + $dy) * 0.16)); $k = Mix-Color $skin[0] $skin[1] ([Math]::Max(0.0, $m)); if ($y -lt $top) { $k = Mix-Color $k (10, 12, 26) 0.74 }; Set-Dot $x $y $k ([Math]::Min(1.0, (1 - $d) * 9)) } }
        Fill-Disc 20 24 3 (255, 220, 210) 0.35; foreach ($l in @(32, 12, 20, 10), @(32, 12, 44, 10), @(32, 12, 25, 18), @(32, 12, 39, 18), @(32, 12, 32, 5)) { Draw-Line $l[0] $l[1] $l[2] $l[3] 2.6 (60, 170, 70) }; $s = if ((Get-Width $t $Big) -le 20) { 2 } else { 1 }; Write-Clear $t (Get-Middle $t $Big $s) 25 $Big $White $s; Write-Clear $word (Get-Middle $word $Small) 42 $Small $White; Draw-Rounds $p 59; return
    }
    if ($Style -eq 'cup') {
        # a cup of coffee that empties while you work and fills up in the break
        $full = if ($p.Work) { 1 - $p.Share } else { $p.Share }; Fill-Box 0 56 64 8 (92, 56, 36); Fill-Box 0 56 64 1 (140, 90, 56); Fill-Disc 47 40 7.5 (240, 240, 248); Fill-Disc 47 40 4.4 (30, 24, 40); Fill-Round 12 26 34 30 (240, 240, 248); Fill-Box 14 28 30 26 (54, 44, 60); $h = [int][Math]::Round(26 * $full); if ($h) { Fill-Down 14 (54 - $h) 30 $h (166, 96, 50) (92, 46, 24); Fill-Box 14 (54 - $h) 30 1 (226, 170, 110) }; Fill-Box 13 26 1 28 (255, 255, 255); Fill-Box 44 27 1 28 (180, 184, 206)
        if ($full -gt 0.1) { foreach ($x in 22, 29, 36) { foreach ($k in 0..3) { Set-Dot ($x + [int][Math]::Round([Math]::Sin($k * 1.3 + $x))) (24 - $k * 2) (255, 255, 255) (0.55 - $k * 0.12) } } }; Write-Text $word 3 3 $Mid $c; $r = "$t$(if ($unit) { 'M' })"; Write-Right $r 61 3 $Mid $White; $s = if ((Get-Width $t $Big) -le 14) { 2 } else { 1 }; Write-Clear $t (29 - [int](((Get-Width $t $Big) + 1) * $s / 2)) $(if ($s -eq 2) { 34 } else { 37 }) $Big $White $s; Draw-Rounds $p 59; return
    }
    for ($y = 0; $y -lt 60; $y++) { for ($x = 2; $x -lt 62; $x++) { $dx = $x - 31.5; $dy = $y - 29; $r = [Math]::Sqrt($dx * $dx + $dy * $dy); $a = 3.2 - [Math]::Abs($r - 25); if ($a -le 0) { continue }; $turn = [Math]::Atan2($dx, - $dy) / (2 * [Math]::PI); if ($turn -lt 0) { $turn += 1 }; Set-Dot $x $y $(if ($turn -ge $p.Share) { Mix-Color $c (255, 255, 255) (0.35 * $turn) } else { 40, 42, 64 }) $a } }
    Write-Middle $word 14 $Small $c; $s = if ((Get-Width $t $Big) * 2 -le 40) { 2 } else { 1 }; if ($s -eq 1 -and (Get-Width $t $Mid) * 2 -le 42) { Write-Text $t (Get-Middle $t $Mid 2) 22 $Mid $White 2 } else { Write-Text $t (Get-Middle $t $Big $s) $(if ($s -eq 2) { 22 } else { 26 }) $Big $White $s }; if ($unit) { Write-Middle $unit 39 $Small $Gray }; Draw-Rounds $p 60
}
Start-Live {
    $p = Get-Part $(if ($script:Held) { $script:Held } else { Get-Now }); $k = "$($p.Work)$($p.Round)"
    if ($script:Was -and $script:Was -ne $k -and $PopUps) { $c = if ($p.Work) { $WorkColor } else { $RestColor }; Clear-Face $null; Fill-Down 0 0 64 64 $c (Mix-Color $c (0, 0, 0) 0.65); Write-Best $(if ($p.Work) { 'BACK TO' } else { 'WELL DONE' }) 12 $White; Write-Best $(if ($p.Work) { 'WORK' } else { 'TAKE A' }) 24 $White; if (-not $p.Work) { Write-Best 'BREAK' 34 $White }; $t = "$(if ($p.Work) { $Work } elseif ($p.Round -eq $Rounds) { $LongRest } else { $Rest }) MINUTES"; Write-Clear $t (Get-Middle $t $Small) 50 $Small $Yellow; Send-Alert }
    $script:Was = $k; Show-Timer $p; if ($script:Held) { Save-Face $env:FACE_OUTPUT; return 3600 }; Save-Face $env:FACE_OUTPUT; if ($p.Left -le 61) { return 3 }; return [Math]::Max(1, [Math]::Min(20, ($p.Left % 60) + 0.1))
} {
    # PAUSE stops and goes on, SKIP goes to the next part, AGAIN starts the day over
    param($b) $now = Get-Now; switch ($b) { 'PAUSE' { if ($script:Held) { $script:Began += $now - $script:Held; $script:Held = $null } else { $script:Held = $now } } 'SKIP' { if ($script:Held) { $script:Began += $now - $script:Held; $script:Held = $null }; $script:Began = $script:Began.AddSeconds(- (Get-Part $now).Left - 0.05); $script:Was = '' } 'AGAIN' { $script:Began = $now; $script:Held = $null; $script:Was = '' } }
} 'FOCUS' (200, 60, 50) "Can't draw the timer right now."
