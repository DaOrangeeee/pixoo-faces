# The next events of your own calendar, for the Pixoo Faces app. It reads the private link that Google, Outlook and Apple calendars offer.
# The link stays on this PC, encrypted by the app, and only your calendar's server is asked. With "Run in background" on, it pops up before events.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Link = "$env:CALENDAR_LINK".Trim() -replace '^webcals?://', 'https://'; $Before = Get-Setting 'POPUPS' '10'      # minutes, or none
$Style = Get-Setting 'STYLE' 'list'        # list, next or day
$Blue = 50, 110, 220; $Bars = (90, 170, 255), (255, 140, 90), (120, 230, 140); $Every = 300; if ($TestWeb) { $Every = 1 }
if (-not $Link) { Show-SetUp 'CALENDAR' $Blue 'YOUR LINK'; Wait-ForHelp 'Paste the private link of your calendar under Set up. The guide shows where to find it.' }
if ($Link -notmatch '^https://' -and -not $TestWeb) { Show-Notice 'CALENDAR' $Blue ('LINK NOT', 'RIGHT'); Wait-ForHelp 'That is not a calendar link. It starts with https:// and usually ends in .ics. The guide shows where to find it.' }

# ---------------- READING THE CALENDAR FILE ----------------
$Zones = @{}; 'America/New_York=Eastern Standard Time;America/Detroit=Eastern Standard Time;America/Toronto=Eastern Standard Time;America/Chicago=Central Standard Time;America/Denver=Mountain Standard Time;America/Phoenix=US Mountain Standard Time;America/Los_Angeles=Pacific Standard Time;America/Vancouver=Pacific Standard Time;America/Anchorage=Alaskan Standard Time;Pacific/Honolulu=Hawaiian Standard Time;America/Halifax=Atlantic Standard Time;America/Mexico_City=Central Standard Time (Mexico);America/Sao_Paulo=E. South America Standard Time;Europe/London=GMT Standard Time;Europe/Dublin=GMT Standard Time;Europe/Lisbon=GMT Standard Time;Europe/Paris=Romance Standard Time;Europe/Madrid=Romance Standard Time;Europe/Brussels=Romance Standard Time;Europe/Berlin=W. Europe Standard Time;Europe/Amsterdam=W. Europe Standard Time;Europe/Rome=W. Europe Standard Time;Europe/Vienna=W. Europe Standard Time;Europe/Zurich=W. Europe Standard Time;Europe/Stockholm=W. Europe Standard Time;Europe/Oslo=W. Europe Standard Time;Europe/Copenhagen=Romance Standard Time;Europe/Prague=Central Europe Standard Time;Europe/Warsaw=Central European Standard Time;Europe/Athens=GTB Standard Time;Europe/Helsinki=FLE Standard Time;Europe/Istanbul=Turkey Standard Time;Europe/Moscow=Russian Standard Time;Asia/Dubai=Arabian Standard Time;Asia/Kolkata=India Standard Time;Asia/Bangkok=SE Asia Standard Time;Asia/Singapore=Singapore Standard Time;Asia/Shanghai=China Standard Time;Asia/Hong_Kong=China Standard Time;Asia/Seoul=Korea Standard Time;Asia/Tokyo=Tokyo Standard Time;Australia/Sydney=AUS Eastern Standard Time;Australia/Melbourne=AUS Eastern Standard Time;Australia/Brisbane=E. Australia Standard Time;Australia/Perth=W. Australia Standard Time;Pacific/Auckland=New Zealand Standard Time;UTC=UTC;Etc/UTC=UTC'.Split(';') | ForEach-Object { $q = $_.Split('='); $Zones[$q[0]] = $q[1] }
function Read-When([string]$rule, [string]$v) {
    # its own wall time and zone, so repeats keep their hour when the clocks change
    $m = [regex]::Match($v, '^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)?(Z?))?'); if (-not $m.Success) { return $null }; $g = $m.Groups
    $d = New-Object datetime ([int]$g[1].Value), ([int]$g[2].Value), ([int]$g[3].Value); if (-not $g[4].Success) { return @{ At = $d; All = $true; Zone = $null } }
    $d = $d.AddHours([int]$g[4].Value).AddMinutes([int]$g[5].Value); $zone = [TimeZoneInfo]::Local; if ($g[7].Value) { $zone = [TimeZoneInfo]::Utc } elseif ($rule -match 'TZID="?([^";:]+)') { $id = $Matches[1]; if ($Zones[$id]) { $id = $Zones[$id] }; try { $zone = [TimeZoneInfo]::FindSystemTimeZoneById($id) } catch { } }
    return @{ At = $d; All = $false; Zone = $zone }
}
function To-Local([datetime]$d, $zone) { if (-not $zone) { return $d }; $d = [datetime]::SpecifyKind($d, 'Unspecified'); if ($zone.IsInvalidTime($d)) { $d = $d.AddHours(1) }; return [TimeZoneInfo]::ConvertTime($d, $zone, [TimeZoneInfo]::Local) }
$DayNames = 'SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'
function Get-Repeats([datetime]$first, [string]$rule, [datetime]$until) {
    # every start in its own zone, in order
    $r = @{}; foreach ($p in $rule.Split(';')) { $q = $p.Split('='); if ($q.Count -eq 2) { $r[$q[0].ToUpperInvariant()] = $q[1] } }
    $step = [Math]::Max(1, [int]('0' + $r.INTERVAL)); $most = if ($r['COUNT']) { [int]$r['COUNT'] } else { 100000 }; if ($r.UNTIL) { $u = Read-When '' $r.UNTIL; $e = $u.At; if ($u.All) { $e = $e.AddDays(1) } else { $e = $e.AddHours(14) }; if ($e -lt $until) { $until = $e } }
    $days = @(if ($r.BYDAY) { $r.BYDAY.Split(',') }); $n = 0
    for ($k = 0; $k -lt 12000; $k++) {
        $some = @(switch ($r.FREQ) {
            'DAILY' { $d = $first.AddDays($k * $step); if (-not $days.Count -or $DayNames[[int]$d.DayOfWeek] -in $days) { $d }; if ($d -gt $until) { $d } }
            'WEEKLY' { $week = $first.AddDays( - (([int]$first.DayOfWeek + 6) % 7) + 7 * $k * $step); if ($days.Count) { foreach ($i in 0..6) { $d = $week.AddDays($i); if ($DayNames[[int]$d.DayOfWeek] -in $days) { $d } } } else { $first.AddDays(7 * $k * $step) } }
            'MONTHLY' { $m = (New-Object datetime $first.Year, $first.Month, 1).AddMonths($k * $step) + $first.TimeOfDay; $long = [datetime]::DaysInMonth($m.Year, $m.Month)
                if ($days.Count) { $hits = @(foreach ($i in 0..($long - 1)) { $d = $m.AddDays($i); foreach ($w in $days) { if ($w -match '^([+-]?\d*)(\w\w)$' -and $DayNames[[int]$d.DayOfWeek] -eq $Matches[2]) { $nth = $Matches[1]; if (-not $nth -or ([int]$nth -gt 0 -and [Math]::Ceiling(($i + 1) / 7) -eq [int]$nth) -or ([int]$nth -lt 0 -and [Math]::Ceiling(($long - $i) / 7) -eq - [int]$nth)) { $d } } } }); if ($r.BYSETPOS) { $s = [int]$r.BYSETPOS; if ($s -lt 0) { $s += $hits.Count } else { $s-- }; if ($s -ge 0 -and $s -lt $hits.Count) { $hits[$s] } } else { $hits } }
                else { foreach ($x in $(if ($r.BYMONTHDAY) { $r.BYMONTHDAY.Split(',') } else { $first.Day })) { $x = [int]$x; if ($x -lt 0) { $x += $long + 1 }; if ($x -ge 1 -and $x -le $long) { $m.AddDays($x - 1) } } } }
            'YEARLY' { $y = $first.Year + $k * $step; if ($y -lt 9000 -and $first.Day -le [datetime]::DaysInMonth($y, $first.Month)) { (New-Object datetime $y, $first.Month, $first.Day) + $first.TimeOfDay } }
            default { $first } })
        foreach ($d in $some) { if ($d -lt $first) { continue }; if ($d -gt $until -or $n -ge $most) { return }; $n++; $d }
        if ($r.FREQ -notin 'DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY') { return }; if ($r.FREQ -eq 'YEARLY' -and $first.Year + $k * $step -gt $until.Year) { return }
    }
}
function Read-Calendar([string]$text, [datetime]$from, [datetime]$to) {
    if ($text -notmatch 'BEGIN:VCALENDAR') { throw 'HELP|NOT A|CALENDAR|The link does not lead to a calendar. Copy the private address that ends in .ics. The guide shows where to find it.' }
    $all = @(); $moved = @{}; $text = $text -replace '\r?\n[ \t]', ''
    foreach ($b in [regex]::Matches($text, '(?s)BEGIN:VEVENT\r?\n(.*?)END:VEVENT')) {
        $e = @{ Title = ''; Rule = ''; Out = @() }; $part = $b.Groups[1].Value -replace '(?s)BEGIN:VALARM.*?END:VALARM\r?\n?', ''
        foreach ($l in ($part -split '\r?\n')) {
            $m = [regex]::Match($l, '^([A-Z-]+)((?:;[^:"]*(?:"[^"]*")?)*):(.*)$'); if (-not $m.Success) { continue }; $v = $m.Groups[3].Value; $p = $m.Groups[2].Value
            switch ($m.Groups[1].Value) { 'SUMMARY' { $e.Title = $v -replace '\\n', ' ' -replace '\\(.)', '$1' } 'DTSTART' { $e.Start = Read-When $p $v } 'DTEND' { $e.End = Read-When $p $v } 'DURATION' { if ($v -match '^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?') { $e.Long = New-Object timespan ([int]('0' + $Matches[1])), ([int]('0' + $Matches[2])), ([int]('0' + $Matches[3])), 0 } } 'RRULE' { $e.Rule = $v } 'EXDATE' { foreach ($x in $v.Split(',')) { $w = Read-When $p $x; if ($w) { $e.Out += (To-Local $w.At $w.Zone) } } } 'UID' { $e.Uid = $v } 'RECURRENCE-ID' { $e.Was = Read-When $p $v } 'STATUS' { $e.Status = $v } }
        }
        if (-not $e.Start) { continue }; if ($e.Was) { $moved["$($e.Uid)|$((To-Local $e.Was.At $e.Was.Zone).ToString('s'))"] = $true }; if ($e.Status -eq 'CANCELLED') { continue }
        if ($e.End) { $e.Long = (To-Local $e.End.At $e.End.Zone) - (To-Local $e.Start.At $e.Start.Zone) } elseif (-not $e.Long) { $e.Long = New-Object timespan $(if ($e.Start.All) { 24 } else { 0 }), 0, 0 }; $all += $e
    }
    $found = @(foreach ($e in $all) {
        $starts = if ($e.Rule) { @(Get-Repeats $e.Start.At $e.Rule $to.AddDays(1)) } else { @($e.Start.At) }
        foreach ($s in $starts) { $l = To-Local $s $e.Start.Zone; if ($l -gt $to -or $l + $e.Long -le $from -or ($e.Rule -and ($l -in $e.Out -or $moved["$($e.Uid)|$($l.ToString('s'))"]))) { continue }; @{ Title = $(if ($e.Title) { $e.Title } else { 'Busy' }); At = $l; End = $l + $e.Long; All = $e.Start.All } }
    }); return @($found | Sort-Object { $_.At }, { $_.Title })
}

