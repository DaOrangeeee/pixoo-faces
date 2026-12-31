# A countdown to your team's next game that turns into the live score, for the Pixoo Faces app. Uses ESPN's free public feeds, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Chosen = Get-Setting 'TEAM' ''; $Sport = $Chosen.Split(':')[0]; if (-not $Sport) { $Sport = 'football/nfl' }; $Title = 'GAME DAY'; $Everyone = ''; $College = $Sport -match 'college'
$Kind = switch ($Sport) { { $_ -match '^football' } { 'football'; break } 'basketball/mens-college-basketball' { 'halves'; break } { $_ -match '^basketball' } { 'basketball'; break } 'baseball/mlb' { 'baseball'; break } default { 'hockey' } }
# take sports.ps1 until POP-UPS
$Team = $Chosen.Split(':')[-1]; $Look = Get-Setting 'STYLE' 'banner'; $TeamColors = @{}; try { $TeamColors = $Json.DeserializeObject([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'colors.json')))[$Sport] } catch { }      # banner or board
if (-not $Chosen) { Show-SetUp 'GAME DAY' (30, 110, 70) 'YOUR TEAM'; Wait-ForHelp 'Choose your team under Set up.' }
$Balls = @{
    football = @('....bbbbbb....', '..bbbbbbbbbb..', '.bbbbwbwbwbbb.', 'bbbbwwwwwwwbbb', '.bbbbwbwbwbbb.', '..bbbbbbbbbb..', '....bbbbbb....')
    basketball = @('...ooodooo...', '.oodoodooodo.', '.ooodododooo.', 'oooodododoooo', 'ddddddddddddd', 'oooodododoooo', '.ooodododooo.', '.oodoodooodo.', '...ooodooo...')
    baseball = @('...wwwww...', '.wrwwwwwrw.', '.wwrwwwrww.', 'wwwrwwwrwww', 'wwwrwwwrwww', 'wwwrwwwrwww', '.wwrwwwrww.', '.wrwwwwwrw.', '...wwwww...')
    hockey = @('..kkkkkkkkk..', 'kkgggggggggkk', 'kkkkkkkkkkkkk', 'kkkkkkkkkkkkk', '.kkkkkkkkkkk.', '..kkkkkkkkk..')
}; $Balls.halves = $Balls.basketball; $BallColors = @{ b = (150, 78, 34); w = $White; o = (236, 120, 40); d = (90, 40, 16); r = (220, 50, 50); k = (34, 36, 46); g = (90, 96, 116) }
function Get-Until($g) {
    # the large number and the word below it
    $t = $g.Utc - (Get-UtcNow); if (-not $g.Known) { $d = [int]($g.Local.Date - (Get-Now).Date).TotalDays; if ($d -le 0) { return 'TODAY', '' }; return [string]$d, $(if ($d -eq 1) { 'DAY' } else { 'DAYS' }) }
    if ($t.TotalSeconds -le 0) { return 'SOON', '' }; if ($t.TotalHours -ge 48) { return [string][int][Math]::Floor($t.TotalDays), 'DAYS' }; if ($t.TotalMinutes -ge 60) { return ('{0}:{1:00}' -f [Math]::Floor($t.TotalHours), $t.Minutes), 'HOURS' }; return ('{0}:{1:00}' -f [Math]::Floor($t.TotalMinutes), $t.Seconds), 'MINUTES'
}
function Get-When($g) { $d = [int]($g.Local.Date - (Get-Now).Date).TotalDays; $day = if ($d -eq 0) { 'TODAY' } elseif ($d -eq 1) { 'TOMORROW' } elseif ($d -le 6) { $g.Local.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $g.Local }; return "$day $(if ($g.Known) { Format-Time $g.Local $false } else { 'TBA' })" }
function Write-Side($s, $x, $y, $w, $c) { $r = Get-Rank $s.Id; $f = if ((Get-Width $s.Abbr $Big) -le $w) { $Big } elseif ((Get-Width $s.Abbr $Mid) -le $w) { $Mid } else { $Small }; $n = Limit-Text $s.Abbr $f $w; Write-Clear $n ($x + [int][Math]::Floor(($w - (Get-Width $n $f)) / 2)) $y $f $White; if ($r) { $r = "#$r"; Write-Clear $r ($x + [int][Math]::Floor(($w - (Get-Width $r $Small)) / 2)) ($y + 9) $Small $RankColor } }
function Show-Next($g) {
    $us, $them = Get-Sides $g; $a = $us.Color; $b = $them.Color; if ([Math]::Abs($a[0] - $b[0]) + [Math]::Abs($a[1] - $b[1]) + [Math]::Abs($a[2] - $b[2]) -lt 90) { $b = Mix-Color $b (0, 0, 0) 0.5 }; $n, $unit = Get-Until $g; $when = Get-When $g; $mark = if ($us.Away -and -not $g.Neutral) { '@' } else { 'VS' }; Clear-Face $null
    if ($Look -eq 'board') {
        Fill-Box 0 0 64 64 (18, 20, 24); Fill-Box 1 1 62 62 (70, 76, 88); Fill-Box 2 2 60 60 (10, 12, 14); Fill-Box 3 3 29 12 (Mix-Color $a (0, 0, 0) 0.35); Fill-Box 33 3 28 12 (Mix-Color $b (0, 0, 0) 0.35); $n1 = $us.Abbr; $n2 = $them.Abbr; $k = 3; foreach ($t in $n1, $n2) { $f = if ((Get-Width $t $Mid) -le 26) { $Mid } else { $Small }; $t = Limit-Text $t $f 27; Write-Text $t ($k + [int][Math]::Floor((29 - (Get-Width $t $f)) / 2)) $(if ($f -eq $Mid) { 6 } else { 7 }) $f $White; $k = 33 }
        $s = if (((Get-Width $n $Big) + 1) * 2 -le 58) { 2 } else { 1 }; $led = 255, 70, 50; Fill-Box 4 18 56 20 (28, 8, 8); Write-Text $n (Get-Middle $n $Big $s) $(if ($s -eq 2) { 21 } else { 25 }) $Big $led $s; if ($unit) { Write-Middle $unit 41 $Small $Yellow }; Write-Middle $when 50 $Small $White; $r = $script:Mine.Record; if ($r) { Write-Middle "$($us.Abbr) $r" 57 $Small $Gray }; return
    }
    # two halves in the teams' colours, cut across
    for ($y = 0; $y -lt 64; $y++) { $cut = [int](40 - $y * 0.28); $k = 0.12 + 0.5 * $y / 64; Fill-Box 0 $y $cut 1 (Mix-Color $a (0, 0, 0) $k); Fill-Box $cut $y (64 - $cut) 1 (Mix-Color $b (0, 0, 0) $k); Fill-Box $cut $y 1 1 $White }
    Write-Side $us 1 3 29; Write-Side $them 37 3 26; Fill-Shade 0 21 64 43 (6, 8, 16) 0.6; $s = if (((Get-Width $n $Big) + 1) * 2 -2 -le 62) { 2 } else { 1 }; Write-Clear $n (Get-Middle $n $Big $s) $(if ($s -eq 2) { 24 } else { 27 }) $Big $White $s; if ($unit) { Write-Clear $unit (Get-Middle $unit $Small) 41 $Small $Yellow }
    Write-Clear $when (Get-Middle $when $Small) 56 $Small $White; $ball = $Balls[$Kind]; if ($unit) { Draw-Art $ball 2 (48 - [Math]::Floor($ball.Count / 2) - 3) $BallColors }; Write-Clear $mark (61 - (Get-Width $mark $Small)) 47 $Small $Gray
}
$script:Games = @(); $script:AskAt = [datetime]::MinValue; $script:Told = $false
Start-Face {
    $now = [datetime]::UtcNow
    if (-not $script:Games.Count -or $now -ge $script:AskAt) { try { Update-Ranks; $script:Games = @(Get-Schedule); $script:AskAt = $now.AddSeconds($Idle) } catch { if ("$_" -eq 'NOTEAM') { throw 'HELP|TEAM|NOT FOUND|This team was not found. Choose it again under Set up.' }; if (-not $script:Games.Count) { throw }; $script:AskAt = $now.AddSeconds(60) } }
    $live = $false; for ($i = 0; $i -lt $script:Games.Count; $i++) { if (Test-Near $script:Games[$i]) { $live = $true; try { $new = Read-Game (Get-Feed "$Feed/scoreboard/$($script:Games[$i].Id)"); if ($new) { $script:Games[$i] = $new } } catch { } } }
    # the live game, else a result for six hours, else the next game
    $on = @($script:Games | Where-Object { $_.State -eq 'in' })[0]; $ahead = @($script:Games | Where-Object { $_.State -eq 'pre' -and $Dead -notcontains $_.Status -and ($_.Utc -gt $now.AddHours(-6)) })[0]; $done = @($script:Games | Where-Object { $_.Done })[-1]; $wait = 60
    $pick = if ($on) { $on } elseif ($done -and $done.Utc -gt $now.AddHours(-9)) { $done } else { $null }
    if ($pick) { if ($Look -eq 'board') { Show-Stadium $pick 0 1 } else { Show-Colors $pick 0 1 }; $wait = if ($on) { $LiveTeam } else { 120 } }
    elseif ($ahead) { Show-Next $ahead; $left = ($ahead.Utc - $now).TotalSeconds; $wait = if ($left -lt 3600 -and $ahead.Known) { if ($left -le 0) { $LiveTeam } elseif ($left -lt 60) { 1 } else { [Math]::Min(15, $left - 59) } } else { 60 - [datetime]::Now.Second } }
    elseif ($done) { if ($Look -eq 'board') { Show-Stadium $done 0 1 } else { Show-Colors $done 0 1 }; $wait = 600 }
    else { Show-Notice $Title $BarColors[$Kind] ('NO GAMES', 'SET YET'); $wait = 600 }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return [Math]::Max(1, $wait)
} 'GAME DAY' (30, 110, 70) "Can't get the schedule right now. Trying again by itself."
