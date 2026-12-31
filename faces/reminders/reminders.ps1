# Up to three reminders, for the Pixoo Faces app. Nothing leaves this PC. With "Run in background" on, they pop up over any face.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'card'        # card, note or list
$PopUps = (Get-Setting 'POPUPS' '1') -eq '1'
$Red2 = 230, 70, 70; $Icons = [ordered]@{
    'trash|garbage|bin|recycl'       = @('....ggg....', '.ggggggggg.', 'ggggggggggg', '...........', '.ddddddddd.', '.dgdgdgdgd.', '.dgdgdgdgd.', '.dgdgdgdgd.', '.dgdgdgdgd.', '.dgdgdgdgd.', '..ddddddd..')
    'plant|water|flower|garden'      = @('...........', '..nn...nn..', '.nnnn.nnnn.', '..nnnnnnn..', '....nnn....', '.....n.....', '.....n.....', '..rrrrrrr..', '..rrrrrrr..', '...rrrrr...', '...rrrrr...')
    'pill|medic|meds|vitamin|tablet' = @('.......rrr.', '......rrrrr', '.....rrrrrr', '....rrrrrr.', '...wrrrrr..', '..wwwrrr...', '.wwwwwr....', 'wwwwwww....', 'wwwwww.....', '.wwww......', '...........')
    'dog|cat|pet|walk|feed'          = @('...bb.bb...', '..bbb.bbb..', '..bbb.bbb..', 'bb.b...b.bb', 'bbb.....bbb', '.b..bbb..b.', '...bbbbb...', '..bbbbbbb..', '..bbbbbbb..', '...bb.bb...', '...........')
    'bill|rent|pay|money'            = @('...........', 'nnnnnnnnnnn', 'nmmmmnmmmmn', 'nmmnnnnnmmn', 'nmmnmnmmmmn', 'nmmnnnnnmmn', 'nmmmmnmnmmn', 'nmmnnnnnmmn', 'nmmmmnmmmmn', 'nnnnnnnnnnn', '...........')
    'call|phone|ring'                = @('.sss.......', 'ssss.......', 'ssss.......', '.sss.......', '..ss.......', '..sss......', '...sss.....', '....ssss.ss', '.....ssssss', '......sssss', '........ss.')
    'gym|run|train|work ?out'        = @('...........', '...........', '.g.......g.', 'gg.......gg', 'gg.......gg', 'ggwwwwwwwgg', 'gg.......gg', 'gg.......gg', '.g.......g.', '...........', '...........')
    '.'                              = @('.....y.....', '....yyy....', '...yyyyy...', '..yyyyyyy..', '..yyyyyyy..', '..yyyyyyy..', '..yyyyyyy..', '.yyyyyyyyy.', 'yyyyyyyyyyy', '...........', '....ooo....')
}
$IconColors = @{ g = (170, 180, 200); d = (90, 104, 132); n = (80, 200, 100); r = $Red2; w = $White; b = (214, 160, 104); m = (30, 96, 54); s = (110, 200, 255); y = $Yellow; o = (230, 150, 40) }
$Backs = @((34, 58, 130), (12, 18, 46)), @((110, 40, 110), (36, 12, 46)), @((20, 96, 90), (6, 30, 36))
$script:Wrong = $null; $All = @(foreach ($i in 1..3) {
    $t = Get-Setting "TEXT$i" ''; if (-not $t) { continue }
    $at = [datetime]::MinValue; $typed = Get-Setting "TIME$i" '7:00 PM'; $ok = [datetime]::TryParse($typed, [Globalization.CultureInfo]::CurrentCulture, 'NoCurrentDateDefault', [ref]$at) -or [datetime]::TryParse($typed, $Inv, 'NoCurrentDateDefault', [ref]$at); if ($typed -match '^\d{1,2}$' -and [int]$typed -lt 24) { $at = [datetime]::MinValue.AddHours([int]$typed); $ok = $true }
    if (-not $ok) { $script:Wrong = $typed }
    @{ Text = (Get-Plain $t); Days = (Get-Setting "DAYS$i" 'every'); At = $at.TimeOfDay; Back = $Backs[$i - 1]; Icon = @($Icons.Keys | Where-Object { $t -match $_ })[0] }
})
if ($script:Wrong) { Show-Notice 'REMINDERS' $Backs[0][0] ('TIME NOT', 'UNDERSTOOD'); Wait-ForHelp "The time '$($script:Wrong)' was not understood. Try 7:00 PM." }
if (-not $All.Count) { Show-SetUp 'REMINDERS' $Backs[0][0] 'A REMINDER'; Wait-ForHelp 'Type your first reminder under Set up, like Take out the trash.' }
function Test-Day([datetime]$d, [string]$days) { switch ($days) { 'every' { $true } 'weekdays' { [int]$d.DayOfWeek -in 1..5 } 'weekends' { [int]$d.DayOfWeek -in 0, 6 } 'first' { $d.Day -eq 1 } 'fifteenth' { $d.Day -eq 15 } default { [int]$d.DayOfWeek -eq [int]$days } } }
function Get-Next($r, [datetime]$from) { for ($i = 0; $i -le 32; $i++) { $d = $from.Date.AddDays($i); if ((Test-Day $d $r.Days) -and $d + $r.At -gt $from) { return $d + $r.At } }; return $from.AddYears(1) }
function Show-One($r, [datetime]$when, [bool]$due) {
    $now = Get-Now; Clear-Face $null; if ($due) { Fill-Down 0 0 64 64 (220, 90, 40) (110, 20, 50) } else { Fill-Down 0 0 64 64 $r.Back[0] $r.Back[1] }
    Fill-Disc 32 14 13 (0, 0, 0) 0.25; Draw-Art $Icons[$r.Icon] 21 3 $IconColors 2
    $f = if ((Split-Lines $r.Text $Mid 60 3).Count -le 2) { $Mid } else { $Small }; $lines = Split-Lines $r.Text $f 60 2; $step = if ($f -eq $Mid) { 9 } else { 7 }; $y = 38 - [Math]::Floor($lines.Count * $step / 2); foreach ($l in $lines) { Write-Clear $l (Get-Middle $l $f) ($y + 1) $f $White; $y += $step }
    $d = ($when.Date - $now.Date).TotalDays; $day = if ($due) { 'NOW' } elseif ($d -eq 0) { if ($when.Hour -ge 17) { 'TONIGHT' } else { 'TODAY' } } elseif ($d -eq 1) { 'TOMORROW' } elseif ($d -le 6) { $when.ToString('dddd', $Inv).ToUpperInvariant() } else { Format-Day $when }
    if ($due) { Write-Best 'NOW' 50 $Yellow } else { $t = Format-Time $when $true; $one = "$day $t"; if ((Get-Width $one $Small) -le 62) { Write-Clear $one (Get-Middle $one $Small) 54 $Small $Yellow } else { Write-Clear $day (Get-Middle $day $Small) 50 $Small $Yellow; Write-Clear $t (Get-Middle $t $Small) 57 $Small $Yellow } }
}
function Get-DayWord([datetime]$when) { $d = ($when.Date - (Get-Now).Date).TotalDays; if ($d -eq 0) { if ($when.Hour -ge 17) { return 'TONIGHT' }; return 'TODAY' }; if ($d -eq 1) { return 'TOMORROW' }; if ($d -le 6) { return $when.ToString('dddd', $Inv).ToUpperInvariant() }; return Format-Day $when }
# note: a yellow sticky note on a board
function Show-Note($r, [datetime]$when, [bool]$due) {
    Clear-Face (150, 100, 62); for ($n = 0; $n -lt 90; $n++) { Set-Dot (($n * 37 + 11) % 64) (($n * 23 + 5) % 64) $(if ($n % 2) { 176, 124, 80 } else { 122, 78, 46 }) }; Fill-Shade 7 8 54 54 (0, 0, 0) 0.35; $paper = if ($due) { 255, 150, 130 } else { 255, 232, 110 }; Fill-Down 5 5 54 54 $paper (Mix-Color $paper (255, 170, 60) 0.3); for ($k = 0; $k -lt 7; $k++) { Fill-Box (52 + $k) (58 - $k) (7 - $k) 1 (Mix-Color $paper (120, 80, 20) 0.45) }
    Fill-Disc 32 5 2.6 (210, 40, 50); Set-Dot 31 4 (255, 170, 170); $ink = 70, 44, 20; $f = if ((Split-Lines $r.Text $Mid 48 4).Count -le 3) { $Mid } else { $Small }; $lines = Split-Lines $r.Text $f 48 $(if ($f -eq $Mid) { 3 } else { 4 }); $step = if ($f -eq $Mid) { 9 } else { 7 }; $y = 27 - [Math]::Floor($lines.Count * $step / 2); foreach ($l in $lines) { Write-Text $l 8 $y $f $ink; $y += $step }
    $a = if ($due) { 'NOW' } else { Get-DayWord $when }; Write-Text $a 8 44 $Small (190, 40, 40); Write-Text (Format-Time $when $true) 8 51 $Small (190, 40, 40)
}
# list: all reminders below each other
function Show-Reminders {
    Clear-Face (12, 16, 34); Show-Bar 'REMINDERS' '' $Backs[0][0]; $now = Get-Now; $y = 10; $all2 = @($All | ForEach-Object { $b = Get-Next $_ $now.AddMinutes(-30); @{ R = $_; At = $b; Due = ($b -le $now) } } | Sort-Object { $_.At })
    foreach ($x in $all2) { $c = if ($x.Due) { 255, 120, 80 } else { (90, 170, 255), (240, 120, 230), (90, 230, 190) | Select-Object -Index ([array]::IndexOf($all2, $x)) }; $c = @($c)[0..2]; Fill-Box 0 $y 2 16 $c; Draw-Art $Icons[$x.R.Icon] 4 ($y + 2) $IconColors 1; Write-Text (Limit-Name $x.R.Text $Small 46) 17 ($y + 2) $Small $White; $d = if ($x.Due) { 'NOW' } else { (Get-DayWord $x.At) -replace '^(\w{3})\w*DAY$', '$1' -replace 'TOMORROW', 'TMRW' -replace 'TONIGHT', 'TODAY' }; Write-Text "$d $(Format-Time $x.At $false)" 17 ($y + 9) $Small $c; $y += 18 }
}
$script:Last = Get-Now
Start-Face {
    $now = Get-Now
    foreach ($r in $All) { $due = Get-Next $r $script:Last; if ($due -le $now -and $PopUps) { Show-One $r $due $true; Send-Alert } }; $script:Last = $now
    # what is due stays up for half an hour, else the next one shows
    $pick = $null; foreach ($r in $All) { $b = Get-Next $r $now.AddMinutes(-30); if ($b -le $now) { $pick = @($r, $b, $true) } }
    if (-not $pick) { foreach ($r in $All) { $n = Get-Next $r $now; if (-not $pick -or $n -lt $pick[1]) { $pick = @($r, $n, $false) } } }
    if ($Style -eq 'list') { Show-Reminders } elseif ($Style -eq 'note') { Show-Note $pick[0] $pick[1] $pick[2] } else { Show-One $pick[0] $pick[1] $pick[2] }; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 0.5 }; return [Math]::Max(1, 60 - (Get-Now).Second)
} 'REMINDERS' $Backs[0][0] "Can't draw the reminders right now."