# ---------------- THE PICTURES ----------------
function Write-Title([string]$t, $x, $y, $room, [int]$most, $c) { $p = Get-Plain $t; if (-not (Test-Drawable $p)) { Write-System $t $x ($y - $(if ($most -eq 1) { 2 } else { 1 })) $room $(if ($most -eq 1) { 10 } else { 12 }) $c; return }; foreach ($l in (Split-Lines $p $Small $room $most)) { Write-Text $l $x $y $Small $c; $y += 7 } }
function Get-Label($e, [datetime]$now) {
    if ($e.All) { if ($e.At -le $now) { return 'TODAY' } } elseif ($e.At -le $now) { return 'NOW' }; $d = ($e.At.Date - $now.Date).TotalDays; $t = if ($e.All) { '' } else { Format-Time $e.At $false }
    $day = if ($d -eq 0) { '' } elseif ($d -eq 1) { 'TMRW' } elseif ($d -lt 7) { $e.At.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $e.At }; return "$day $t".Trim()
}
function Show-List($list, [datetime]$now) {
    Clear-Face (8, 10, 20); Show-Bar $now.ToString('ddd', $Inv).ToUpperInvariant() $(if ($DayFirst) { $now.ToString('d MMM', $Inv) } else { $now.ToString('MMM d', $Inv) }).ToUpperInvariant() $Blue
    if (-not $list.Count) { Draw-Art ('....w....', '...ww....', '..www....', '..www....', '..wwww..w', '...wwwwww', '....wwww.') 23 15 @{ w = (150, 180, 255) } 2; Write-Middle 'NOTHING' 36 $Mid $White; Write-Middle 'PLANNED' 47 $Mid $Gray; return }
    $e = $list[0]; $c = $Bars[0]; Fill-Box 0 9 64 25 (20, 30, 62); Fill-Box 0 9 2 25 $c; $left = $e.At - $now; $word = Get-Label $e $now
    Write-Text $word 4 11 $Small $Yellow; if (-not $e.All -and $left.TotalSeconds -gt 0 -and $left.TotalHours -lt 24) { $t = Format-Left $left; Write-Right $(if ((Get-Width "$word IN $t" $Small) -le 54) { "IN $t" } else { $t }) 62 11 $Small $Lime }
    Write-Title $e.Title 4 19 58 2 $White; $y = 36; $n = 1; foreach ($e in @($list | Select-Object -Skip 1 -First 2)) { Fill-Box 0 $y 2 13 $Bars[$n]; Write-Text (Get-Label $e $now) 4 $y $Small (Mix-Color $Bars[$n] (255, 255, 255) 0.2); Write-Title $e.Title 4 ($y + 7) 59 1 $White; $y += 15; $n++ }
}
# next: one event, large, with the time until it starts
function Show-Next($list, [datetime]$now) {
    if (-not $list.Count) { Show-List $list $now; return }; $e = $list[0]; $left = $e.At - $now; $soon = -not $e.All -and $left.TotalMinutes -le 15; Clear-Face $null; if ($soon) { Fill-Down 0 0 64 64 (200, 70, 50) (80, 14, 40) } else { Fill-Down 0 0 64 64 (44, 70, 170) (16, 14, 56) }
    $many = if ($e.All) { 'TODAY' } elseif ($left.TotalSeconds -le 0) { 'NOW' } elseif ($left.TotalMinutes -lt 60) { "$([Math]::Ceiling($left.TotalMinutes))" } elseif ($left.TotalHours -lt 24) { "$([Math]::Floor($left.TotalHours)):$($left.Minutes.ToString('00'))" } else { "$([int]($e.At.Date - $now.Date).TotalDays)" }; if ($e.All -and $e.At -gt $now) { $many = "$([int]($e.At.Date - $now.Date).TotalDays)" }
    $unit = if ($many -match '^\d+$') { if (-not $e.All -and $left.TotalMinutes -lt 60) { 'MINUTES' } elseif ($many -eq '1') { 'DAY' } else { 'DAYS' } } elseif ($many -match ':') { 'HOURS' } else { '' }
    $scale = if ((Get-Width $many $Big) * 2 -le 58) { 2 } else { 1 }; $x = 3; Write-Clear $many $x 4 $Big $White $scale; if ($unit) { $x += ((Get-Width $many $Big) + 1) * $scale + 1; if ($x + (Get-Width $unit $Small) -le 63) { Write-Clear $unit $x (4 + 7 * $scale - 5) $Small $Yellow } }
    Fill-Box 3 22 58 1 (255, 255, 255); $p = Get-Plain $e.Title; if (-not (Test-Drawable $p)) { Write-System $e.Title 3 25 59 24 $White } else { $f = if ((Split-Lines $p $Mid 59 4).Count -le 3) { $Mid } else { $Small }; $y = 26; foreach ($l in (Split-Lines $p $f 59 $(if ($f -eq $Mid) { 3 } else { 4 }))) { Write-Text $l 3 $y $f $White; $y += $(if ($f -eq $Mid) { 9 } else { 7 }) } }
    Write-Text (Get-Label $e $now) 3 56 $Small $Yellow
}
# day: today from morning to night, with a line for now
function Show-Day($list, [datetime]$now) {
    Clear-Face (8, 10, 20); Show-Bar $now.ToString('ddd', $Inv).ToUpperInvariant() $(if ($DayFirst) { $now.ToString('d MMM', $Inv) } else { $now.ToString('MMM d', $Inv) }).ToUpperInvariant() $Blue; $start = [Math]::Max(0, [Math]::Min(14, $now.Hour - 2)); $at = { param($t) 9 + ($t - $start) * 5.5 }
    for ($h = 0; $h -lt 10; $h += 2) { $y = [int](& $at ($start + $h)); Fill-Box 13 $y 51 1 (30, 36, 62); $n = if ($Hours24) { [string]($start + $h) } else { $q = ($start + $h) % 12; if (-not $q) { $q = 12 }; "$q$(if ($start + $h -lt 12) { 'A' } else { 'P' })" }; Write-Text $n (12 - (Get-Width $n $Small)) $y $Small (110, 120, 156) }
    $y = [int](& $at $now.TimeOfDay.TotalHours); if ($y -lt 64) { Fill-Box 12 $y 52 1 (255, 80, 70); Fill-Box 11 ($y - 1) 2 3 (255, 80, 70) }
    $n = 0; $last = -99; foreach ($e in $list) { if ($e.All -or $e.At.Date -ne $now.Date) { continue }; $a = [Math]::Max(9.0, (& $at $e.At.TimeOfDay.TotalHours)); $b = [Math]::Min(64.0, (& $at ($e.End - $now.Date).TotalHours)); if ($b -le 9 -or $a -ge 62) { continue }; $a = [int]$a; $tall = [Math]::Max(7, [int]$b - $a); $x = if ($a -lt $last) { 34 } else { 14 }; $c = $Bars[$n++ % 3]; Fill-Round $x $a (64 - $x) $tall (Mix-Color $c (8, 10, 20) 0.55); Fill-Box $x $a 1 $tall $c; Write-Title $e.Title ($x + 3) ($a + 1) (60 - $x) ([Math]::Max(1, [Math]::Floor($tall / 7))) $White; $last = $a + $tall }
}
$script:Text = $null; $script:AskAt = [datetime]::MinValue; $script:Told = @{}
Start-Face {
    $now = Get-Now
    if (-not $script:Text -or [datetime]::UtcNow -ge $script:AskAt) {
        try { $script:Text = Get-Page $Link; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every) }
        catch { if ($script:WebCode -in 401, 403, 404, 410) { throw 'HELP|LINK DOES|NOT WORK|The calendar did not open. Copy the private link again. The guide shows where to find it.' }; if (-not $script:Text) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(60) }
    }
    $list = @(Read-Calendar $script:Text $now $now.AddDays(30)); $list = @($list | Where-Object { -not ($_.All -and $_.At -lt $now.Date) } | Sort-Object { if ($_.All -and $_.At -le $now) { 1 } elseif ($_.At -le $now.AddMinutes(-30)) { 1 } else { 0 } }, { $_.At })
    if ($Before -ne 'none') { foreach ($e in $list) { if ($e.All) { continue }; $m = ($e.At - $now).TotalMinutes; $key = "$($e.Title)|$($e.At.ToString('s'))"; if ($m -le [int]$Before -and $m -gt -2 -and -not $script:Told[$key]) { $script:Told[$key] = $true; Clear-Face $null; Fill-Down 0 0 64 64 (60, 110, 230) (24, 30, 90); Draw-Art ('.w.....w.', 'wwwwwwwww', 'wbbbbbbbw', 'wwwwwwwww', 'wrrwwwwww', 'wrrwwwwww', 'wwwwwwwww') 4 5 @{ w = $White; b = (220, 70, 70); r = (255, 160, 60) } 2; Write-Text (Format-Time $e.At $false) 27 6 $Mid $White; Write-Text $(if ($m -lt 1) { 'NOW' } else { "IN $([Math]::Ceiling($m)) MIN" }) 27 16 $Small $Yellow; Write-Title $e.Title 3 28 59 5 $White; Send-Alert } } }
    if ($Style -eq 'next') { Show-Next $list $now } elseif ($Style -eq 'day') { Show-Day $list $now } else { Show-List $list $now }; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 0.5 }; return [Math]::Max(1, 60 - (Get-Now).Second)
} 'CALENDAR' $Blue "Can't open the calendar right now. Trying again by itself."
