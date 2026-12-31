# Counts the days since something, like a streak, a wedding or a new home. For the Pixoo Faces app. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'streak'; $Typed = Get-Setting 'DATE' ''; $Name = Get-Setting 'NAME' ''; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'      # streak, hearts or plant
if (-not $Typed) { Show-SetUp 'DAY COUNTER' (220, 100, 30) 'FIRST DAY'; Wait-ForHelp 'Type the first day under Set up, like 6/14/2026.' }
$Day = [datetime]::MinValue; if (-not [datetime]::TryParse($Typed, [Globalization.CultureInfo]::CurrentCulture, 'None', [ref]$Day) -and -not [datetime]::TryParse($Typed, $Inv, 'None', [ref]$Day)) { Show-Notice 'DAY COUNTER' (220, 100, 30) ('DATE NOT', 'UNDERSTOOD'); Wait-ForHelp "The date '$Typed' was not understood. Try 6/14/2026." }
if ($Day.Date -gt (Get-Now).Date -and $Typed -notmatch '\d{4}') { $Day = $Day.AddYears(-1) }
function Test-Big([int]$n) { return $n -gt 0 -and ($n -in 7, 30, 50, 100, 200, 300, 500, 750 -or $n % 1000 -eq 0 -or ($n -gt 1000 -and $n % 500 -eq 0)) }
function Get-Years([datetime]$now) { $y = $now.Year - $Day.Year; if ($Day.AddYears($y) -gt $now.Date) { $y-- }; $rest = ($now.Date - $Day.AddYears($y).Date).Days; return @($y, $rest) }
$Heart = '.rr...rr.', 'rrrr.rrrr', 'rwrrrrrrr', 'rwrrrrrrr', 'rrrrrrrrr', '.rrrrrrr.', '..rrrrr..', '...rrr...', '....r....'
function Draw-Streak([int]$beat, [bool]$party) {
    # a flame that flickers
    Fill-Down 0 0 64 64 (50, 16, 34) (14, 8, 22); for ($y = 4; $y -lt 62; $y++) { $v = (62 - $y) / 58.0; $w = 21 * [Math]::Pow([Math]::Sin([Math]::PI * (0.14 + 0.68 * (1 - $v))), 0.8) * [Math]::Min(1.0, (1 - $v) * 2.4 + 0.02); $cx = 32 + 3.2 * $v * [Math]::Sin($v * 5 + $beat * [Math]::PI / 6) + 1.2 * [Math]::Sin($v * 11 - $beat * [Math]::PI / 3); $w = [Math]::Max(0.6, $w); foreach ($q in @(1.0, @(206, 50, 24)), @(0.84, @(250, 104, 24)), @(0.58, @(255, 166, 40)), @(0.25, @(255, 224, 110))) { $d = $q[0] + $(if ($q[0] -lt 1) { (0.5 - $v) * 0.55 } else { 0 }); if ($d -le 0) { continue }; $r = $w * [Math]::Min(1.0, $d); $a = [int][Math]::Round($cx - $r); $b = [int][Math]::Round($cx + $r); if ($b -gt $a) { Fill-Box $a $y ($b - $a) 1 $q[1] } } }
}
function Draw-Hearts([int]$beat) { Fill-Down 0 0 64 64 (110, 20, 60) (36, 8, 34); $n = 0; foreach ($p in @(3, 1), @(24, 2), @(47, 1), @(12, 1), @(38, 1), @(54, 2)) { $y = (($n * 23 + 60) - [int]($beat * 64 / 12)) % 64; if ($y -lt 0) { $y += 64 }; foreach ($q in $y, ($y - 64)) { for ($j = 0; $j -lt 9; $j++) { for ($k = 0; $k -lt 9; $k++) { if ($Heart[$j][$k] -ne '.') { Set-Dot ($p[0] + $k) ($q + $j) (255, 110, 150) $(if ($p[1] -eq 2) { 0.5 } else { 0.28 }) } } } }; $n++ }; $s = if ($beat % 6 -lt 2) { 1 } else { 0 }; Fill-Disc 32 26 (21 + $s) (255, 90, 130) 0.14 }
function Draw-Plant([int]$beat, [int]$days) {
    # it grows with the days: a sprout, a plant, a tree
    Fill-Down 0 0 64 56 (60, 150, 220) (190, 230, 240); Fill-Disc 54 8 5 (255, 236, 130); Fill-Box 0 56 64 8 (110, 76, 48); Fill-Box 0 55 64 2 (90, 180, 80); $tall = [Math]::Min(30.0, 4 + [Math]::Sqrt($days) * 1.6); $sway = 0.8 * [Math]::Sin($beat * [Math]::PI / 6); $top = 55 - $tall; Draw-Line 32 55 (32 + $sway) $top ([Math]::Min(4.5, 1.2 + $tall / 9)) $(if ($days -lt 60) { 70, 160, 70 } else { 126, 84, 52 })
    if ($days -lt 60) { for ($k = 1; $k -le [Math]::Max(1, [int]($tall / 4)); $k++) { $y = 55 - $k * 4 + 1; $d = if ($k % 2) { 1 } else { -1 }; Draw-Line 32 $y (32 + $d * 5 + $sway) ($y - 2) 2 (90, 200, 90) }; Fill-Disc (32 + $sway) $top 1.8 (120, 220, 100) } else { $r = 5 + ($tall - 14) / 2; foreach ($b in @(0, -2, 1.1), @(-1, 1, 0.9), @(1, 1, 0.9), @(0, 0, 1)) { Fill-Disc (32 + $sway + $b[0] * $r * 0.8) ($top + 2 + $b[1] * 2) ($r * $b[2]) $(if ($b[1] -lt 0) { 110, 210, 100 } else { 60, 160, 76 }) }; if ($days -ge 365) { foreach ($p in @(-6, 0), @(5, -3), @(1, 4), @(-2, -6), @(8, 3)) { Fill-Box ([int](32 + $sway + $p[0])) ([int]($top + 2 + $p[1])) 2 2 (240, 60, 60) } } }
}
function Show-Count([int]$n, [int]$beat, [string]$over) {
    switch ($Style) { 'hearts' { Draw-Hearts $beat } 'plant' { Draw-Plant $beat $n } default { Draw-Streak $beat $false } }
    $t = [string]$n; $s = if ((Get-Width $t $Big) * 3 + 4 -le 58) { 3 } elseif ((Get-Width $t $Big) * 2 -le 60) { 2 } else { 1 }; if ($Style -eq 'plant') { $s = [Math]::Min(2, $s) }; $y = if ($Style -eq 'plant') { 3 } else { 27 - [int](3.5 * $s) }; $what = if ($over) { $over } elseif ($Name) { $Name } elseif ($Style -eq 'hearts') { 'TOGETHER' } else { '' }
    if ($Style -eq 'plant') { Write-Clear $t 3 $y $Big $White $s; $w = ((Get-Width $t $Big) + 1) * $s + 4; Write-Clear $(if ($n -eq 1) { 'DAY' } else { 'DAYS' }) $w ($y + 7 * $s - 5) $Small $White; if ($what) { $q = Limit-Name (Get-Plain $what) $Small 60; Write-Clear $q (Get-Middle $q $Small) 58 $Small $White }; return }
    if ($what) { Write-Best $what 3 $White }; Write-Clear $t (Get-Middle $t $Big $s) $y $Big $White $s; $u = if ($n -eq 1) { 'DAY' } else { 'DAYS' }; Write-Clear $u (Get-Middle $u $Mid) ($y + 7 * $s + 3) $Mid $White; $q = Get-Years (Get-Now); if ($q[0] -gt 0) { $r = "$($q[0]) YEAR$(if ($q[0] -gt 1) { 'S' })$(if ($q[1]) { " $($q[1])D" })"; Write-Clear $r (Get-Middle $r $Small) 57 $Small $Yellow }
}
$script:Told = -1
Start-Face {
    $now = Get-Now; $n = ($now.Date - $Day.Date).Days; if ($n -lt 0) { throw "HELP|THAT DAY IS|STILL TO COME|This face counts from a day in the past. For a day to come, use the Countdown face." }
    if ($PopUps -and $script:Told -ge 0 -and $n -ne $script:Told -and (Test-Big $n)) { Show-Count $n 3 'WELL DONE'; Send-Alert }; $script:Told = $n
    $all = @(); Show-Count $n 4 ''; Save-Face $env:FACE_OUTPUT; foreach ($k in 0..11) { Show-Count $n $k ''; $all += , $script:Px.Clone() }; Save-Loop $all 110; if ($TestWeb) { return 1 }; return [Math]::Max(5, ($now.Date.AddDays(1) - $now).TotalSeconds + 1)
} 'DAY COUNTER' (220, 100, 30) "Can't draw the counter right now."
