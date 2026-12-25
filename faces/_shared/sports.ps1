# Shared by the seven sports faces: scores and schedules from ESPN's free public feeds. Needs base.ps1.
# Before it: $Sport (the feed's path), $Title, $Kind ('football', 'basketball', 'halves', 'baseball', 'hockey'),
# $Everyone (what the feed needs to list every college game) and $College.

# ---------------- SETTINGS, chosen in the app ----------------
$Team = Get-Setting 'TEAM' 'all'            # 'all' or a team's number in the feed
$PopUp = Get-Setting 'POPUPS' 'finals'      # 'finals', 'scores' or 'none'
$Style = Get-Setting 'STYLE' 'list'         # 'list', or one game at a time: 'colors', 'stadium' or 'field'
$OneByOne = $Style -in 'colors', 'stadium', 'field'; $PerPage = if ($OneByOne) { 1 } else { 3 }

$Feed = "https://site.api.espn.com/apis/site/v2/sports/$Sport"; $Idle = 600; $LiveTeam = 30; $LiveAll = 45; $PageTime = 8; $PopGap = 12; $Retry = 60
if ($TestWeb) { $Feed = "$TestWeb/$Sport"; $Idle = 2; $LiveTeam = 1; $LiveAll = 1; $PageTime = 1; $PopGap = 1; $Retry = 1 }
$Eastern = [TimeZoneInfo]::FindSystemTimeZoneById('Eastern Standard Time')      # the feed sorts games into American days
$Gold = 255, 205, 80; $SkyBlue = 120, 190, 255; $Red = 215, 35, 45; $GreenBox = 20, 135, 60; $Rule = 44, 50, 72; $RankColor = 255, 170, 60
$Dead = 'STATUS_CANCELED', 'STATUS_POSTPONED', 'STATUS_FORFEIT', 'STATUS_ABANDONED'
$TeamColors = @{}; try { $TeamColors = $Json.DeserializeObject([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'colors.json'))) } catch { }

