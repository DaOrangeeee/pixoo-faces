# A Minecraft server's players for the Pixoo Faces app.
# Asks the server for its public player count, the same way the game's server list does. Java Edition only.
# With "Run in background" on, it pops up when the server goes down and when it is back.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Server = (Get-Setting 'SERVER' '') -replace '^\w+://', '' -replace '[/\s].*$', ''
$Title = Get-Setting 'TITLE' ''
$PopUps = (Get-Setting 'POPUPS' '1') -eq '1'
$Style = Get-Setting 'STYLE' 'chart'         # chart, world or hearts
$CheckEvery = 60                        # seconds
$DownAfter = 120                        # seconds without an answer before it says DOWN, so restarts don't alarm
if ($env:PIXOO_FACE_TEST -and $Server -match '^127\.0\.0\.1:\d+$') { $CheckEvery = 1; $DownAfter = 3 }      # automated tests on this PC

$Grass = 96, 190, 72; $Earth = 74, 50, 34; $Ground = 12, 16, 14; $Red = 255, 90, 90; $Green = 110, 225, 110

# ---------------- ASKING THE SERVER ----------------
function New-VarInt([int]$v) { $o = New-Object Collections.Generic.List[byte]; do { $b = $v -band 127; $v = $v -shr 7; if ($v) { $b = $b -bor 128 }; $o.Add([byte]$b) } while ($v); return , $o.ToArray() }
function Read-VarInt($s) { $r = 0; for ($i = 0; $i -lt 5; $i++) { $b = $s.ReadByte(); if ($b -lt 0) { throw 'closed' }; $r = $r -bor (($b -band 127) -shl (7 * $i)); if (-not ($b -band 128)) { return $r } }; throw 'bad answer' }
function Get-ServerStatus {
    $name = $Server; $port = 25565
    if ($Server -match '^(.+):(\d+)$') { $name = $Matches[1]; $port = [int]$Matches[2] }
    $to = $name
    if ($name -notmatch '^[\d.]+$' -and $Server -notmatch ':') {
        try { $srv = Resolve-DnsName "_minecraft._tcp.$name" -Type SRV -QuickTimeout -ErrorAction Stop | Where-Object { $_.Type -eq 'SRV' } | Select-Object -First 1; if ($srv) { $to = $srv.NameTarget; $port = $srv.Port } } catch { }
    }
    $c = New-Object Net.Sockets.TcpClient
    try {
        if (-not $c.ConnectAsync($to, $port).Wait(6000)) { throw 'no answer' }
        $s = $c.GetStream(); $s.ReadTimeout = 6000; $s.WriteTimeout = 6000
        $h = [Text.Encoding]::UTF8.GetBytes($name)
        $body = [byte[]](@([byte]0) + (New-VarInt 767) + (New-VarInt $h.Length) + $h + @([byte]($port -shr 8), [byte]($port -band 255), [byte]1))
        $out = [byte[]]((New-VarInt $body.Length) + $body + @([byte]1, [byte]0)); $s.Write($out, 0, $out.Length)
        $null = Read-VarInt $s; $null = Read-VarInt $s; $len = Read-VarInt $s
        if ($len -lt 2 -or $len -gt 2MB) { throw 'bad answer' }
        $buf = New-Object byte[] $len; $at = 0
        while ($at -lt $len) { $n = $s.Read($buf, $at, $len - $at); if ($n -le 0) { throw 'closed' }; $at += $n }
        $j = [Text.Encoding]::UTF8.GetString($buf) | ConvertFrom-Json
        return @{ Online = [int]$j.players.online; Max = [int]$j.players.max; Icon = [string]$j.favicon }
    } finally { $c.Close() }
}
function Test-Internet {
    # so a problem at home is not reported as the server being down
    if ($CheckEvery -eq 1) { return $true }
    foreach ($ip in '1.1.1.1', '8.8.8.8') { $c = New-Object Net.Sockets.TcpClient; try { if ($c.ConnectAsync($ip, 443).Wait(3000)) { return $true } } catch { } finally { $c.Close() } }
    return $false
}

