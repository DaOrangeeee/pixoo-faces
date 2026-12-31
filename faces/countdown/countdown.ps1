# Counts down to a day you choose, for the Pixoo Faces app. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Look = Get-Setting 'LOOK' 'newyear'         # newyear, birthday, trip, holiday or plain
$Typed = Get-Setting 'DATE' ''
$Name = Get-Setting 'NAME' ''

function Read-Day([string]$t) {
    # '6/14', 'June 14 7:00 PM' and '2027-06-14' all work. Without a year it comes back every year
    $now = Get-Now; $d = [datetime]::MinValue; $none = [Globalization.DateTimeStyles]::None
    if (-not [datetime]::TryParse($t, [Globalization.CultureInfo]::CurrentCulture, $none, [ref]$d) -and -not [datetime]::TryParse($t, $Inv, $none, [ref]$d)) { return $null }
    if ($t -match '\d{4}' -or $t -match '\d+[/.-]\d+[/.-]\d+') { return $d }
    $leap = $d.Month -eq 2 -and $d.Day -eq 29; foreach ($y in $now.Year..($now.Year + 8)) { if ($leap -and -not [datetime]::IsLeapYear($y)) { continue }; $e = New-Object datetime $y, $d.Month, $d.Day, $d.Hour, $d.Minute, 0; if ($e.Date.AddDays(1) -gt $now) { return $e } }
}
function Get-Day { if ($Typed) { return Read-Day $Typed }; if ($Look -eq 'newyear') { return Read-Day 'January 1' }; if ($Look -eq 'holiday') { return Read-Day 'December 25' }; return $null }