# ---------------- READING THE FEED ----------------
function Read-Color([string]$hex) { if ($hex -notmatch '^[0-9A-Fa-f]{6}$') { return $null }; return , @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($hex.Substring($_, 2), 16) }) }
function Get-TeamColor([string]$id, [string]$main, [string]$other) {
    # the team's colour, or its second one when the first is nearly black
    $pair = ([string]$TeamColors[$id]).Split(' '); if (-not $main) { $main = $pair[0] }; if (-not $other -and $pair.Length -gt 1) { $other = $pair[1] }
    $a = Read-Color $main; $b = Read-Color $other
    if ($a -and (Get-Light $a) -ge 28) { return , $a }; if ($b -and (Get-Light $b) -ge 28) { return , $b }; return , @(70, 80, 110)
}
function Read-Side($c) {
    $s = $c.score; if ($s -is [Collections.IDictionary]) { $s = $s.displayValue }
    $rank = 0; if ($College -and $c.curatedRank -and [int]$c.curatedRank.current -le 25) { $rank = [int]$c.curatedRank.current }
    $t = $c.team; $abbr = [string]$t.abbreviation; $name = [string]$t.shortDisplayName; if (-not $name) { $name = [string]$t.location }; if (-not $name) { $name = [string]$t.displayName }; if (-not $abbr) { $abbr = $name }
    if ($name -eq 'TBD' -or -not $name) { $name = 'TBD'; $abbr = 'TBD' }
    return @{ Id = [string]$t.id; Abbr = (Get-Plain $abbr); Name = (Get-Plain $name); Score = [string]$s; Rank = $rank; Color = (Get-TeamColor $t.id $t.color $t.alternateColor); Away = ($c.homeAway -eq 'away') }
}
function Read-Game($e) {
    $c = @($e.competitions)[0]; if (-not $c -or @($c.competitors).Count -lt 2) { return $null }
    $st = $c.status; if (-not $st) { $st = $e.status }; if (-not $st) { return $null }
    $one = @($c.competitors | Where-Object { $_.homeAway -eq 'away' })[0]; $two = @($c.competitors | Where-Object { $_.homeAway -ne 'away' })[0]
    if (-not $one -or -not $two) { $one, $two = $c.competitors }
    $utc = [datetime]::Parse([string]$e.date, $Inv, ([Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal))
    $known = $e.timeValid -ne $false -and $c.timeValid -ne $false -and [string]$st.type.shortDetail -notmatch '^TB[AD]$'
    # a game without a set time carries midnight in the east: keep the American day
    $local = if ($known) { $utc.ToLocalTime() } else { [TimeZoneInfo]::ConvertTimeFromUtc($utc, $Eastern) }
    return @{ Id = [string]$e.id; Utc = $utc; Local = $local; Known = $known; State = [string]$st.type.state; Done = [bool]$st.type.completed; Status = [string]$st.type.name
        Detail = [string]$st.type.shortDetail; Period = [int]$st.period; Clock = [string]$st.displayClock; Neutral = [bool]$c.neutralSite; First = (Read-Side $one); Second = (Read-Side $two) }
}
function Read-Games($events) { foreach ($e in @($events)) { if ($e) { $g = $null; try { $g = Read-Game $e } catch { }; if ($g) { $g } } } }     # one odd entry must not hide the rest
function Get-State($g) {
    # one or two short words: how the game stands
    if ($Dead -contains $g.Status) { return @($(switch ($g.Status) { 'STATUS_POSTPONED' { 'PPD' } 'STATUS_FORFEIT' { 'FORF' } default { 'CANC' } }), '') }
    $n = $g.Period; $normal = switch ($Kind) { 'halves' { 2 } 'baseball' { 9 } 'hockey' { 3 } default { 4 } }
    $over = if ($n -le $normal) { '' } elseif ($Kind -eq 'baseball') { [string]$n } elseif ($Kind -eq 'hockey' -and $g.Detail -match 'SO|Shootout') { 'SO' } elseif ($n -eq $normal + 1) { 'OT' } else { "$($n - $normal)OT" }
    if ($g.State -eq 'post') { return @('FINAL', $over) }
    if ($g.State -ne 'in') { return @($(if ($g.Known) { Format-Time $g.Local $false } else { 'TBA' }), '') }
    if ($g.Status -match 'DELAY') { return @('DELAY', '') }
    if ($Kind -eq 'baseball') { if ($g.Detail -match '^(Top|Bot|Mid|End)\w*\s+(\d+)') { return @($Matches[1].ToUpperInvariant(), $Matches[2]) }; return @('LIVE', '') }
    if ($g.Status -match 'HALFTIME') { return @('HALF', '') }
    $p = if ($over) { $over } else { ('1ST', '2ND', '3RD', '4TH')[[Math]::Max(1, [Math]::Min(4, $n)) - 1] }
    if ($g.Status -match 'END_PERIOD|END_OF') { return @('END', $p) }
    return @($p, $(if ($g.Clock -eq '0:00' -or $g.Clock -eq '0.0' -or $p -eq 'SO') { '' } else { $g.Clock }))
}
function Test-Near($g) {
    # being played, or about to be, or should have ended by now but nobody said so
    if ($g.Done -or $Dead -contains $g.Status -or $g.State -eq 'post') { return $false }
    if ($g.State -eq 'in') { return $true }
    $now = [datetime]::UtcNow; return ($g.Known -and $g.Utc -lt $now.AddMinutes(2) -and $g.Utc -gt $now.AddHours(-6))
}
function Get-Wait($games, [int]$live) {
    # seconds until the next look: often during a game, right at the start of the next one, else now and then
    $wait = $Idle
    foreach ($g in $games) { if (Test-Near $g) { return $live }; $s = ($g.Utc - [datetime]::UtcNow).TotalSeconds; if ($g.State -eq 'pre' -and $g.Known -and $s -gt 0) { $wait = [Math]::Min($wait, [Math]::Max($live, $s)) } }
    return $wait
}

# ---------------- ONE TEAM ----------------
$script:Ranks = @{}; $script:RanksAt = [datetime]::MinValue
function Update-Ranks {
    if (-not $College -or [datetime]::UtcNow -lt $script:RanksAt) { return }
    try {
        $all = @((Get-Feed "$Feed/rankings").rankings); $poll = $null
        foreach ($type in 'cfp', 'ap', 'usa') { if (-not $poll) { $poll = @($all | Where-Object { $_ -and $_.type -eq $type -and @($_.ranks).Count })[0] } }
        $new = @{}; if ($poll) { foreach ($r in $poll.ranks) { if ([int]$r.current -ge 1 -and [int]$r.current -le 25) { $new[[string]$r.team.id] = [int]$r.current } } }
        $script:Ranks = $new; $script:RanksAt = [datetime]::UtcNow.AddHours(1)
    } catch { }          # keep the last poll that did arrive
}
$script:Extra = @(); $script:ExtraAt = [datetime]::MinValue; $script:ExtraFor = ''
function Get-Schedule {
    # the season's games, with last season's or the playoffs' when the feed's normal answer lacks them
    try { $a = Get-Feed "$Feed/teams/$Team/schedule" } catch { if ($script:WebCode -eq 404 -or $script:WebBody -match 'request for team') { throw 'NOTEAM' }; throw }
    $games = @(Read-Games $a.events); $done = @($games | Where-Object { $_.Done }).Count; $ahead = @($games | Where-Object { $_.State -eq 'pre' }).Count
    $year = [int]$a.season.year; $for = "$year $($done -gt 0) $($ahead -gt 2)"
    if (($done -eq 0 -or $ahead -lt 3) -and $year -and ([datetime]::UtcNow -gt $script:ExtraAt -or $for -ne $script:ExtraFor)) {
        $more = @()
        foreach ($part in 3, 2) {       # 3 is after the regular season, 2 the regular season
            if ($part -eq 2 -and ($done -or @($more | Where-Object { $_.Done }).Count)) { break }
            try { $more += @(Read-Games (Get-Feed "$Feed/teams/$Team/schedule?season=$year&seasontype=$part").events) } catch { if ($script:WebCode -eq 0) { throw } }
        }
        $script:Extra = $more; $script:ExtraAt = [datetime]::UtcNow.AddHours(3); $script:ExtraFor = $for
    }
    $have = @{}; foreach ($g in @($script:Extra) + $games) { if ($g) { $have[$g.Id] = $g } }
    $script:Mine = @{ Abbr = (Get-Plain ([string]$a.team.abbreviation)); Name = (Get-Plain ([string]$a.team.displayName)); Record = ([string]$a.team.recordSummary -replace ',.*$', ''); Color = (Get-TeamColor $Team $a.team.color '') }
    return @($have.Values | Sort-Object { $_.Utc })
}
function Get-Sides($g) { if ($g.First.Id -eq $Team) { return $g.First, $g.Second }; return $g.Second, $g.First }
function Get-Rank([string]$id) { if ($script:Ranks.ContainsKey($id)) { return [string]$script:Ranks[$id] }; return '' }
function Write-TeamLine([string]$name, [string]$rank, $y, $room, $c) {
    # rank then name, in the largest letters that leave the score clear
    if ($rank -and (Get-Width $rank $Small) + 2 + (Get-Width $name $Small) -gt $room) { $rank = '' }
    $x = 1; if ($rank) { Write-Text $rank 1 ($y + 1) $Small $RankColor; $x += (Get-Width $rank $Small) + 2 }
    $left = $room - $x + 1
    if ((Get-Width $name $Big) -le $left) { Write-Text $name $x $y $Big $c } elseif ((Get-Width $name $Mid) -le $left) { Write-Text $name $x $y $Mid $c } else { Write-Text (Limit-Text $name $Small $left) $x ($y + 1) $Small $c }
}
function Write-Beside([string]$text, $y, $c) { Write-Text $text (53 - [Math]::Floor((Get-Width $text $Small) / 2)) $y $Small $c }
function Show-Team($games) {
    Clear-Face $null
    $now = [datetime]::UtcNow; $bar = $script:Mine.Color; $ink = if ((Get-Light $bar) -gt 140) { @(10, 10, 20) } else { $White }; $ours = Get-Bright $bar 150
    $live = @($games | Where-Object { $_.State -eq 'in' })[0]; $last = @($games | Where-Object { $_.Done -and $Dead -notcontains $_.Status })[-1]
    $next = @($games | Where-Object { $_.State -eq 'pre' -and $Dead -notcontains $_.Status -and $_.Utc -gt $now.AddHours(-12) } | Select-Object -First 3)
    # top bar: rank, name and record
    Fill-Box 0 0 64 9 $bar
    $rank = Get-Rank $Team; $x = 2; if ($rank) { Write-Text $rank $x 2 $Small $ink; $x += (Get-Width $rank $Small) + 3 }
    $rec = $script:Mine.Record; $f = if ((Get-Width $rec $Big) + (Get-Width $script:Mine.Abbr $Big) + $x + 4 -le 63) { $Big } else { $Small }
    Write-Text $script:Mine.Abbr $x 1 $(if ((Get-Width $script:Mine.Abbr $Big) + (Get-Width $rec $f) + $x + 3 -le 63) { $Big } else { $Mid }) $ink; Write-Right $rec 62 $(if ($f -eq $Big) { 1 } else { 2 }) $f $ink

    # the game being played, or the last one
    $g = if ($live) { $live } else { $last }
    if ($g) {
        $us, $them = Get-Sides $g
        Write-TeamLine $us.Abbr (Get-Rank $Team) 12 (39 - (Get-Width $us.Score $Big)) $ours; Write-TeamLine $them.Abbr (Get-Rank $them.Id) 21 (39 - (Get-Width $them.Score $Big)) $White
        Write-Right $us.Score 41 12 $Big $ours; Write-Right $them.Score 41 21 $Big $White
        if ($live) { $w = Get-State $g; Fill-Box 43 11 21 9 $Red; Write-Beside $w[0] 13 $White; if ($w[1]) { Write-Beside $w[1] 22 $Gold } else { Write-Beside 'LIVE' 22 $Gold } }
        else {
            $a = 0; $b = 0; [void][int]::TryParse($us.Score, [ref]$a); [void][int]::TryParse($them.Score, [ref]$b)
            $w, $c = if ($a -gt $b) { 'W', $GreenBox } elseif ($a -lt $b) { 'L', $Red } else { 'T', @(90, 96, 120) }
            Fill-Box 49 11 9 9 $c; Write-Text $w 51 12 $Big $White; Write-Beside (Format-Day $g.Local) 22 $SkyBlue
        }
    } else { Write-Middle 'NO RESULT' 14 $Small $White; Write-Middle 'YET' 21 $Small $Muted }
    Fill-Box 0 30 64 1 $Rule
    if (-not $next.Count) { Write-Middle 'NO GAMES' 41 $Mid $White; Write-Middle 'SET YET' 52 $Small $Muted; Save-Face $env:FACE_OUTPUT; return }

    # the next game, large
    $n = $next[0]; $us, $them = Get-Sides $n; $day = $n.Local.ToString('ddd', $Inv).ToUpperInvariant() + ' ' + (Format-Day $n.Local); $time = if ($n.Known) { Format-Time $n.Local $true } else { 'TBA' }
    if ((Get-Width $day $Small) + (Get-Width $time $Small) -gt 59 -and $n.Known) { $time = Format-Time $n.Local $false }
    Write-Text $day 1 33 $Small $SkyBlue; Write-Right $time 62 33 $Small $Gold
    $away = $us.Away -and -not $n.Neutral; $rank = Get-Rank $them.Id; $rankRoom = if ($rank) { (Get-Width $rank $Small) + 2 } else { 0 }
    $before = if ($away) { '@' } else { 'VS' }
    foreach ($p in @($before, $them.Name, $Big), @('', $them.Name, $Big), @($before, $them.Name, $Mid), @('', $them.Name, $Mid), @($before, $them.Abbr, $Big), @('', $them.Abbr, $Mid)) {
        if (-not $p[0] -and $away -and $p[1] -ne $them.Abbr) { continue }         # never drop the @
        $room = if ($p[0]) { (Get-Width $p[0] $p[2]) + 3 } else { 0 }
        if (1 + $room + $rankRoom + (Get-Width $p[1] $p[2]) -le 63) { break }
    }
    if ($p[0]) { Write-Text $p[0] 1 40 $p[2] $Muted }; if ($rank) { Write-Text $rank (1 + $room) 41 $Small $RankColor }
    Write-Text $p[1] (1 + $room + $rankRoom) 40 $p[2] $White
    Fill-Box 0 49 64 1 $Rule

    # the two after that: date, opponent, time
    $y = 52
    foreach ($m in @($next | Select-Object -Skip 1)) {
        $us, $them = Get-Sides $m; $date = Format-Day $m.Local; $time = if ($m.Known) { Format-Time $m.Local $false } else { 'TBA' }; $rank = Get-Rank $them.Id
        $x = 2 + [Math]::Max(11, (Get-Width $date $Small)); $away = $us.Away -and -not $m.Neutral
        $need = (Get-Width $them.Abbr $Small) + $(if ($away) { 7 } else { 1 }) + $(if ($rank) { (Get-Width $rank $Small) + 2 } else { 0 })
        if ($x + $need + (Get-Width $time $Small) -gt 60 -and $m.Known) { $time = $time -replace '[AP]$', '' }
        if ($x + $need + (Get-Width $time $Small) -gt 60) { $time = $time -replace ':00$', '' }
        if ($x + $need + (Get-Width $time $Small) -gt 60 -and $rank) { $rank = ''; $need = (Get-Width $them.Abbr $Small) + $(if ($away) { 7 } else { 1 }) }
        $right = 62; if ($x + $need + (Get-Width $time $Small) -gt 60) { $x -= 1; $right = 63 }
        Write-Text $date 1 $y $Small $SkyBlue; Write-Right $time $right $y $Small $Gold
        $x += 1; if ($away) { Write-Text '@' $x $y $Small $Muted; $x += 6 }; if ($rank) { Write-Text $rank $x $y $Small $RankColor; $x += (Get-Width $rank $Small) + 2 }
        Write-Text (Limit-Text $them.Abbr $Small ($right - (Get-Width $time $Small) - $x)) $x $y $Small $White
        $y += 7
    }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- ALL GAMES ----------------
$BarColors = @{ football = @(150, 84, 30); basketball = @(200, 84, 20); halves = @(200, 84, 20); baseball = @(20, 90, 160); hockey = @(40, 110, 150) }
$script:DayName = 'TODAY'
function Get-Today {
    # today's games. A day ends at 5 in the morning in the east, so late games stay. No games: those of the next day that has some
    $day = [TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow, $Eastern).AddHours(-5).ToString('yyyyMMdd', $Inv)
    $games = @(Read-Games (Get-Feed "$Feed/scoreboard?limit=400&dates=$day$Everyone").events); $script:DayName = 'TODAY'
    if (-not $games.Count) {
        $later = @(Read-Games (Get-Feed "$Feed/scoreboard?limit=400$Everyone").events | Where-Object { $_.State -eq 'pre' -and $_.Utc -gt [datetime]::UtcNow } | Sort-Object { $_.Utc })
        if ($later.Count) { $first = $later[0].Local; $games = @($later | Where-Object { $_.Local.Date -eq $first.Date }); $script:DayName = if (($first.Date - [datetime]::Today).TotalDays -le 6) { $first.ToString('ddd', $Inv).ToUpperInvariant() + ' ' + (Format-Day $first) } else { $first.ToString('MMM d', $Inv).ToUpperInvariant() } }
    }
    # being played first, then still to come, then finished. Ranked teams lead each group
    return @($games | Sort-Object { if ($_.State -eq 'in') { 0 } elseif ($_.State -eq 'pre' -and $Dead -notcontains $_.Status) { 1 } else { 2 } }, { $r = @($_.First.Rank, $_.Second.Rank | Where-Object { $_ }); if ($r.Count) { ($r | Measure-Object -Minimum).Minimum } else { 99 } }, { $_.Utc })
}
function Write-Row($s, $y, $c, [bool]$score) {
    Fill-Box 0 $y 2 7 (Get-Bright $s.Color 85)
    $x = 4; $room = 37; if ($score) { $room -= (Get-Width $s.Score $Mid) + 2; Write-Right $s.Score 40 $y $Mid $c }
    $rank = if ($s.Rank) { [string]$s.Rank } else { '' }; $need = (Get-Width $rank $Small) + 2
    if ($rank -and $need + (Get-Width $s.Abbr $Small) -le $room) { Write-Text $rank $x ($y + 1) $Small $RankColor; $x += $need; $room -= $need }
    if ((Get-Width $s.Abbr $Mid) -le $room) { Write-Text $s.Abbr $x $y $Mid $c } else { Write-Text (Limit-Text $s.Abbr $Small $room) $x ($y + 1) $Small $c }
}
function Write-Status([string]$text, $y, $c) { if ((Get-Width $text $Small) -gt 20) { $text = $text -replace '[AP]$', '' }; Write-Right $text 62 $y $Small $c }
function Show-All($games, [int]$page) {
    Clear-Face $null; $bar = $BarColors[$Kind]
    Fill-Box 0 0 64 8 $bar; Write-Text $Title 1 2 $Small $White
    $right = $script:DayName; if ((Get-Width "$Title $right" $Small) -gt 60) { $right = $right -replace '^\w+ (?=\d)', '' }; Write-Right $right 62 2 $Small (255, 236, 200)
    if (-not $games.Count) { Write-Middle 'NO GAMES' 27 $Mid $White; Write-Middle 'TODAY' 39 $Mid $Muted; Save-Face $env:FACE_OUTPUT; return }
    $y = 10
    foreach ($g in @($games | Select-Object -Skip ($page * 3) -First 3)) {
        $w = Get-State $g; $a = 0; $b = 0; [void][int]::TryParse($g.First.Score, [ref]$a); [void][int]::TryParse($g.Second.Score, [ref]$b); $score = $g.State -ne 'pre' -and $Dead -notcontains $g.Status
        $c1 = $White; $c2 = $White; if ($g.Done -and $score) { if ($a -lt $b) { $c1 = $Muted } elseif ($b -lt $a) { $c2 = $Muted } }
        Write-Row $g.First $y $c1 $score; Write-Row $g.Second ($y + 8) $c2 $score
        $c = if ($g.State -eq 'in') { @(255, 100, 90) } elseif ($g.State -eq 'pre') { $Gold } else { $Muted }
        if ($w[1]) { Write-Status $w[0] ($y + 1) $c; Write-Status $w[1] ($y + 9) $(if ($g.State -eq 'in') { $Gold } else { $c }) } else { Write-Status $w[0] ($y + 5) $c }
        if ($y -lt 46) { Fill-Box 0 ($y + 16) 64 1 $Rule }
        $y += 18
    }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- ONE GAME, IN THREE STYLES ----------------
function Get-Facts($g) {
    # what every style needs to know: the scores, who leads, and one line about how it stands
    $w = Get-State $g; $a = 0; $b = 0; [void][int]::TryParse($g.First.Score, [ref]$a); [void][int]::TryParse($g.Second.Score, [ref]$b)
    $score = $g.State -ne 'pre' -and $Dead -notcontains $g.Status; $live = $g.State -eq 'in'; $over = $g.Done -and $score
    $line = ($w | Where-Object { $_ }) -join ' '; $brief = $line
    if ($g.State -eq 'pre' -and $Dead -notcontains $g.Status) { $line = $(if ($g.Local.Date -eq [datetime]::Today) { 'TODAY' } elseif (($g.Local.Date - [datetime]::Today).TotalDays -le 6) { $g.Local.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $g.Local }) + ' ' + $w[0] }
    elseif ($over -and $g.Local.Date -ne [datetime]::Today) { $line += ' ' + (Format-Day $g.Local) }
    return @{ Score = $score; Live = $live; Over = $over; Line = $line; Brief = $brief; Word = $w[0]; More = $w[1]; LostFirst = ($over -and $a -lt $b); LostSecond = ($over -and $b -lt $a) }
}
function Get-Fitting([string]$text, $room, $fonts) { foreach ($f in $fonts) { if ((Test-Letters $text $f[0]) -and (Get-Width $text $f[0]) * $f[1] + $f[1] - 1 -le $room) { return $f } }; return $fonts[-1] }
function Write-Fitting([string]$text, $x, $y, $tall, $room, $c, $fonts, [bool]$middle, $edge) {
    # the largest letters that fit, in the middle of the space's height
    $f = Get-Fitting $text $room $fonts; if ((Get-Width $text $f[0]) * $f[1] -gt $room) { $text = Limit-Text $text $f[0] $room }
    $wide = ((Get-Width $text $f[0]) + 1) * $f[1] - $f[1]; $high = $(if ($f[0] -eq $Small) { 5 } else { 7 }) * $f[1]
    if ($middle) { $x += [Math]::Floor(($room - $wide) / 2) }; $y += [Math]::Floor(($tall - $high) / 2)
    if ($edge) { Write-Clear $text $x $y $f[0] $c $f[1] $edge } else { Write-Text $text $x $y $f[0] $c $f[1] }
}
$Sizes = @(@($Big, 2), @($Mid, 2), @($Big, 1), @($Mid, 1), @($Small, 1))
function Write-Foot([int]$page, [int]$pages, $c) {
    # which game this is: small dots, or numbers when there are many
    if ($pages -le 1) { return }
    if ($pages -le 12) { $x = 32 - [Math]::Floor(($pages * 4 - 2) / 2); for ($i = 0; $i -lt $pages; $i++) { Fill-Box ($x + $i * 4) 62 2 1 $(if ($i -eq $page) { $White } else { $c }) } }
    else { Fill-Box 0 62 64 1 (Mix-Color (0, 0, 0) $c 0.6); Fill-Box ([Math]::Floor($page * 64 / $pages)) 62 ([Math]::Max(3, [Math]::Ceiling(64 / $pages))) 1 $White }
}

# team colours: the two teams as blocks of their own colour
function Show-Colors($g, [int]$page, [int]$pages) {
    Clear-Face (6, 7, 12); $f = Get-Facts $g; $y = 0
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $c = Get-Bright $t.Color 45; $lost = $side[1]; if ($lost) { $c = Mix-Color $c (10, 11, 18) 0.62 }
        Fill-Down 0 $y 64 23 (Mix-Color $c (255, 255, 255) 0.10) (Mix-Color $c (0, 0, 0) 0.22); Fill-Box 0 $y 64 1 (Mix-Color $c (255, 255, 255) 0.35)
        # slanted stripes, like on a jersey
        for ($n = 0; $n -lt 23; $n++) { $x = 60 - $n; foreach ($k in 0, 1, 2, 6, 7) { Set-Dot ($x + $k - 6) ($y + $n) (255, 255, 255) 0.07 } }
        $ink = if ((Get-Light $c) -gt 150) { @(12, 14, 24) } elseif ($lost) { @(150, 154, 170) } else { @(255, 255, 255) }
        $room = 60; if ($f.Score) { $s = Get-Fitting $t.Score 36 $Sizes; $wide = ((Get-Width $t.Score $s[0]) + 1) * $s[1] - $s[1]; Fill-Shade (60 - $wide) ($y + 1) ($wide + 4) 22 $(if ($ink[0] -lt 40) { @(255, 255, 255) } else { @(0, 0, 0) }) 0.24; Write-Text $t.Score (62 - $wide) ($y + 12 - [Math]::Floor(7 * $s[1] / 2)) $s[0] $ink $s[1]; $room -= $wide + 5 }
        $rank = if ($t.Rank) { [string]$t.Rank } else { '' }
        if ($rank -and -not $f.Score) { $wide = Get-Width "#$rank" $Mid; Write-Text "#$rank" (62 - $wide) ($y + 9) $Mid (Mix-Color $ink $c 0.25); $room -= $wide + 3; $rank = '' }
        if ($rank) { Write-Text $rank 2 ($y + 2) $Small (Mix-Color $ink $c 0.25) }
        Write-Fitting $t.Abbr 2 ($y + $(if ($rank) { 6 } else { 1 })) $(if ($rank) { 17 } else { 22 }) $room $ink $(if ($rank) { , @($Big, 1) + $Sizes[3..4] } else { $Sizes }) $false $null
        $y += 24
    }
    if ($f.Live) { Fill-Round 1 50 62 11 $Red; Write-Fitting $f.Line 3 50 11 58 $White $Sizes[2..4] $true $null }
    else { Write-Fitting $f.Line 1 49 12 62 $(if ($f.Over) { @(200, 206, 222) } elseif ($f.Score) { $Muted } else { $Gold }) $Sizes[2..4] $true $null }
    Write-Foot $page $pages (70, 76, 100)
}

# stadium: a board of light bulbs, with the unlit ones showing
$Segments = @{ '0' = 'abcdef'; '1' = 'bc'; '2' = 'abged'; '3' = 'abgcd'; '4' = 'fgbc'; '5' = 'afgcd'; '6' = 'afgedc'; '7' = 'abc'; '8' = 'abcdefg'; '9' = 'abfgcd'; ' ' = '' }
function Draw-Segments([string]$ch, $x, $y, $w, $h, $on, $off) {
    $half = [Math]::Floor(($h - 3) / 2); $lit = [string]$Segments[$ch]
    foreach ($s in @('a', 1, 0, ($w - 2), 2), @('g', 1, ($half + 1), ($w - 2), 2), @('d', 1, ($h - 2), ($w - 2), 2), @('f', 0, 1, 2, $half), @('b', ($w - 2), 1, 2, $half), @('e', 0, ($half + 2), 2, $half), @('c', ($w - 2), ($half + 2), 2, $half)) { if (-not $lit.Contains($s[0])) { Fill-Box ($x + $s[1]) ($y + $s[2]) $s[3] $s[4] $off } }
    foreach ($s in @('a', 1, 0, ($w - 2), 2), @('g', 1, ($half + 1), ($w - 2), 2), @('d', 1, ($h - 2), ($w - 2), 2), @('f', 0, 1, 2, $half), @('b', ($w - 2), 1, 2, $half), @('e', 0, ($half + 2), 2, $half), @('c', ($w - 2), ($half + 2), 2, $half)) { if ($lit.Contains($s[0])) { Fill-Box ($x + $s[1]) ($y + $s[2]) $s[3] $s[4] $on } }
}
function Show-Stadium($g, [int]$page, [int]$pages) {
    $f = Get-Facts $g; $amber = 255, 176, 40; $bulb = 255, 74, 48; $board = 10, 22, 20
    Clear-Face (3, 5, 6); Fill-Round 0 0 64 64 (92, 100, 112); Fill-Box 1 1 62 62 (38, 44, 52); Fill-Box 2 2 60 60 $board; for ($y = 3; $y -lt 62; $y += 2) { Fill-Box 2 $y 60 1 (8, 18, 17) }
    Write-Middle $Title 4 $Small (Mix-Color $board $amber 0.8); Fill-Box 5 11 54 1 (40, 66, 58)
    $x = 3
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $on = if ($side[1]) { Mix-Color $board $bulb 0.55 } else { $bulb }
        Write-Fitting $t.Abbr $x 13 9 28 $(if ($side[1]) { Mix-Color $board $amber 0.6 } else { $amber }) $Sizes[2..4] $true $null
        $s = if ($f.Score) { [string]$t.Score } else { '' }; if ($s.Length -gt 3) { $s = $s.Substring(0, 3) }; $wide = if ($s.Length -eq 3) { 7 } else { 11 }; $count = if ($s.Length -eq 3) { 3 } else { 2 }; $s = $s.PadLeft($count); $left = $x + [Math]::Floor((28 - ($count * ($wide + 2) - 2)) / 2)
        for ($i = 0; $i -lt $count; $i++) { Draw-Segments ([string]$s[$i]) ($left + $i * ($wide + 2)) 24 $wide 17 $on (30, 20, 20) }
        Fill-Box ($x + 2) 43 24 1 (Get-Bright $t.Color 110); $x += 30
    }
    foreach ($y in 29, 35) { Fill-Box 31 $y 2 2 $(if ($f.Live) { $amber } else { Mix-Color $board $amber 0.25 }) }
    Fill-Round 4 47 56 12 (4, 9, 9); Write-Fitting $(if ((Get-Width $f.Line $Small) -le 52) { $f.Line } else { $f.Brief }) 6 47 12 52 $(if ($f.Live) { @(110, 255, 140) } else { $amber }) $Sizes[2..4] $true $null
    if ($pages -gt 1) { if ($pages -le 12) { $x = 32 - [Math]::Floor(($pages * 4 - 2) / 2); for ($i = 0; $i -lt $pages; $i++) { Fill-Box ($x + $i * 4) 60 2 1 $(if ($i -eq $page) { $amber } else { 50, 60, 54 }) } } }
}

# field: where the game is played, seen from above
function Draw-Field($g) {
    $one = Get-Bright $g.First.Color 40; $two = Get-Bright $g.Second.Color 40; $chalk = 255, 255, 255
    if ($Kind -eq 'football') {
        for ($x = 0; $x -lt 64; $x++) { $c = if ([Math]::Floor(($x - 8) / 6) % 2) { 34, 122, 52 } else { 28, 106, 46 }; Fill-Box $x 0 1 64 $c }
        Fill-Box 0 0 7 64 $one; Fill-Box 57 0 7 64 $two; Fill-Box 7 0 1 64 $chalk; Fill-Box 56 0 1 64 $chalk
        for ($x = 14; $x -lt 56; $x += 6) { for ($y = 0; $y -lt 64; $y++) { Set-Dot $x $y $chalk 0.38 } }
        for ($x = 9; $x -lt 56; $x += 2) { foreach ($y in 21, 42) { Set-Dot $x $y $chalk 0.5 } }
    } elseif ($Kind -in 'basketball', 'halves') {
        for ($y = 0; $y -lt 64; $y++) { $c = (@(206, 140, 78), @(198, 132, 72), @(212, 147, 84))[[Math]::Floor($y / 4) % 3]; Fill-Box 0 $y 64 1 $c }
        for ($y = 0; $y -lt 64; $y += 4) { for ($x = ($y * 7) % 19; $x -lt 64; $x += 19) { Fill-Box $x $y 1 4 (178, 116, 62) } }
        Fill-Box 0 21 13 22 $one; Fill-Box 51 21 13 22 $two; foreach ($b in @(0, 21, 13, 1), @(0, 42, 13, 1), @(13, 21, 1, 22), @(51, 21, 13, 1), @(51, 42, 13, 1), @(50, 21, 1, 22), @(31, 0, 2, 64)) { Fill-Box $b[0] $b[1] $b[2] $b[3] $chalk }
        for ($n = 0; $n -lt 90; $n++) { $a = $n * [Math]::PI / 45; Set-Dot ([int](31.5 + 11 * [Math]::Cos($a))) ([int](31.5 + 11 * [Math]::Sin($a))) $chalk }
        for ($n = -30; $n -le 30; $n++) { $a = $n * [Math]::PI / 60; $dx = 25 * [Math]::Cos($a); $dy = 27 * [Math]::Sin($a); Set-Dot ([int]$dx) ([int](31.5 + $dy)) $chalk 0.8; Set-Dot ([int](63 - $dx)) ([int](31.5 + $dy)) $chalk 0.8 }
    } elseif ($Kind -eq 'baseball') {
        for ($y = 0; $y -lt 64; $y++) { for ($x = 0; $x -lt 64; $x++) { $c = if ([Math]::Floor(($x + $y) / 7) % 2) { 40, 128, 58 } else { 34, 114, 50 }; Set-Dot $x $y $c } }
        Fill-Disc 31.5 46 25 (176, 116, 70); for ($n = 0; $n -lt 17; $n++) { Fill-Box (31 - $n) (30 + $n) (2 + 2 * $n) 1 (38, 122, 55); Fill-Box (31 - $n) (63 - $n) (2 + 2 * $n) 1 (38, 122, 55) }
        Fill-Disc 31.5 46 3 (176, 116, 70); Draw-Line 31.5 63 -14 17.5 1 $chalk; Draw-Line 31.5 63 77 17.5 1 $chalk; foreach ($b in @(30, 28), @(13, 45), @(47, 45), @(30, 61)) { Fill-Box $b[0] $b[1] 3 3 $chalk }
        Fill-Box 0 0 32 4 $one; Fill-Box 32 0 32 4 $two
    } else {
        Fill-Down 0 0 64 64 (226, 240, 250) (204, 226, 242); Fill-Box 0 0 5 64 $one; Fill-Box 59 0 5 64 $two; Fill-Box 5 0 1 64 (200, 40, 50); Fill-Box 58 0 1 64 (200, 40, 50)
        Fill-Box 20 0 2 64 (40, 90, 200); Fill-Box 42 0 2 64 (40, 90, 200); Fill-Box 31 0 2 64 (210, 40, 50)
        for ($n = 0; $n -lt 90; $n++) { $a = $n * [Math]::PI / 45; Set-Dot ([int](31.5 + 10 * [Math]::Cos($a))) ([int](31.5 + 10 * [Math]::Sin($a))) (40, 90, 200) }
        foreach ($p in @(13, 14), @(13, 49), @(50, 14), @(50, 49)) { Fill-Disc $p[0] $p[1] 1.6 (210, 40, 50) }
    }
}
function Show-Field($g, [int]$page, [int]$pages) {
    Clear-Face $null; Draw-Field $g; $f = Get-Facts $g; $x = 2
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $c = Get-Bright $t.Color 60; $ink = if ((Get-Light $c) -gt 150) { @(12, 14, 24) } else { @(255, 255, 255) }
        Fill-Shade ($x + 1) 15 28 32 (0, 0, 0) 0.45; Fill-Round $x 14 29 32 (13, 15, 24); Fill-Round $x 14 29 11 $c; Fill-Box $x 24 29 1 (Mix-Color $c (0, 0, 0) 0.45)
        Write-Fitting $t.Abbr ($x + 1) 14 10 27 $ink $Sizes[2..4] $true $null
        if ($f.Score) { Write-Fitting $t.Score ($x + 1) 26 19 27 $(if ($side[1]) { @(130, 136, 156) } else { @(255, 255, 255) }) $Sizes $true $null }
        elseif ($t.Rank) { Write-Fitting "#$($t.Rank)" ($x + 1) 26 19 27 $RankColor $Sizes[3..4] $true $null } else { Write-Fitting $(if ($x -eq 2) { 'AWAY' } else { 'HOME' }) ($x + 1) 26 19 27 $Muted $Sizes[4..4] $true $null }
        $x += 31
    }
    $k = Get-Fitting $f.Line 58 $Sizes[2..4]; $wide = [Math]::Min(62, (Get-Width $f.Line $k[0]) + 6); $left = 32 - [Math]::Floor($wide / 2)
    Fill-Round $left 49 $wide 11 $(if ($f.Live) { $Red } else { @(13, 15, 24) }); Write-Fitting $f.Line ($left + 1) 49 11 ($wide - 2) $(if ($f.Live -or $f.Over) { @(255, 255, 255) } else { $Gold }) $Sizes[2..4] $true $null
    Fill-Round 20 2 24 9 (13, 15, 24); Write-Fitting $Title 21 2 9 22 (225, 230, 240) $Sizes[4..4] $true $null
    Write-Foot $page $pages (120, 126, 140)
}
function Show-Game($g, [int]$page, [int]$pages) {
    switch ($Style) { 'colors' { Show-Colors $g $page $pages } 'stadium' { Show-Stadium $g $page $pages } default { Show-Field $g $page $pages } }
    Save-Face $env:FACE_OUTPUT
}
function Get-TeamPages($games) {
    # one team, one game at a time: the game being played, else the last one and the next two
    $good = @($games | Where-Object { $Dead -notcontains $_.Status }); $live = @($good | Where-Object { $_.State -eq 'in' }); if ($live.Count) { return @($live[0]) }
    return @(@($good | Where-Object { $_.Done } | Select-Object -Last 1) + @($good | Where-Object { $_.State -eq 'pre' -and $_.Utc -gt [datetime]::UtcNow.AddHours(-12) } | Select-Object -First 2))
}
function Show-Page($games, [int]$page) {
    # whatever this face shows right now
    if (-not $OneByOne) { if ($Team -eq 'all') { Show-All $games $page } else { Show-Team $games }; return }
    if ($games.Count) { Show-Game $games[$page] $page $games.Count } elseif ($Team -eq 'all') { Show-All $games 0 } else { Show-Notice $Title $BarColors[$Kind] ('NO GAMES', 'SET YET') }
}

