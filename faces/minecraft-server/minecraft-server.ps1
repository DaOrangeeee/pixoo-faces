# A Minecraft server's players for the Pixoo Faces app.
# Asks the server for its public player count, the same way the game's server list does. Java Edition only.
# With "Run in background" on, it pops up when the server goes down and when it is back.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Server = (Get-Setting 'SERVER' '') -replace '^\w+://', '' -replace '[/\s].*$', ''
$Title = Get-Setting 'TITLE' ''
$PopUps = (Get-Setting 'POPUPS' '1') -eq '1'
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
function Show-Server($s, $downSince) {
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
