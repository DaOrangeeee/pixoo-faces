# The time in up to four cities, for the Pixoo Faces app. Their time zones come free from open-meteo.com, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'sky'        # sky, dials or board
$Cities = @(1..4 | ForEach-Object { Get-Setting "CITY$_" '' } | Where-Object { $_ })
$script:Zones = $null; $script:AskAt = [datetime]::MinValue
if (-not $Cities.Count) { Show-SetUp 'WORLD CLOCK' (40, 110, 200) 'YOUR CITIES'; Wait-ForHelp 'Type one to four cities under Set up.' }
function Get-Zones {
    $script:Found = @{}; $all = @()
    foreach ($c in $Cities) { $p = Find-Place $c; if (-not $p) { throw "HELP|CITY|NOT FOUND|No city named '$c' was found. Try only the city, or add the country, like Paris, France." }; $w = Get-Feed "${MeteoUrl}?$(Get-Spot $p)&current=is_day&daily=sunrise,sunset&timezone=auto&forecast_days=1"; $all += @{ Name = (Get-Plain ([string]$p.name)); Typed = $c; Shift = [int]$w.utc_offset_seconds; Up = [datetime]::Parse([string]$w.daily.sunrise[0], $Inv).TimeOfDay.TotalHours; Down = [datetime]::Parse([string]$w.daily.sunset[0], $Inv).TimeOfDay.TotalHours } }
    return $all
}
function Get-SkyColors([double]$h, $z) {
    # night, dawn, day or dusk
    $edge = [Math]::Min([Math]::Abs($h - $z.Up), [Math]::Abs($h - $z.Down)); if ($edge -lt 0.8) { return @(70, 50, 130), @(240, 130, 90) }; if ($h -gt $z.Up -and $h -lt $z.Down) { return @(34, 112, 214), @(100, 176, 246) }; return @(7, 10, 34), @(26, 34, 82)
}
# dials: a round clock for each city, white by day and dark by night
function Show-Dials([datetime]$utc) {
    Clear-Face (10, 12, 24); $n = $script:Zones.Count; $i = 0; $r = if ($n -eq 1) { 25 } elseif ($n -eq 2) { 14 } else { 11.5 }
    foreach ($z in $script:Zones) {
        $t = $utc.AddSeconds($z.Shift); $h = $t.TimeOfDay.TotalHours; $day = $h -gt $z.Up -and $h -lt $z.Down; $cx = if ($n -eq 1) { 31.5 } else { 15.5 + 32 * ($i % 2) }; $cy = if ($n -eq 1) { 26 } elseif ($n -eq 2) { 26 } else { 12 + 32 * [Math]::Floor($i / 2) }; if ($n -eq 3 -and $i -eq 2) { $cx = 31.5 }
        $face, $ink, $rim = if ($day) { @(240, 242, 250), @(24, 30, 60), @(255, 196, 70) } else { @(30, 36, 78), @(230, 236, 255), @(100, 116, 220) }; Fill-Disc $cx $cy $r $rim; Fill-Disc $cx $cy ($r - 1.4) $face
        for ($k = 0; $k -lt 12; $k++) { $a = $k * [Math]::PI / 6; Set-Dot ([int][Math]::Round($cx + [Math]::Sin($a) * ($r - 2.8))) ([int][Math]::Round($cy - [Math]::Cos($a) * ($r - 2.8))) $ink $(if ($k % 3) { 0.35 } else { 0.9 }) }
        $a = $h * [Math]::PI / 6; Draw-Line $cx $cy ($cx + [Math]::Sin($a) * $r * 0.48) ($cy - [Math]::Cos($a) * $r * 0.48) $(if ($n -eq 1) { 2.6 } else { 1.5 }) $ink; $a = $t.Minute * [Math]::PI / 30; Draw-Line $cx $cy ($cx + [Math]::Sin($a) * $r * 0.74) ($cy - [Math]::Cos($a) * $r * 0.74) $(if ($n -eq 1) { 1.7 } else { 1 }) (235, 80, 70)
        $room = if ($n -eq 1) { 62 } else { 30 }; $name = $z.Name; if ((Get-Width $name $Small) -gt $room) { $name = Limit-Text $name $Small $room }; Write-Text $name ([int][Math]::Round($cx + 0.5 - (Get-Width $name $Small) / 2)) ([int]($cy + $r + 2)) $Small $(if ($day) { 255, 214, 110 } else { 160, 176, 255 }); $i++
    }
}
# board: like the departures at an airport
function Show-Board([datetime]$utc) {
    Clear-Face (12, 12, 14); Fill-Box 0 0 64 9 (240, 190, 30); Write-Middle 'WORLD TIME' 2 $Small (20, 18, 10); $y = 11; $here = (Get-Now).Date
    foreach ($z in $script:Zones) { $t = $utc.AddSeconds($z.Shift); $clock = Format-Time $t $false; $x = 63 - $clock.Length * 5; if ($clock.Length -gt 5) { $x -= 1 }; Fill-Box 0 $y 64 11 (30, 30, 36); Fill-Box 0 ($y + 5) 64 1 (18, 18, 22); $k = 63 - (Get-Width $clock $Small); $name = Limit-Text $z.Name $Small ($k - 4); Write-Text $name 1 ($y + 3) $Small (255, 214, 90); Write-Text $clock $k ($y + 3) $Small $White; $y += 13 }
}
Start-Face {
    if (-not $script:Zones -or [datetime]::UtcNow -ge $script:AskAt) { try { $script:Zones = @(Get-Zones); $script:AskAt = [datetime]::UtcNow.AddHours(1) } catch { if (-not $script:Zones -or "$_" -like 'HELP|*') { throw }; $script:AskAt = [datetime]::UtcNow.AddMinutes(5) } }
    if ($Style -ne 'sky') { if ($Style -eq 'dials') { Show-Dials (Get-UtcNow) } else { Show-Board (Get-UtcNow) }; Save-Face $env:FACE_OUTPUT; return [Math]::Max(1, 60 - (Get-Now).Second) }
    $n = $script:Zones.Count; $tall = [Math]::Floor(64 / $n); $utc = Get-UtcNow; $here = (Get-Now).Date; Clear-Face $null; $i = 0
    foreach ($z in $script:Zones) {
        $t = $utc.AddSeconds($z.Shift); $h = $t.TimeOfDay.TotalHours; $sky = Get-SkyColors $h $z; $y = $i * $tall; $end = if ($i -eq $n - 1) { 64 } else { $y + $tall }; Fill-Down 0 $y 64 ($end - $y) $sky[0] $sky[1]; $day = $h -gt $z.Up -and $h -lt $z.Down
        if (-not $day) { foreach ($p in (9, 3), (27, 6), (41, 2), (55, 9), (18, 11)) { if ($p[1] -lt $tall - 2) { Set-Dot $p[0] ($y + $p[1]) (255, 255, 255) 0.45 } } }
        if ($day) { Fill-Disc 58 ($y + 4) 2.4 (255, 226, 110) } else { Fill-Disc 58 ($y + 4) 2.4 (226, 232, 250); Fill-Disc 59.6 ($y + 3) 2 $sky[0] }
        $extra = [int]($t.Date - $here).TotalDays; $mark = if ($extra -gt 0) { '+1' } elseif ($extra -lt 0) { '-1' } else { '' }; $clock = Format-Time $t $false; $end2 = ''; if (-not $Hours24) { $end2 = $clock.Substring($clock.Length - 1); $clock = $clock.Substring(0, $clock.Length - 1) }
        $name = Limit-Name $z.Name $Small 50; $scale = if ($n -le 2) { 2 } else { 1 }; $font = if ($n -le 2) { $Mid } else { $Big }; $high = 7 * $scale; $gap = if ($n -eq 4) { 1 } elseif ($n -eq 3) { 3 } else { 5 }; $top = $y + [Math]::Max(1, [Math]::Floor(($tall - 5 - 2 - $high) / 2)); if ($n -eq 4) { $top = $y + 1 }
        Write-Clear $name 2 $top $Small (226, 234, 255) 1 (Mix-Color $sky[0] (0, 0, 0) 0.6); $ty = $top + $(if ($n -eq 4) { 7 } else { 8 }); Write-Clear $clock 2 $ty $font $White $scale (Mix-Color $sky[0] (0, 0, 0) 0.6); $x = 2 + ((Get-Width $clock $font) + 1) * $scale + 1
        if ($end2) { Write-Clear "$($end2)M" $x ($ty + $high - 5) $Small $Yellow 1 (Mix-Color $sky[0] (0, 0, 0) 0.6) }; if ($mark) { Write-Clear $mark (63 - (Get-Width $mark $Small)) ($ty + $high - 5) $Small $White 1 (Mix-Color $sky[0] (0, 0, 0) 0.6) }
        $i++
    }
    Save-Face $env:FACE_OUTPUT; return [Math]::Max(1, 60 - (Get-Now).Second)
} 'WORLD CLOCK' (40, 110, 200) "Can't look up the cities right now. Trying again by itself."