# ---------------- POP-UPS ----------------
$script:Before = @{}        # game -> what it looked like at the last look
$script:Pops = New-Object Collections.ArrayList; $script:NextPop = [datetime]::MinValue
function Add-Pops($games) {
    foreach ($g in $games) {
        if (-not $g -or $g.State -eq 'pre') { if ($g -and -not $script:Before[$g.Id]) { $script:Before[$g.Id] = @{ Score = '0-0'; Done = $false; At = [datetime]::MinValue } }; continue }
        $score = "$($g.First.Score)-$($g.Second.Score)"; $old = $script:Before[$g.Id]; $at = if ($old) { $old.At } else { [datetime]::MinValue }
        if ($old -and $Dead -notcontains $g.Status -and [datetime]::UtcNow - $g.Utc -lt [timespan]::FromHours(12)) {
            $what = ''
            if ($g.Done -and -not $old.Done) { if ($PopUp -ne 'none') { $what = 'final' } }
            elseif ($PopUp -eq 'scores' -and -not $g.Done -and $score -ne $old.Score -and $score -ne '0-0') {
                # basketball scores change all the time: about every 5 minutes is enough
                if ($Kind -notin 'basketball', 'halves' -or ([datetime]::UtcNow - $at).TotalSeconds -ge $(if ($TestWeb) { 3 } else { 300 })) { $what = 'score'; $at = [datetime]::UtcNow }
            }
            if ($what) { foreach ($p in @($script:Pops | Where-Object { $_.Game.Id -eq $g.Id })) { $script:Pops.Remove($p) }; [void]$script:Pops.Add(@{ Game = $g; What = $what }) }
        }
        $script:Before[$g.Id] = @{ Score = $score; Done = $g.Done; At = $at }
    }
}
function Show-Pop($g, [string]$what) {
    Clear-Face $null; $w = Get-State $g; $a = 0; $b = 0; [void][int]::TryParse($g.First.Score, [ref]$a); [void][int]::TryParse($g.Second.Score, [ref]$b)
    $head = $w -join ' '; $bar = if ($what -eq 'final') { @(50, 58, 90) } else { $Red }
    if ($what -eq 'final' -and $Team -ne 'all' -and $a -ne $b) { $won = ($a -gt $b) -eq ($g.First.Id -eq $Team); $bar = if ($won) { $GreenBox } else { $Red }; $head = $(if ($won) { 'WIN' } else { 'LOSS' }) + $(if ($w[1]) { ' ' + $w[1] } else { '' }) }
    Fill-Box 0 0 64 11 $bar; Write-Middle $head 2 $Big $White
    $y = 14
    foreach ($s in @($g.First, $a, $b), @($g.Second, $b, $a)) {
        $side = $s[0]; $dim = $what -eq 'final' -and $s[1] -lt $s[2]; $c = if ($dim) { $Muted } else { $White }
        Fill-Box 0 $y 3 18 (Get-Bright $side.Color 85)
        $wide = (Get-Width $side.Score $Big) * 2; Write-Text $side.Score (63 - $wide) ($y + 2) $Big $c 2
        $room = 63 - $wide - 7; $f = if ((Get-Width $side.Abbr $Big) -le $room) { $Big } elseif ((Get-Width $side.Abbr $Mid) -le $room) { $Mid } else { $Small }
        Write-Text (Limit-Text $side.Abbr $f $room) 5 ($y + 6) $f $c; if ($side.Rank) { Write-Text ([string]$side.Rank) 5 $y $Small $RankColor }
        $y += 21
    }
    Write-Middle $Title 57 $Small $Muted
    Send-Alert
}
function Send-Pops { if ($script:Pops.Count -and [datetime]::UtcNow -ge $script:NextPop) { $p = $script:Pops[0]; $script:Pops.RemoveAt(0); $script:NextPop = [datetime]::UtcNow.AddSeconds($PopGap); Show-Pop $p.Game $p.What } }