# ---------------- REMEMBERING ----------------
$Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'history.json'
$script:Seen = @()         # player counts, one per 12 minutes: @(time, most players)
try { $k = Get-Content -Raw $Memory | ConvertFrom-Json; if ([string]$k.server -ne $Server) { throw 'another server' }; $script:Seen = @(([string]$k.seen).Split(';') | Where-Object { $_ } | ForEach-Object { $q = $_.Split(' '); , @([long]$q[0], [int]$q[1]) }) } catch { }
function Add-Seen([int]$n) {
    $slot = [long][Math]::Floor([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() / 720)
    if ($script:Seen.Count -and $script:Seen[-1][0] -eq $slot) { $script:Seen[-1][1] = [Math]::Max($script:Seen[-1][1], $n) } else { $script:Seen += , @($slot, $n) }
    $script:Seen = @($script:Seen | Where-Object { $_[0] -gt $slot - 60 })
    try { @{ server = $Server; seen = (($script:Seen | ForEach-Object { "$($_[0]) $($_[1])" }) -join ';') } | ConvertTo-Json -Compress -Depth 4 | Set-Content $Memory } catch { }
}

# ---------------- THE PICTURES ----------------
$script:Icon = $null; $script:IconText = ''
function Read-Icon([string]$text) {
    # the picture the server shows in the game's server list
    if ($text -eq $script:IconText) { return }; $script:IconText = $text; $script:Icon = $null
    try { if ($text -match '^data:image/png;base64,(.+)$') { $script:Icon = [Drawing.Image]::FromStream((New-Object IO.MemoryStream (, [Convert]::FromBase64String(($Matches[1] -replace '\s', ''))))) } } catch { }
}
function Show-Head {
    Clear-Face $Ground
    if ($script:Icon) { Draw-Picture $script:Icon 1 1 20 20 }
    else { Fill-Box 1 1 20 20 $Earth; Fill-Box 1 1 20 6 $Grass; foreach ($p in (3, 7), (8, 7), (9, 7), (14, 7), (18, 7), (9, 8)) { Fill-Box $p[0] $p[1] 1 1 $Grass }; foreach ($p in (4, 12), (11, 10), (16, 14), (8, 17), (14, 18)) { Fill-Box $p[0] $p[1] 2 1 (104, 74, 52) } }      # a block of grass
    # the name, in the largest letters that fit on one or two lines
    $name = $Title
    if (-not $name) { $name = $Server -replace ':\d+$', ''; if ($name -match '[a-z]') { $name = $name -replace '^(play|mc|join|www)\.(?=.+\.)', '' -replace '\.[a-z]+$', '' } }      # play.example.com -> example
    $n = (Get-Plain $name).Trim(); $done = $false
    foreach ($try in @($Big, 9), @($Mid, 9), @($Small, 7)) {
        $lines = Split-Lines $n $try[0] 40 3; $whole = -not @($n -split '\s+' | Where-Object { (Get-Width $_ $try[0]) -gt 40 }).Count -and -not @($n.ToCharArray() | Where-Object { $_ -ne ' ' -and -not $try[0][[string]$_] }).Count
        if ($lines.Count -le 2 -and ($whole -or $try[0] -eq $Small)) { $done = $true; break }
    }
    if (-not $done) { $lines = Split-Lines $n $Small 40 2 }
    $y = 11 - [Math]::Floor(($lines.Count * $try[1] - 2) / 2); foreach ($l in $lines) { Write-Text $l 24 $y $try[0] $White; $y += $try[1] }
}
function Format-Many([int]$n) { if ($n -lt 1000) { return [string]$n }; if ($n -lt 10000) { return ([Math]::Floor($n / 100) / 10).ToString($Inv) + 'K' }; return [string][Math]::Floor($n / 1000) + 'K' }
function Get-Name { $n = $Title; if (-not $n) { $n = $Server -replace ':\d+$', ''; if ($n -match '[a-z]') { $n = $n -replace '^(play|mc|join|www)\.(?=.+\.)', '' -replace '\.[a-z]+$', '' } }; return (Get-Plain $n).Trim() }
function Get-Since($downSince) { $m = [int][Math]::Floor(([datetime]::UtcNow - $downSince).TotalMinutes); if ($m -ge 120) { return "$([Math]::Floor($m / 60)) HOURS" }; if ($m -lt 1) { return 'JUST NOW' }; return "$m MIN" }

# world: a small place made of blocks. The players who are online stand in it
function Draw-Block($x, $y, [bool]$grass) {
    Fill-Box $x $y 8 8 (121, 85, 58); foreach ($p in (1, 4), (5, 3), (3, 6), (6, 6)) { Fill-Box ($x + $p[0]) ($y + $p[1]) 1 1 (150, 108, 74) }; foreach ($p in (3, 4), (6, 5), (1, 6), (4, 7)) { Fill-Box ($x + $p[0]) ($y + $p[1]) 1 1 (92, 63, 42) }
    if ($grass) { Fill-Box $x $y 8 3 (94, 180, 66); foreach ($p in (0, 3), (3, 3), (4, 3), (7, 3)) { Fill-Box ($x + $p[0]) ($y + $p[1]) 1 1 (80, 158, 56) }; foreach ($p in (1, 0), (5, 1), (6, 0), (3, 1)) { Fill-Box ($x + $p[0]) ($y + $p[1]) 1 1 (124, 210, 88) } }
}
function Draw-Person($x, $y, $shirt, $hair) {
    # 4 wide and 9 high: hair, face with eyes, shirt with arms, trousers
    Fill-Box $x $y 4 1 $hair; Fill-Box $x ($y + 1) 4 2 (236, 188, 150); Fill-Box $x ($y + 1) 1 1 $hair; Fill-Box ($x + 1) ($y + 2) 1 1 (50, 60, 120); Fill-Box ($x + 3) ($y + 2) 1 1 (50, 60, 120)
    Fill-Box $x ($y + 3) 4 3 $shirt; Fill-Box $x ($y + 5) 1 1 (236, 188, 150); Fill-Box ($x + 3) ($y + 5) 1 1 (236, 188, 150); Fill-Box $x ($y + 6) 4 3 (58, 66, 140); Fill-Box ($x + 2) ($y + 7) 1 2 (40, 46, 104)
}
function Show-World($s, $downSince) {
    $now = [datetime]::Now.Hour + [datetime]::Now.Minute / 60; $night = $downSince -or $now -lt 6 -or $now -ge 20
    Clear-Face $null
    if ($night) { Fill-Down 0 0 64 56 (6, 8, 30) (34, 38, 88); foreach ($p in (4, 17), (12, 27), (22, 20), (37, 24), (58, 21), (50, 31), (29, 30), (60, 34), (8, 36)) { Set-Dot $p[0] $p[1] (255, 255, 255) 0.7 }; Fill-Box 53 11 7 7 (222, 228, 246); Fill-Box 55 13 2 2 (190, 198, 224) }
    else { Fill-Down 0 0 64 56 (86, 156, 255) (180, 218, 255); Fill-Box 52 10 9 9 (255, 236, 140); Fill-Box 53 11 7 7 (255, 250, 206); foreach ($b in @(2, 25, 14, 3), @(5, 23, 8, 2), @(35, 29, 12, 3), @(38, 27, 6, 2)) { Fill-Box $b[0] $b[1] $b[2] $b[3] (255, 255, 255) } }
    for ($x = 0; $x -lt 64; $x += 8) { Draw-Block $x 56 $true }; Draw-Block 0 48 $true; Draw-Block 0 56 $false
    # an oak
    $leaf = if ($night) { @(34, 92, 40), @(26, 74, 32) } else { @(72, 160, 58), @(56, 132, 46) }
    Fill-Box 55 43 3 13 (104, 76, 44); Fill-Box 55 44 1 11 (84, 60, 34); foreach ($b in @(49, 36, 15, 8), @(52, 31, 9, 6)) { for ($j = 0; $j -lt $b[3]; $j++) { for ($k = 0; $k -lt $b[2]; $k++) { Set-Dot ($b[0] + $k) ($b[1] + $j) $leaf[(($k * 3 + $j * 5) % 7 -gt 3) -as [int]] } } }
    if ($night) { Fill-Shade 0 48 64 16 (8, 10, 40) 0.42 }
    if ($downSince) { Write-Fit2 'OFFLINE' 13 (255, 96, 96); Write-Clear (Get-Since $downSince) (32 - [Math]::Floor((Get-Width (Get-Since $downSince) $Small) / 2)) 25 $Small (255, 220, 220) }
    elseif ($s) {
        $shirts = (0, 170, 170), (214, 70, 60), (236, 180, 50), (140, 90, 210), (70, 160, 80), (230, 120, 170); $hairs = (74, 48, 30), (222, 176, 90), (36, 30, 34), (150, 70, 36)
        $n = [Math]::Min(7, $s.Online); for ($i = 0; $i -lt $n; $i++) { Draw-Person (10 + $i * 6) (47 - ($i * 5 % 3 -eq 1)) $shirts[($i * 5 + $s.Online) % 6] $hairs[($i * 3 + 1) % 4] }
        $text = Format-Many $s.Online; $scale = if ((Get-Width $text $Big) -le 20) { 2 } else { 1 }; $wide = ((Get-Width $text $Big) + 1) * $scale; $x = [Math]::Max(2, 24 - [Math]::Floor(($wide + 2) / 2)); Write-Clear $text $x 11 $Big (255, 255, 255) $scale
        $most = 'ONLINE'; Write-Clear $most (24 - [Math]::Floor((Get-Width $most $Small) / 2)) 28 $Small $(if ($s.Online) { 150, 255, 130 } else { 210, 214, 224 })
    } else { Write-Fit2 'LOADING' 14 (255, 255, 255) }
    # the name on a wooden sign over the whole width
    Fill-Box 0 0 64 9 (134, 98, 56); Fill-Box 0 0 64 1 (168, 128, 78); Fill-Box 0 8 64 1 (84, 58, 32); foreach ($p in (9, 3), (30, 6), (47, 2), (58, 5)) { Fill-Box $p[0] $p[1] 5 1 (116, 82, 46) }
    $name = Limit-Name (Get-Name) $Small 60; Write-Clear $name (32 - [Math]::Floor((Get-Width $name $Small) / 2)) 2 $Small (255, 246, 220) 1 (66, 44, 24)
}
function Write-Fit2([string]$text, $y, $c) { Write-Clear $text (32 - [Math]::Floor((Get-Width $text $Big) / 2)) $y $Big $c }

# hearts: how full the server is, as a health bar
$HeartRows = '.##.##.', '#######', '#######', '.#####.', '..###..', '...#...'
function Draw-Heart($x, $y, [int]$halves) {
    for ($r = 0; $r -lt 6; $r++) { for ($k = 0; $k -lt 7; $k++) { if ($HeartRows[$r][$k] -ne '#') { continue }
        $full = ($halves -eq 2) -or ($halves -eq 1 -and $k -lt 4); $c = if ($full) { if (($r -eq 1 -and $k -eq 1) -or ($r -eq 1 -and $k -eq 2)) { 255, 190, 190 } elseif ($r -gt 2) { 190, 20, 28 } else { 240, 44, 48 } } else { 52, 44, 48 }
        Fill-Box ($x + $k) ($y + $r) 1 1 $c } }
}
function Show-Hearts($s, $downSince) {
    Clear-Face $null; for ($y = 0; $y -lt 64; $y += 8) { for ($x = 0; $x -lt 64; $x += 8) { Draw-Block $x $y $false } }; Fill-Shade 0 0 64 64 (8, 8, 12) 0.72
    $name = Get-Name; $f = if ((Get-Width $name $Mid) -le 60) { $Mid } else { $Small }; $name = Limit-Name $name $f 60; Write-Clear $name (32 - [Math]::Floor((Get-Width $name $f) / 2)) $(if ($f -eq $Mid) { 3 } else { 4 }) $f (255, 255, 255)
    if ($downSince) { foreach ($i in 0..9) { Draw-Heart (3 + ($i % 5) * 12) (38 + [Math]::Floor($i / 5) * 9) 0 }; Write-Fit2 'OFFLINE' 15 (255, 90, 90); $t = Get-Since $downSince; Write-Clear $t (32 - [Math]::Floor((Get-Width $t $Small) / 2)) 27 $Small (220, 200, 200); return }
    if (-not $s) { Write-Fit2 'LOADING' 22 (255, 255, 255); return }
    $text = Format-Many $s.Online; $scale = if ((Get-Width $text $Big) -le 22) { 2 } else { 1 }; $most = "/$(Format-Many $s.Max)"; $wide = ((Get-Width $text $Big) + 1) * $scale; $all = $wide + 1 + (Get-Width $most $Mid); $x = [Math]::Max(1, 32 - [Math]::Floor($all / 2))
    Write-Clear $text $x $(if ($scale -eq 2) { 14 } else { 18 }) $Big (255, 255, 255) $scale; if ($x + $all -le 64) { Write-Clear $most ($x + $wide + 1) $(if ($scale -eq 2) { 21 } else { 18 }) $Mid (190, 196, 206) }
    $part = if ($s.Max) { [Math]::Min(1.0, $s.Online / $s.Max) } else { 0.0 }; $halves = [int][Math]::Ceiling($part * 20)
    foreach ($i in 0..9) { Draw-Heart (3 + ($i % 5) * 12) (34 + [Math]::Floor($i / 5) * 9) ([Math]::Max(0, [Math]::Min(2, $halves - $i * 2))) }
    # the green bar under it: now, compared with the busiest moment of the last 12 hours
    $top = 1; foreach ($e in $script:Seen) { $top = [Math]::Max($top, $e[1]) }; $long = [int][Math]::Round(58 * [Math]::Min(1.0, $s.Online / $top))
    Fill-Round 2 54 60 5 (18, 24, 14); if ($long) { Fill-Box 3 55 $long 3 (126, 236, 60); Fill-Box 3 55 $long 1 (190, 255, 130) }; for ($x = 8; $x -lt 60; $x += 6) { Fill-Box $x 55 1 3 (40, 60, 24) }
}
function Show-Server($s, $downSince) {
    if ($Style -eq 'world') { Show-World $s $downSince; Save-Face $env:FACE_OUTPUT; return }
    if ($Style -eq 'hearts') { Show-Hearts $s $downSince; Save-Face $env:FACE_OUTPUT; return }
    Show-Head
    if ($downSince) {
        Fill-Box 0 26 64 24 (80, 14, 18); Write-Middle 'OFFLINE' 30 $Big $White
        $m = [int][Math]::Floor(([datetime]::UtcNow - $downSince).TotalMinutes); $for = if ($m -ge 120) { "$([Math]::Floor($m / 60)) HOURS" } elseif ($m -lt 1) { 'JUST NOW' } else { "$m MIN" }
        Write-Middle $for 41 $Small $Red
    } elseif ($s) {
        $n = Format-Many $s.Online; $color = if ($s.Online) { $White } else { $Muted }; $scale = if ((Get-Width $n $Big) -le 20) { 2 } else { 1 }
        Write-Text $n 2 $(if ($scale -eq 2) { 25 } else { 29 }) $Big $color $scale; $x = 2 + ((Get-Width $n $Big) + 1) * $scale + 1
        Write-Text $(if ($x -le 38) { 'ONLINE' } else { 'ON' }) $x 26 $Small $(if ($s.Online) { $Green } else { $Muted }); $most = "OF $(Format-Many $s.Max)"; if ((Get-Width $most $Small) -gt 62 - $x) { $most = $most.Replace('OF ', '/') }; if ((Get-Width $most $Small) -le 63 - $x) { Write-Text $most $x 33 $Small $Muted }
        # the last 12 hours, one column per 12 minutes
        $slot = [long][Math]::Floor([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() / 720); $top = 4; foreach ($e in $script:Seen) { $top = [Math]::Max($top, $e[1]) }
        Fill-Box 2 57 60 1 (52, 66, 52)
        foreach ($e in $script:Seen) { $col = 61 - ($slot - $e[0]); $tall = [int][Math]::Ceiling($e[1] * 14 / $top); if ($col -ge 2 -and $tall -gt 0) { Fill-Box $col (57 - $tall) 1 $tall $Grass } }
        Write-Text '12H AGO' 2 59 $Small $Muted; Write-Right 'NOW' 61 59 $Small $Muted
    } else { Write-Middle 'ASKING THE' 34 $Small $Muted; Write-Middle 'SERVER' 42 $Small $Muted }
    Save-Face $env:FACE_OUTPUT
}
function Send-News([string]$news, [string]$line, $c) {
    if (-not $PopUps) { return }
    Show-Head; Fill-Box 0 26 64 27 $c; Write-Middle $news 31 $Big $White; Write-Middle $line 43 $Small $White; Send-Alert
}

# ---------------- RUN ----------------
if (-not $Server) { Show-SetUp 'MINECRAFT' $Grass 'SERVER ADDRESS'; Wait-ForHelp 'Type the address of a Minecraft server under Set up.' }
$last = $null; $lost = $null; $down = $false
Show-Server $null $null
while ($true) {
    $next = [datetime]::UtcNow.AddSeconds($CheckEvery)
    try {
        $s = Get-ServerStatus; Read-Icon $s.Icon
        if ($down -and $last) { $m = [Math]::Max(1, [int]([datetime]::UtcNow - $lost).TotalMinutes); Send-News 'BACK UP' "AFTER $m MIN" (16, 90, 40) }
        $down = $false; $lost = $null; $last = $s
        Add-Seen $s.Online; Show-Server $s $null; Write-Output 'ok'
    } catch {
        if (-not (Test-Internet)) { Write-Output "problem: This PC has no internet, so the server can't be checked."; $lost = $null }
        else {
            if (-not $lost) { $lost = [datetime]::UtcNow }
            if (-not $down -and ([datetime]::UtcNow - $lost).TotalSeconds -ge $DownAfter) {
                $down = $true
                if ($last) { Write-Output "problem: $Server does not answer."; Send-News 'DOWN' 'NO ANSWER' (150, 20, 30) }
                else { Write-Output "problem: $Server does not answer. Check the address under Set up. Bedrock servers can't be shown." }
            }
            if (-not $down) { $next = [datetime]::UtcNow.AddSeconds([Math]::Min(15, $CheckEvery)) }
        }
    }
    if ($lost) { Show-Server $last $(if ($down) { $lost }) }
    while ([datetime]::UtcNow -lt $next) { Start-Sleep -Milliseconds 500 }
}