# ---------------- PICTURES BEHIND THE NUMBERS ----------------
$Party = (255, 90, 120), (255, 210, 80), (90, 220, 255), (150, 120, 255), (110, 240, 140), (255, 150, 60)
function Draw-Burst([double]$cx, [double]$cy, [double]$r, $c, [double]$bright = 1) {
    for ($n = 0; $n -lt 12; $n++) { $a = $n * [Math]::PI / 6; foreach ($f in 0.45, 0.72, 1.0) { Set-Dot ([int][Math]::Round($cx + [Math]::Cos($a) * $r * $f)) ([int][Math]::Round($cy + [Math]::Sin($a) * $r * $f)) $(if ($f -lt 0.5) { 255, 255, 240 } else { $c }) ($bright * $f) } }
}
$Towers = @(0, 8, 9), @(8, 7, 14), @(15, 9, 8), @(24, 6, 17), @(30, 9, 11), @(39, 7, 15), @(46, 10, 9), @(56, 8, 13)
function Draw-Town {
    foreach ($b in $Towers) { Fill-Box $b[0] (64 - $b[2]) $b[1] $b[2] (20, 18, 44); Fill-Box $b[0] (64 - $b[2]) $b[1] 1 (62, 54, 110); for ($y = 66 - $b[2]; $y -lt 63; $y += 3) { for ($x = $b[0] + 1; $x -lt $b[0] + $b[1] - 1; $x += 2) { if ((($x * 7 + $y * 5) % 9) -lt 4) { Fill-Box $x $y 1 1 (255, 205, 110) } } } }
}
function Draw-Behind([int]$beat, [bool]$joy) {
    Clear-Face $null
    switch ($Look) {
        'newyear' {
            Fill-Down 0 0 64 64 (8, 6, 32) (46, 22, 84); $spots = @(9, 33), @(55, 30), @(12, 13), @(52, 12), @(32, 24), @(22, 38), @(44, 38)
            $n = 0; foreach ($s in $spots) { $p = ($beat / 12 + $n * 0.29) % 1; if ($joy -or $n -lt 3) { Draw-Burst $s[0] $s[1] (1.5 + 8.5 * [Math]::Sqrt($p)) $Party[$n % 6] ($(if ($joy) { 1.0 } else { 0.7 }) * [Math]::Min(1.0, 1.5 * (1 - $p))) }; $n++ }; Draw-Town
        }
        'birthday' {
            Fill-Down 0 0 64 64 (58, 18, 74) (120, 34, 92); for ($n = 0; $n -lt 26; $n++) { Fill-Box (($n * 23 + 5) % 64) (($n * 17 + [int]($beat * 46 / 12)) % 46) 1 $(if ($n % 2) { 2 } else { 1 }) $Party[$n % 6] }
            Fill-Box 0 61 64 3 (70, 20, 60); Fill-Round 14 52 36 10 (255, 236, 214); Fill-Box 14 56 36 2 (255, 120, 160); for ($x = 15; $x -lt 49; $x += 4) { Fill-Box $x 52 2 3 (255, 120, 160) }; Fill-Box 14 51 36 2 (255, 150, 186)
            foreach ($x in 20, 28, 36, 44) { Fill-Box $x 46 1 5 (120, 220, 255); Fill-Box $x (44 - ($x / 4 + $beat) % 2) 1 2 (255, 220, 90) }
        }
        'trip' {
            Fill-Down 0 0 64 48 (36, 120, 220) (255, 206, 150); Fill-Disc 50 46 6 (255, 236, 150); Fill-Down 0 47 64 10 (20, 120, 190) (60, 190, 210); for ($x = 0; $x -lt 64; $x++) { $h = 57 + [int](1.2 * [Math]::Sin($x / 6)); Fill-Box $x $h 1 (64 - $h) (244, 214, 150) }
            for ($k = 0; $k -lt 16; $k++) { Fill-Box ([int](8 + $k * $k / 60)) (60 - $k) 2 1 (110, 70, 44) }; foreach ($l in @(12, 44, 3, 42), @(12, 44, 4, 48), @(12, 44, 21, 42), @(12, 44, 20, 49), @(12, 44, 12, 38)) { Draw-Line $l[0] $l[1] $l[2] $l[3] 1.7 (34, 130, 70) }
            Draw-Art ('..w.......', 'w..ww.....', 'wwwwwwwwb.', '...ww.....', '..w.......') (46 - $beat % 3) 51 @{ w = $White; b = (90, 170, 255) }
        }
        'holiday' {
            Fill-Down 0 0 64 64 (8, 18, 50) (30, 56, 104); for ($n = 0; $n -lt 30; $n++) { Set-Dot (($n * 29 + 3) % 64) (($n * 19 + $beat * 5) % 60) (255, 255, 255) 0.8 }; for ($x = 0; $x -lt 64; $x++) { $h = 58 + [int](1.6 * [Math]::Sin($x / 9 + 1)); Fill-Box $x $h 1 (64 - $h) (232, 240, 255) }
            foreach ($t in @(8, 1), @(56, 0)) { $cx = $t[0]; for ($j = 0; $j -lt 18; $j++) { $w = [int](($j % 6 + [Math]::Floor($j / 6) * 2 + 1) * 0.8); Fill-Box ($cx - $w) (41 + $j) (2 * $w + 1) 1 (28, (120 - $j * 2), 62) }; Fill-Box ($cx - 1) 59 3 3 (110, 70, 44); $k = 0; foreach ($p in @(-1, 46), @(2, 49), @(-3, 52), @(1, 54), @(4, 57), @(-4, 57)) { Fill-Box ($cx + $p[0]) $p[1] 1 1 $Party[($k++ + $beat) % 6] }; Fill-Box ($cx - 1) 40 3 1 (255, 220, 90); Fill-Box $cx 39 1 3 (255, 220, 90) }
        }
        default { Fill-Down 0 0 64 64 (14, 20, 54) (64, 30, 110); for ($n = 0; $n -lt 24; $n++) { Set-Dot (($n * 31 + 7) % 64) (($n * 13 + 2) % 64) (255, 255, 255) (0.25 + 0.5 * (($n + $beat) % 3) / 2) } }
    }
}