# ---------------- RUN ----------------
$script:Mine = $null; $games = @(); $shown = @(); $pages = 1; $drawn = $false; $page = 0; $flip = [datetime]::MaxValue; $scheduleAt = [datetime]::MinValue; $fails = 0
if ($Team -notmatch '^(all|\d+)$') { $Team = 'all' }
while ($true) {
    try {
        if ($Team -eq 'all') {
            $games = @(Get-Today); $shown = $games; $pages = [Math]::Max(1, [Math]::Ceiling($games.Count / $PerPage)); if ($page -ge $pages) { $page = 0 }
            $wait = Get-Wait $games $LiveAll; Show-Page $shown $page; if ($flip -eq [datetime]::MaxValue) { $flip = [datetime]::UtcNow.AddSeconds($PageTime) }
        } else {
            if ([datetime]::UtcNow -ge $scheduleAt) { Update-Ranks; $games = @(Get-Schedule); $scheduleAt = [datetime]::UtcNow.AddSeconds($Idle) }
            # the schedule is slow to change, so ask for a game that is on by itself
            for ($i = 0; $i -lt $games.Count; $i++) { if (Test-Near $games[$i]) { $new = Read-Game (Get-Feed "$Feed/scoreboard/$($games[$i].Id)"); if ($new) { $games[$i] = $new; if ($new.Done) { $scheduleAt = [datetime]::UtcNow.AddSeconds([Math]::Min(120, $Idle)) } } } }
            $shown = if ($OneByOne) { @(Get-TeamPages $games) } else { $games }; $pages = if ($OneByOne) { [Math]::Max(1, @($shown).Count) } else { 1 }; if ($page -ge $pages) { $page = 0 }
            Show-Page @($shown) $page; if ($flip -eq [datetime]::MaxValue) { $flip = [datetime]::UtcNow.AddSeconds($PageTime) }; $wait = [Math]::Min((Get-Wait $games $LiveTeam), [Math]::Max(1, ($scheduleAt - [datetime]::UtcNow).TotalSeconds))
        }
        Add-Pops $games; $drawn = $true; $fails = 0; Write-Output 'ok'
    } catch {
        if ("$_" -eq 'NOTEAM') { Show-Notice $Title $BarColors[$Kind] ('TEAM', 'NOT FOUND'); Wait-ForHelp 'This team was not found. Choose it again under Set up.' }
        $wait = $Retry; $fails++
        $first = -not $drawn; if ($first) { Show-Notice $Title $BarColors[$Kind] ('NO ANSWER', 'TRYING AGAIN'); $drawn = $true; $flip = [datetime]::MaxValue }
        if ($fails -ge 2 -or $first) { Write-Output "problem: Can't get the scores right now. Trying again by itself." }
    }
    $until = [datetime]::UtcNow.AddSeconds($wait)
    while ([datetime]::UtcNow -lt $until) {
        Send-Pops
        if ($pages -gt 1 -and [datetime]::UtcNow -ge $flip) { $page = ($page + 1) % $pages; Show-Page @($shown) $page; $flip = [datetime]::UtcNow.AddSeconds($PageTime) }
        Start-Sleep -Milliseconds 250
    }
}
