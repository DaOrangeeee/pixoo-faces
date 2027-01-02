# A year where every day is one colored dot: how you felt, or how warm it was. For the Pixoo Faces app. Your moods stay on this PC. Temperatures free from open-meteo.com.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'mood'; $Mood = Get-Setting 'MOOD' 'none'; $Which = Get-Setting 'DAY' ''; $City = Get-Setting 'CITY' ''; $Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'year.txt'      # mood or warmth
$Moods = [ordered]@{ great = @('GREAT', (255, 210, 60)); good = @('GOOD', (90, 220, 120)); okay = @('OKAY', (80, 180, 240)); low = @('LOW', (130, 110, 230)); bad = @('BAD', (240, 80, 90)) }; $script:Days = @{}; $script:Warm = $null; $script:Place = $null; $script:AskAt = [datetime]::MinValue
if ($Style -eq 'warmth' -and -not $City) { Show-SetUp 'YEAR' (200, 110, 50) 'YOUR CITY'; Wait-ForHelp 'Type your city under Set up.' }
if ($Style -ne 'warmth') {
    try { foreach ($l in (Get-Content $Memory -ErrorAction Stop)) { $p = $l.Split(' '); if ($p.Count -eq 2) { $script:Days[$p[0]] = $p[1] } } } catch { }
    if ($Moods.Contains($Mood)) {
        # a day of the month means the last one that is not in the future. The same choice is only written once
        $now = Get-Now; $n = 0; if (-not [int]::TryParse($Which, [ref]$n) -or $n -lt 1 -or $n -gt 31) { Show-SetUp 'YEAR' (200, 110, 50) 'THE DAY'; Wait-ForHelp 'Type the day of the month for this mood, from 1 to 31.' }
        $last = $script:Days['last']; if ($last -ne "$Mood/$n" ) { $d = $now.Date; while ($d.Day -ne $n) { $d = $d.AddDays(-1) }; $script:Days[$d.ToString('yyyy-MM-dd', $Inv)] = $Mood; $script:Days['last'] = "$Mood/$n"; try { Set-Content $Memory @($script:Days.Keys | Sort-Object | ForEach-Object { "$_ $($script:Days[$_])" }) } catch { } }
    }
}
function Get-Heat([double]$c) { $s = @(-20, (150, 110, 255)), @(-5, (70, 120, 255)), @(5, (60, 200, 240)), @(14, (80, 214, 120)), @(22, (255, 214, 70)), @(29, (255, 130, 50)), @(38, (230, 40, 60)); if ($c -le $s[0][0]) { return , $s[0][1] }; for ($i = 1; $i -lt $s.Count; $i++) { if ($c -le $s[$i][0]) { return , (Mix-Color $s[$i - 1][1] $s[$i][1] (($c - $s[$i - 1][0]) / ($s[$i][0] - $s[$i - 1][0]))) } }; return , $s[-1][1] }
Start-Live {
    $now = (Get-Now).Date; $first = New-Object datetime $now.Year, 1, 1; Clear-Face (10, 11, 20)
    if ($Style -eq 'warmth') {
        if (-not $script:Place) { $script:Place = Find-Place $City; if (-not $script:Place) { throw "HELP|CITY|NOT FOUND|No city named '$City' was found. Try only the city, or add the state or country, like Portland, Maine." } }; $first = (New-Object datetime $now.Year, $now.Month, 1).AddMonths(-11)
        if (-not $script:Warm -or [datetime]::UtcNow -ge $script:AskAt) { $u = if ($TestWeb) { "$TestWeb/v1/archive" } else { 'https://archive-api.open-meteo.com/v1/archive' }; try { $a = Get-Feed "${u}?$(Get-Spot $script:Place)&start_date=$($first.ToString('yyyy-MM-dd', $Inv))&end_date=$($now.AddDays(-3).ToString('yyyy-MM-dd', $Inv))&daily=temperature_2m_mean&timezone=auto"; $b = Get-Feed "${MeteoUrl}?$(Get-Spot $script:Place)&past_days=7&forecast_days=1&daily=temperature_2m_mean&timezone=auto"; $w = @{}; foreach ($q in $a, $b) { for ($i = 0; $i -lt @($q.daily.time).Count; $i++) { $v = @($q.daily.temperature_2m_mean)[$i]; if ($null -ne $v) { $w[[string]@($q.daily.time)[$i]] = [double]$v } } }; if (-not $w.Count) { throw 'no temperatures' }; $script:Warm = $w; $script:AskAt = [datetime]::UtcNow.AddHours(6) } catch { if (-not $script:Warm) { throw }; $script:AskAt = [datetime]::UtcNow.AddMinutes(20) } }
    }
    $known = 0; foreach ($m in 0..11) { $a = $first.AddMonths($m); $y = 15 + $m * 4; for ($d = 1; $d -le [datetime]::DaysInMonth($a.Year, $a.Month); $d++) { $t = New-Object datetime $a.Year, $a.Month, $d; $k = $t.ToString('yyyy-MM-dd', $Inv); $c = if ($t -gt $now) { 22, 24, 38 } else { 44, 48, 70 }; if ($Style -eq 'warmth') { if ($script:Warm.ContainsKey($k) -and $t -le $now) { $c = Get-Heat $script:Warm[$k] } } elseif ($script:Days[$k] -and $Moods.Contains($script:Days[$k])) { $c = $Moods[$script:Days[$k]][1]; $known++ }; $x = 1 + ($d - 1) * 2; Fill-Box $x $y 2 3 $c; if ($d % 2 -eq 0) { Fill-Shade $x $y 2 3 (0, 0, 0) 0.13 }; if ($t -eq $now) { Fill-Box $x ($y - 1) 2 1 $White; Fill-Box $x ($y + 3) 2 1 $White } } }
    if ($Style -eq 'warmth') { Write-Text (Limit-Name (Get-Plain ([string]$script:Place.name)) $Small 62) 1 1 $Small $White; for ($x = 0; $x -lt 62; $x++) { Fill-Box (1 + $x) 9 1 2 (Get-Heat (-20 + 58 * $x / 61)) } }
    else { $t = [string]$now.Year; Write-Text $t 1 2 $Mid $White; $q = $script:Days[$now.ToString('yyyy-MM-dd', $Inv)]; if ($q -and $Moods.Contains($q)) { $c = $Moods[$q][1]; Write-Right $Moods[$q][0] 51 4 $Small $c; Fill-Disc 57.5 6 5.4 $c; Fill-Box 55 4 1 2 (20, 20, 30); Fill-Box 59 4 1 2 (20, 20, 30); $up = $q -in 'great', 'good'; $flat = $q -eq 'okay'; Fill-Box 55 8 5 1 (20, 20, 30); if (-not $flat) { Fill-Box 54 $(if ($up) { 7 } else { 9 }) 1 1 (20, 20, 30); Fill-Box 60 $(if ($up) { 7 } else { 9 }) 1 1 (20, 20, 30) } } else { $x = 34; foreach ($v in $Moods.Values) { Fill-Box $x 4 4 4 $v[1]; $x += 6 } } }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return [Math]::Max(60, ((Get-Now).Date.AddDays(1) - (Get-Now)).TotalSeconds + 2)
} {
    # a mood for today, or nothing again
    param($b) if ($Style -eq 'warmth') { return }; $k = (Get-Now).ToString('yyyy-MM-dd', $Inv); $v = $b.ToLowerInvariant(); if ($Moods.Contains($v)) { $script:Days[$k] = $v } else { $script:Days.Remove($k) }; try { Set-Content $Memory @($script:Days.Keys | Sort-Object | ForEach-Object { "$_ $($script:Days[$_])" }) } catch { }
} 'YEAR' (200, 110, 50) "Can't look up the temperatures right now. Trying again by itself."
