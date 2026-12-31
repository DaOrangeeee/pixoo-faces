# Tonight's real moon with sunrise and sunset, for the Pixoo Faces app. The moon is worked out on this PC; the sun times come free from open-meteo.com.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$City = Get-Setting 'CITY' ''; $Style = Get-Setting 'STYLE' 'both'      # both, moon or sun
 $Rad = [Math]::PI / 180
function Get-Moon([datetime]$utc) {
    # degrees from new moon (0) over full (180) and back, after Jean Meeus
    $t = (($utc - (New-Object datetime 2000, 1, 1, 12, 0, 0)).TotalDays) / 36525
    $d = (297.8501921 + 445267.1114034 * $t) * $Rad; $s = (357.5291092 + 35999.0502909 * $t) * $Rad; $m = (134.9633964 + 477198.8675055 * $t) * $Rad
    $e = $d / $Rad + 6.289 * [Math]::Sin($m) - 2.1 * [Math]::Sin($s) + 1.274 * [Math]::Sin(2 * $d - $m) + 0.658 * [Math]::Sin(2 * $d) + 0.214 * [Math]::Sin(2 * $m) + 0.11 * [Math]::Sin($d); $e = $e % 360; if ($e -lt 0) { $e += 360 }; return $e
}
function Find-Next([datetime]$utc, [double]$goal) { $a = ((Get-Moon $utc) - $goal + 360) % 360; for ($h = 3; $h -lt 760; $h += 3) { $b = ((Get-Moon $utc.AddHours($h)) - $goal + 360) % 360; if ($b -lt $a - 180) { return $utc.AddHours($h - 1.5) }; $a = $b }; return $utc }
$Seas = @(-0.38, -0.42, 0.33, 0.27), @(0.18, -0.42, 0.22, 0.2), @(0.38, -0.12, 0.24, 0.2), @(0.62, 0.12, 0.16, 0.24), @(0.44, 0.3, 0.16, 0.14), @(0.7, -0.36, 0.12, 0.14), @(-0.62, 0.02, 0.27, 0.48), @(-0.22, 0.32, 0.24, 0.2), @(-0.52, 0.46, 0.13, 0.11)
function Draw-Moon([double]$cx, [double]$cy, [double]$r, [double]$e, [bool]$south) {
    $a = $e * $Rad; $lx = [Math]::Sin($a); $lz = - [Math]::Cos($a); if ($south) { $lx = - $lx }
    for ($j = [int][Math]::Floor(- $r - 1); $j -le $r + 1; $j++) { for ($k = [int][Math]::Floor(- $r - 1); $k -le $r + 1; $k++) {
        $d = [Math]::Sqrt($k * $k + $j * $j); $cover = $r + 0.5 - $d; if ($cover -le 0) { continue }; $x = $k / $r; $y = $j / $r; $z = [Math]::Sqrt([Math]::Max(0.0, 1 - $x * $x - $y * $y)); $lit = [Math]::Max(0.0, [Math]::Min(1.0, ($x * $lx + $z * $lz) * 3.2 + 0.15))
        $u = $x; $v = $y; if ($south) { $u = - $x; $v = - $y }; $dark = 0.0; foreach ($q in $Seas) { $w = [Math]::Sqrt([Math]::Pow(($u - $q[0]) / $q[2], 2) + [Math]::Pow(($v - $q[1]) / $q[3], 2)); $dark = [Math]::Max($dark, [Math]::Min(1.0, (1.25 - $w) * 2.2)) }
        $h = (1 - 0.34 * $dark) * (0.97 + 0.03 * [Math]::Sin($k * 2.1 + $j * 1.3)); $c = (Mix-Color (22, 26, 48) @([int](255 * $h), [int](250 * $h), [int](232 * $h)) $lit); Set-Dot ([int]($cx + $k)) ([int]($cy + $j)) $c $cover
    } }
}
if (-not $City) { Show-SetUp 'MOON AND SUN' (70, 60, 150) 'YOUR CITY'; Wait-ForHelp 'Type your city under Set up.' }
$script:Place = $null; $script:Sun = $null; $script:SunDay = ''
Start-Face {
    if (-not $script:Place) { $script:Place = Find-Place $City; if (-not $script:Place) { throw "HELP|CITY|NOT FOUND|No city named '$City' was found. Try only the city, or add the state or country, like Portland, Maine." } }
    $utc = Get-UtcNow; $day = $utc.ToString('yyyy-MM-dd HH'); if ($script:SunDay -ne $day) { $w = Get-Feed "${MeteoUrl}?$(Get-Spot $script:Place)&daily=sunrise,sunset&timezone=auto&forecast_days=1"; $script:Sun = @([datetime]::Parse([string]$w.daily.sunrise[0], $Inv), [datetime]::Parse([string]$w.daily.sunset[0], $Inv), [int]$w.utc_offset_seconds); $script:SunDay = $day }
    $here = $utc.AddSeconds($script:Sun[2]); $e = Get-Moon $utc; $lit = [int][Math]::Round((1 - [Math]::Cos($e * $Rad)) * 50); $south = [double]$script:Place.latitude -lt 0
    $full = Find-Next $utc 180; $new = Find-Next $utc 0; $days = { param($t) [int]($t.AddSeconds($script:Sun[2]).Date - $here.Date).TotalDays }; $f = & $days $full; $n = & $days $new
    $word = if ($f -eq 0 -or $f -ge 29 -and $lit -ge 99) { 'FULL', 'MOON' } elseif ($n -eq 0 -or $lit -le 1) { 'NEW', 'MOON' } elseif ([Math]::Abs($e - 90) -lt 6.5) { 'FIRST', 'QUARTER' } elseif ([Math]::Abs($e - 270) -lt 6.5) { 'LAST', 'QUARTER' } elseif ($e -lt 90) { 'WAXING', 'CRESCENT' } elseif ($e -lt 180) { 'WAXING', 'GIBBOUS' } elseif ($e -lt 270) { 'WANING', 'GIBBOUS' } else { 'WANING', 'CRESCENT' }
    Clear-Face $null; Fill-Down 0 0 64 40 (6, 8, 30) (24, 26, 70); foreach ($p in (3, 3), (37, 2), (60, 5), (33, 33), (58, 31), (2, 34), (47, 36), (31, 6)) { Set-Dot $p[0] $p[1] (255, 255, 255) 0.7 }
    if ($Style -eq 'moon') {
        Fill-Down 0 40 64 24 (24, 26, 70) (12, 12, 44); Fill-Disc 32 26 27 (150, 170, 255) (0.02 + 0.08 * $lit / 100); Draw-Moon 32 26 22.5 $e $south; $t = "$($word -join ' ')"; if ($t.Length -gt 14) { $t = "$($word[1]) $lit%" }; Write-Clear $t (Get-Middle $t $Small) 51 $Small $White
        $t = if ($f -eq 0) { 'FULL TONIGHT' } elseif ($f -eq 1) { 'FULL TOMORROW' } else { "FULL IN $f DAYS" }; Write-Clear $t (Get-Middle $t $Small) 58 $Small $Yellow; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 300
    }
    if ($Style -eq 'sun') {
        $up = $here -gt $script:Sun[0] -and $here -lt $script:Sun[1]; $q = ($here - $script:Sun[0]).TotalSeconds / ($script:Sun[1] - $script:Sun[0]).TotalSeconds; $low = [Math]::Min([Math]::Abs($q), [Math]::Abs(1 - $q)) -lt 0.1
        if ($low) { Fill-Down 0 0 64 40 (60, 40, 120) (255, 140, 80) } elseif ($up) { Fill-Down 0 0 64 40 (30, 110, 220) (150, 210, 255) } else { Fill-Down 0 0 64 40 (6, 8, 30) (30, 34, 84); foreach ($p in (6, 5), (20, 11), (33, 4), (47, 9), (58, 3), (12, 20), (52, 22)) { Set-Dot $p[0] $p[1] (255, 255, 255) 0.7 } }
        for ($x = 5; $x -le 58; $x++) { if ($x % 3) { Set-Dot $x ([int](39 - 30 * [Math]::Sin([Math]::PI * ($x - 5) / 53))) (255, 255, 255) 0.4 } }
        if ($q -gt 0 -and $q -lt 1) { $sx = 5 + 53 * $q; $sy = 39 - 30 * [Math]::Sin([Math]::PI * $q); Fill-Disc $sx $sy 10 (255, 230, 120) 0.25; Fill-Disc $sx $sy 5.5 (255, 214, 70); Fill-Disc ($sx - 0.6) ($sy - 0.6) 4 (255, 236, 130) } else { Draw-Moon 32 18 8 $e $south }
        for ($x = 0; $x -lt 64; $x++) { $h = 38 + [int](2 * [Math]::Sin($x / 7) + 1.4 * [Math]::Sin($x / 3.1)); Fill-Box $x $h 1 (64 - $h) (14, 40, 44) }; Fill-Box 0 42 64 22 (10, 26, 36)
        Draw-Art ('...y...', '..yyy..', '.yyyyy.') 2 45 @{ y = $Yellow }; Write-Text (Format-Time $script:Sun[0] $false) 11 44 $Small $Yellow; $b = Format-Time $script:Sun[1] $false; Write-Right $b 62 44 $Small (255, 150, 90); $long = $script:Sun[1] - $script:Sun[0]; $t = "DAY $($long.Hours)H $($long.Minutes)M"; Write-Middle $t 51 $Small $White
        $next = if ($here -lt $script:Sun[0]) { "SUNRISE $(Format-Left ($script:Sun[0] - $here))" } elseif ($up) { "SUNSET $(Format-Left ($script:Sun[1] - $here))" } else { 'SUN IS DOWN' }; if ((Get-Width $next $Small) -gt 62) { $next = $next -replace '^SUN', '' }; Write-Middle $next 58 $Small (150, 210, 255); Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 60
    }
    Fill-Disc 15 19 16.5 (150, 170, 255) (0.02 + 0.10 * $lit / 100); Draw-Moon 15 19 13.4 $e $south
    Write-Text $word[0] 31 5 $Small $White; Write-Text $word[1] 31 12 $Small $White; Write-Text "$lit%" 31 20 $Mid (200, 212, 255)
    $soon = if ($f -eq 0) { 'TONIGHT' } elseif ($f -le $n -or $n -eq 0) { "FULL $($f)D" } else { "NEW $($n)D" }; Write-Text $soon 31 30 $Small $Yellow
    # the way of the sun, and where it is now
    $sky = if ($here -gt $script:Sun[0] -and $here -lt $script:Sun[1]) { @(36, 110, 210), @(255, 190, 120) } else { @(30, 24, 80), @(120, 60, 110) }; Fill-Down 0 40 64 24 $sky[0] $sky[1]; $old = $null
    for ($x = 6; $x -le 57; $x++) { $y = 55 - 11 * [Math]::Sin([Math]::PI * ($x - 6) / 51); if ($x % 2) { Set-Dot $x ([int]$y) (255, 255, 255) 0.55 } }
    $q = ($here - $script:Sun[0]).TotalSeconds / ($script:Sun[1] - $script:Sun[0]).TotalSeconds; if ($q -gt 0 -and $q -lt 1) { $sx = 6 + 51 * $q; $sy = 55 - 11 * [Math]::Sin([Math]::PI * $q); Fill-Disc $sx $sy 5 (255, 230, 120) 0.3; Fill-Disc $sx $sy 2.7 (255, 226, 90) }
    Fill-Box 0 56 64 8 (14, 14, 34); $a = Format-Time $script:Sun[0] $false; $b = Format-Time $script:Sun[1] $false; Write-Text $a 1 58 $Small $Yellow; Write-Right $b 62 58 $Small (255, 150, 90); Draw-Art ('.y.', 'yyy') 30 59 @{ y = (255, 226, 90) }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 300
} 'MOON AND SUN' (70, 60, 150) "Can't look up the sun times right now. Trying again by itself."
