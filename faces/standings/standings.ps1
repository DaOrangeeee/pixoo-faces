# The table of a league, division or conference, for the Pixoo Faces app. Uses ESPN's free public feeds, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'table'; $Pick = Get-Setting 'LEAGUE' 'football/nfl:4'; $Mine = (Get-Plain (Get-Setting 'TEAM' '')).Trim()       # table, colors or podium
$Sport, $Group = $Pick.Split(':'); $Bar = switch -Wildcard ($Sport) { 'football*' { , @(30, 100, 60) } 'basketball*' { , @(200, 90, 20) } 'baseball*' { , @(30, 70, 150) } default { , @(40, 110, 160) } }
$Feed = "https://site.api.espn.com/apis/v2/sports/$Sport/standings$(if ($Sport -ne 'basketball/nba') { "?level=3&group=$Group" })"; $Every = 900; if ($TestWeb) { $Feed = "$TestWeb/$Sport/standings?group=$Group"; $Every = 1 }
$College = $Sport -match 'college'; $Hockey = $Sport -match 'hockey'
$script:Table = $null; $script:AskAt = [datetime]::MinValue; $script:Page = -1; $script:Name = ''
function Find-Group($n) { if ([string]$n.id -eq $Group -and $n.standings -and $n.standings.entries) { return $n }; foreach ($c in @($n.children | Where-Object { $_ })) { $f = Find-Group $c; if ($f) { return $f } }; return $null }
function Read-Hex([string]$h) { if ($h -notmatch '^[0-9A-Fa-f]{6}$') { return $null }; return , @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($h.Substring($_, 2), 16) }) }
$TeamColors = @{}; try { $TeamColors = $Json.DeserializeObject([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'colors.json')))[$Sport] } catch { }
function Get-TeamColor([string]$id) { foreach ($h in ([string]$TeamColors[$id]).Split(' ')) { $c = Read-Hex $h; if ($c -and (Get-Light $c) -ge 28) { return , $c } }; return , @(70, 80, 110) }
function Update-Table {
    $j = Get-Feed $Feed; $n = Find-Group $j; if (-not $n) { throw 'no such table' }; $name = Get-Plain ([string]$n.name); $script:Name = $name -replace '^AMERICAN LEAGUE ', 'AL ' -replace '^NATIONAL LEAGUE ', 'NL ' -replace ' (CONFERENCE|DIVISION)$', '' -replace '^ATLANTIC COAST$', 'ACC' -replace '^SOUTHEASTERN$', 'SEC' -replace '^MID-AMERICAN$', 'MAC'
    $script:Table = @(foreach ($e in $n.standings.entries) { $s = @{}; $v = @{}; foreach ($x in $e.stats) { if ($x.name) { $s[[string]$x.name] = [string]$x.displayValue; if ($null -ne $x.value) { $v[[string]$x.name] = [double]$x.value } } }
        $all = if ($s['overall']) { $s['overall'] } elseif ($s['Overall']) { $s['Overall'] } else { "$([int]$v['wins'])-$([int]$v['losses'])" }; $q = $all.Split('-'); $w = 0.0; $t = 0.0; for ($i = 0; $i -lt $q.Count; $i++) { $k = 0.0; [void][double]::TryParse($q[$i], [ref]$k); $t += $k; if ($i -eq 0) { $w = $k } }
        @{ Abbr = (Get-Plain ([string]$e.team.abbreviation)); Name = (Get-Plain ([string]$e.team.shortDisplayName)); Color = (Get-TeamColor ([string]$e.team.id)); All = $all; Conf = $s['vs. Conf.']; Pct = [double]$v['winPercent']; Total = $(if ($t) { $w / $t } else { 0 }); Points = [double]$v['points']; Seed = [double]$v['playoffSeed']; Wins = $w; Back = $s['gamesBehind'] } })
    $script:Table = @(if ($Hockey) { $script:Table | Sort-Object { - $_.Points }, { - $_.Wins } } else { $script:Table | Sort-Object { - $_.Pct }, { - $_.Total }, { - $_.Wins } }); if (-not $script:Table.Count) { throw 'empty table' }
}
function Get-Record($t) { if ($Hockey) { return [string][int]$t.Points }; return $t.All }
function Test-Mine($t) { return $Mine -and ($t.Abbr -eq $Mine -or $t.Name -eq $Mine) }
Start-Face {
    if (-not $script:Table -or [datetime]::UtcNow -ge $script:AskAt) { try { Update-Table; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every) } catch { if (-not $script:Table) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(120) } }
    $t = $script:Table; $played = @($t | Where-Object { $_.Conf -and $_.Conf -ne '0-0' }).Count
    if ($Style -eq 'podium') {
        # the first three on their steps
        Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $Bar (0, 0, 0) 0.35) (Mix-Color $Bar (0, 0, 0) 0.85); $h = Limit-Name $script:Name $Small 62; Write-Clear $h (Get-Middle $h $Small) 2 $Small $Yellow; $k = 0
        foreach ($p in @(22, 27, 20, 1), @(1, 36, 20, 2), @(43, 42, 20, 3)) { if ($p[3] -gt $t.Count) { continue }; $e = $t[$p[3] - 1]; Fill-Down $p[0] $p[1] $p[2] (64 - $p[1]) $e.Color (Mix-Color $e.Color (0, 0, 0) 0.6); Fill-Box $p[0] $p[1] $p[2] 1 (Mix-Color $e.Color (255, 255, 255) 0.6); $a = Limit-Text $e.Abbr $Small 20; Write-Clear $a ($p[0] + [Math]::Floor((20 - (Get-Width $a $Small)) / 2)) ($p[1] - 7) $Small $(if (Test-Mine $e) { $Yellow } else { $White }); $n = [string]$p[3]; Write-Clear $n ($p[0] + 10 - [Math]::Floor((Get-Width $n $Big) / 2)) ($p[1] + 4) $Big $White; $r = Get-Record $e; if ((Get-Width $r $Small) -gt 20) { $r = $r -replace '-\d+$', '' }; Write-Clear $r ($p[0] + [Math]::Floor((20 - (Get-Width $r $Small)) / 2)) 57 $Small $White }
        Draw-Art ('y.y.y', 'yyyyy', 'yyyyy') 30 13 @{ y = $Yellow }; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 60
    }
    $per = if ($Style -eq 'colors') { 5 } else { 7 }; $pages = [Math]::Ceiling($t.Count / $per); $script:Page = ($script:Page + 1) % $pages; Clear-Face (8, 10, 18); $right = if ($pages -gt 1) { "$($script:Page + 1)/$pages" } elseif ($Hockey) { 'PTS' } else { '' }
    Show-Bar (Limit-Name $script:Name $Small (60 - (Get-Width $right $Small))) $right $Bar; $i = $script:Page * $per; $y = if ($Style -eq 'colors') { 9 } else { 9 }
    foreach ($e in @($t | Select-Object -Skip $i -First $per)) {
        $i++; $own = Test-Mine $e; $r = Get-Record $e
        if ($Style -eq 'colors') { Fill-Down 0 $y 64 10 $e.Color (Mix-Color $e.Color (0, 0, 0) 0.35); if ($own) { Fill-Box 0 $y 64 1 $Yellow; Fill-Box 0 ($y + 9) 64 1 $Yellow }; Write-Clear ([string]$i) 2 ($y + 3) $Small $Yellow; $k = 62 - (Get-Width $r $Small); Write-Clear $r ($k + 1) ($y + 3) $Small $White; $x = if ($i -gt 9) { 11 } else { 8 }; $n = if ((Get-Width $e.Name $Small) -le $k - $x - 2) { $e.Name } else { $e.Abbr }; Write-Clear (Limit-Text $n $Small ($k - $x - 1)) $x ($y + 3) $Small $White; $y += 11 }
        else { if ($own) { Fill-Box 0 $y 64 7 (70, 58, 16) }; $n = [string]$i; Write-Right $n 7 ($y + 1) $Small $Gray; Fill-Box 10 $y 2 7 $e.Color; Write-Text (Limit-Text $e.Abbr $Small 22) 14 ($y + 1) $Small $(if ($own) { $Yellow } else { $White }); Write-Right $r 62 ($y + 1) $Small $(if ($own) { $Yellow } else { 190, 200, 225 }); $y += 8 }
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 60 }; if ($pages -gt 1) { return 8 }; return 60
} 'STANDINGS' $Bar "Can't get the table right now. Trying again by itself."
