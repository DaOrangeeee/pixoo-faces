# How much of the day, week, month and year is over, for the Pixoo Faces app. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'bars'; $Monday = (Get-Setting 'WEEK' 'monday') -eq 'monday'       # bars, dots or battery
function Get-Shares([datetime]$n) {
    $d = $n.TimeOfDay.TotalDays; $w = if ($Monday) { ([int]$n.DayOfWeek + 6) % 7 } else { [int]$n.DayOfWeek }; $long = [datetime]::DaysInMonth($n.Year, $n.Month); $year = if ([datetime]::IsLeapYear($n.Year)) { 366 } else { 365 }
    return @(@('TODAY', $d, @(255, 200, 70)), @('WEEK', (($w + $d) / 7), @(110, 230, 140)), @($n.ToString('MMM', $Inv).ToUpperInvariant(), (($n.Day - 1 + $d) / $long), @(90, 190, 255)), @([string]$n.Year, (($n.DayOfYear - 1 + $d) / $year), @(230, 110, 255)))
}
Start-Face {
    $n = Get-Now; $all = Get-Shares $n; Clear-Face $null; Fill-Down 0 0 64 64 (14, 14, 36) (6, 6, 16)
    if ($Style -eq 'dots') {
        # one dot for every day of the year
        $year = if ([datetime]::IsLeapYear($n.Year)) { 366 } else { 365 }; Write-Text ([string]$n.Year) 2 2 $Mid $White; $t = "$([Math]::Floor($all[3][1] * 100))%"; Write-Right $t 61 2 $Mid $all[3][2]
        for ($i = 0; $i -lt $year; $i++) { $x = 2 + ($i % 30) * 2; $y = 13 + [Math]::Floor($i / 30) * 3; $m = $n.Date.AddDays($i + 1 - $n.DayOfYear).Month; $c = if ($i + 1 -eq $n.DayOfYear) { $White } elseif ($i + 1 -lt $n.DayOfYear) { if ($m % 2) { 230, 110, 255 } else { 130, 130, 255 } } else { 44, 44, 70 }; Fill-Box $x $y 1 2 $c }
        $left = $year - $n.DayOfYear; $t = if ($left) { "$left DAY$(if ($left -ne 1) { 'S' }) LEFT" } else { 'LAST DAY' }; Write-Middle $t 56 $Small $Yellow
    } elseif ($Style -eq 'battery') {
        # the day as a battery that runs down
        $left = 1 - $all[0][1]; $c = if ($left -gt 0.5) { 90, 230, 120 } elseif ($left -gt 0.2) { 255, 200, 60 } else { 255, 80, 70 }; Write-Middle 'TODAY' 3 $Small $Gray; Fill-Round 6 14 48 26 (210, 216, 236); Fill-Box 54 21 4 12 (210, 216, 236); Fill-Box 8 16 44 22 (18, 18, 38); $w = [int][Math]::Round(42 * $left); if ($w) { Fill-Down 9 17 $w 20 (Mix-Color $c (255, 255, 255) 0.35) (Mix-Color $c (0, 0, 0) 0.2) }; $t = "$([int]($left * 100))%"; Write-Clear $t (30 - [int]((Get-Width $t $Mid) / 2)) 24 $Mid $White; $h = (New-Object timespan 24, 0, 0) - $n.TimeOfDay; $t = "$($h.Hours + 24 * $h.Days)H $($h.Minutes)M LEFT"; Write-Middle $t 46 $Small $White; Write-Middle $n.ToString('dddd', $Inv).ToUpperInvariant() 55 $Small $c
    } else {
        $y = 2; foreach ($a in $all) { Write-Text $a[0] 2 $y $Small $a[2]; Write-Right "$([Math]::Floor($a[1] * 100))%" 61 $y $Small $White; Fill-Round 2 ($y + 7) 60 5 (34, 34, 58); $w = [int][Math]::Round(60 * $a[1]); if ($w -ge 2) { Fill-Round 2 ($y + 7) $w 5 $a[2]; Fill-Box 3 ($y + 7) ($w - 2) 1 (Mix-Color $a[2] (255, 255, 255) 0.5) }; $y += 16 }
    }
    Save-Face $env:FACE_OUTPUT; return [Math]::Max(1, 60 - $n.Second)
} 'TIME FLIES' (90, 60, 190) "Can't draw the time right now."