# ---------------- RUN ----------------
$script:Loop = ''; $script:Beat = 0; $What = if ($Name) { $Name } else { switch ($Look) { 'newyear' { 'NEW YEAR' } 'birthday' { 'BIRTHDAY' } 'trip' { 'TRIP' } 'holiday' { 'CHRISTMAS' } default { 'COUNTDOWN' } } }
function Write-Number([string]$n, $y, [int]$scale) { Write-Clear $n (Get-Middle $n $Big $scale) $y $Big $White $scale }
function Show-Moment($day, [datetime]$now, [int]$beat) {
    # one picture. Returns the seconds until it changes
    $left = $day - $now; $past = $left.TotalSeconds -le 0; Draw-Behind $beat ($past -and $left.TotalHours -gt -24)
    if ($past) {
        if ($left.TotalHours -le -24) { Write-Best $What 8 $White; Write-Number ([string][int][Math]::Floor(-$left.TotalDays)) 20 2; Write-Best 'DAYS AGO' 37 $White; return 60 }
        if ($Look -eq 'newyear' -and -not $Name) { Write-Best 'HAPPY' 6 $Yellow; Write-Best 'NEW YEAR' 16 $White; Write-Number ([string]$day.Year) 28 2 }
        elseif ($Look -eq 'birthday') { Write-Best 'HAPPY' 6 $Yellow; Write-Best 'BIRTHDAY' 16 $White; if ($Name) { Write-Best $Name 28 $White } }
        elseif ($Look -eq 'holiday' -and -not $Name) { Write-Best 'MERRY' 10 $Yellow; Write-Best 'CHRISTMAS' 21 $White }
        else { Write-Best $What 10 $White; Write-Best 'IS HERE' 22 $Yellow }
        return 600
    }
    Write-Best $What 2 $White
    if ($left.TotalHours -ge 24) {
        $n = [string][int][Math]::Floor($left.TotalDays); $scale = if ($n.Length -le 3 -and $Look -notin 'birthday') { 3 } else { 2 }; if ((Get-Width $n $Big) * $scale -gt 60) { $scale = 2 }; Write-Number $n 12 $scale; $y = 12 + 7 * $scale + 2
        $rest = "$(if ($n -eq '1') { 'DAY' } else { 'DAYS' }) $($left.Hours)H $($left.Minutes)M"; Write-Clear $rest (Get-Middle $rest $Small) $y $Small $Yellow; return [Math]::Max(1, 60 - $now.Second)
    }
    if ($left.TotalHours -ge 1) { $t = '{0}:{1:00}' -f [Math]::Floor($left.TotalHours), $left.Minutes; Write-Number $t 14 2; $w = 'HOURS LEFT'; Write-Clear $w (Get-Middle $w $Small) 31 $Small $Yellow; return [Math]::Max(1, 60 - $now.Second) }
    $s = [int][Math]::Ceiling($left.TotalSeconds); if ($s -le 60) { $k = if ($Look -eq 'birthday') { 3 } else { 4 }; Write-Number ([string]$s) 12 $k; if ($k -eq 3) { Write-Clear 'SECONDS' (Get-Middle 'SECONDS' $Small) 36 $Small $Yellow } } else { Write-Number ('{0}:{1:00}' -f [Math]::Floor($s / 60), ($s % 60)) 14 2; Write-Clear 'MINUTES' (Get-Middle 'MINUTES' $Small) 31 $Small $Yellow }
    # every second only in the last minute; a Pixoo can freeze when that goes on for long
    $most = if ($s -gt 60) { [Math]::Min(15.0, $left.TotalSeconds - 60) } else { 1.0 }; $wait = $left.TotalSeconds % 15; if ($s -gt 60) { if ($wait -lt 0.3) { $wait += 15 } } else { $wait = 1 - (Get-Now).Millisecond / 1000 }
    return [Math]::Max(0.2, [Math]::Min($most, $wait) + 0.02)
}
if (-not $Typed -and $Look -in 'birthday', 'trip', 'plain') { Show-SetUp 'COUNTDOWN' (120, 60, 200) 'THE DATE'; Wait-ForHelp 'Type the date under Set up, like June 14 or 6/14/2027.' }
Start-Face {
    $day = Get-Day; if (-not $day) { throw "HELP|DATE NOT|UNDERSTOOD|The date '$Typed' was not understood. Try June 14, or 6/14/2027 7:00 PM." }
    # twelve pictures that make a loop; the last hour is drawn one by one, because it changes too often
    $now = Get-Now; $left = $day - $now; $moving = $left.TotalMinutes -ge 60 -or $left.TotalSeconds -le 0; if (-not $moving) { $script:Beat++; $script:Loop = ''; $wait = Show-Moment $day $now $script:Beat; Save-Face $env:FACE_OUTPUT; return $wait }
    $state = [string]($left.TotalSeconds -le 0); if ($script:Loop -ne $state) { $script:Loop = $state; [void](Show-Moment $day $now 4); Save-Face $env:FACE_OUTPUT }      # something to see at once, while the loop is made
    $all = @(); foreach ($k in 0..11) { $wait = Show-Moment $day $now $k; $all += , $script:Px.Clone() }; Save-Loop $all 130; return $wait
} 'COUNTDOWN' (120, 60, 200) "Can't draw the countdown right now."
