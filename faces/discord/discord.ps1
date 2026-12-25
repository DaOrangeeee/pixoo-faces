# Discord messages for the Pixoo Faces app.
# While this face is on, it shows the newest messages. With "Run in background" on, new ones pop up over any face.
# Setup is in READ ME.txt beside this file. The bot only reads. It never writes anything on Discord.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Channels = Get-Setting 'CHANNELS' ''              # like 'general, announcements'. Empty means every channel the bot can see
$PopUp = Get-Setting 'POPUPS' 'all'                # 'all', 'mentions' (only messages that mention you or everyone) or 'none'
$MyName = Get-Setting 'MYNAME' ''                  # needed for 'mentions'
$ShowBots = (Get-Setting 'SHOWBOTS' '0') -eq '1'
$PopUpEvery = Get-Number 'GAP' 10 1 3600           # seconds. Messages in between are counted on the next pop-up

$Api = 'https://discord.com/api/v10'
if ($env:PIXOO_DISCORD_TEST -match '^http://127\.0\.0\.1:\d+$') { $Api = $env:PIXOO_DISCORD_TEST }     # automated tests on this PC
$Token = ([string]$env:DISCORD_TOKEN).Trim() -replace '^Bot\s+', ''
$None = [Threading.CancellationToken]::None
$Blurple = 88, 101, 242; $BarColor = $Blurple
. "$PSScriptRoot\..\_shared\chat.ps1"

# ---------------- MESSAGES ----------------
$script:Places = @{}        # channel id -> name, server and newest message

$Wanted = @($Channels -split ',' | ForEach-Object { $_.Trim().TrimStart('#').ToLowerInvariant() } | Where-Object { $_ })
function Test-Channel([string]$id) {
    if (-not $Wanted.Count) { return $true }
    $p = $script:Places[$id]; if (-not $p) { return $false }
    if ($Wanted -contains $p.Name) { return $true }
    $up = $script:Places[[string]$p.Parent]; return ($up -and $up.Thread -ne $true -and $p.Thread -and $Wanted -contains $up.Name)
}
function Add-Place($c, [string]$server, $thread) {
    $script:Places[[string]$c.id] = @{ Id = [string]$c.id; Name = ([string]$c.name).ToLowerInvariant(); Server = $server; Type = [int]$c.type; Last = [string]$c.last_message_id; Parent = [string]$c.parent_id; Thread = $thread }
}
function Get-Sent([string]$id) { return [DateTimeOffset]::FromUnixTimeMilliseconds((([long]$id) -shr 22) + 1420070400000) }
function Get-Words($m) {
    # what the message says, without Discord's codes
    $t = [string]$m.content
    foreach ($u in @($m.mentions)) { if ($u) { $n = $u.global_name; if (-not $n) { $n = $u.username }; $t = $t -replace "<@!?$([regex]::Escape([string]$u.id))>", "@$n".Replace('$', '$$') } }
    $t = [regex]::Replace($t, '<#(\d+)>', { param($x) $p = $script:Places[$x.Groups[1].Value]; if ($p) { '#' + $p.Name } else { '#channel' } })
    $t = $t -replace '<@&\d+>', '@role' -replace '<a?:(\w+):\d+>', ':$1:' -replace '<t:\d+(:\w)?>', '(time)' -replace '\|\|.+?\|\|', '(spoiler)'
    $t = $t -replace 'https?://(?:www\.)?([^/\s>]+)\S*', '$1' -replace '```\w*', ' ' -replace '(\*\*|__|~~|`)', '' -replace '(?m)^(>+|#+|-) ', ''
    $plain = ($t -replace '[\uD800-\uDFFF\u200B-\u200F\uFE00-\uFE0F\u2600-\u27BF]', '' -replace '\s+', ' ').Trim()
    if (-not $plain) {
        if (@($m.attachments).Where({ $_ }).Count) { $k = [string]@($m.attachments)[0].content_type; if ($k -like 'video*') { return '(video)' } elseif ($k -like 'image*') { return '(picture)' } else { return '(file)' } }
        if (@($m.sticker_items).Where({ $_ }).Count) { return '(sticker)' }
        if ($m.poll) { return '(poll)' }
        if (@($m.embeds).Where({ $_ }).Count) { $e = @($m.embeds)[0]; if ($e.title) { return [string]$e.title } elseif ($e.description) { return [string]$e.description }; return '(link)' }
        if ($t.Trim()) { return '(emoji)' }
        return '(message)'
    }
    return $plain
}
function Read-Message($m) {
    $a = $m.author; $name = $null
    if ($m.member -and $m.member.nick) { $name = $m.member.nick }; if (-not $name) { $name = $a.global_name }; if (-not $name) { $name = $a.username }
    $p = $script:Places[[string]$m.channel_id]; $where = if ($p) { '#' + $p.Name } else { '' }
    $face = if ([string]$a.avatar -match '^\w+$' -and $Api -like 'https://discord.com/*') { "https://cdn.discordapp.com/avatars/$($a.id)/$($a.avatar).png?size=64" } else { '' }
    return @{ Id = [string]$m.id; Where = $where; Name = [string]$name; UserId = [string]$a.id; Picture = $face; Color = (Get-NameColor $a.id); Text = (Get-Words $m); Time = (Get-Sent $m.id) }
}
function Test-Wanted($m) {
    if (@(0, 19, 20, 23) -notcontains [int]$m.type) { return $false }        # not "X joined" and the like
    if (-not $m.author) { return $false }
    if (-not $ShowBots -and ($m.author.bot -or $m.webhook_id)) { return $false }
    return (Test-Channel $m.channel_id)
}
function Test-PopUp($m) {
    if ($PopUp -eq 'none') { return $false }
    if (((Get-Date).ToUniversalTime() - (Get-Sent $m.id).UtcDateTime).TotalSeconds -gt 120) { return $false }      # caught up after a break
    if ($PopUp -ne 'mentions') { return $true }
    if ($m.mention_everyone) { return $true }
    return [bool]($MyName -and @($m.mentions | Where-Object { $_ -and $_.username -eq $MyName.Trim().TrimStart('@') }).Count)
}
function Show-Newest { $t = 'DISCORD'; if ($script:Latest.Count -and $script:Latest[-1].Where) { $t = $script:Latest[-1].Where }; Show-Latest $t }

# ---------------- TALKING TO DISCORD ----------------
$Agent = 'DiscordBot (https://github.com/DaOrangeeee/pixoo-faces, 1.0)'
function Get-Discord([string]$path) {
    for ($try = 0; ; $try++) {
        $q = [Net.WebRequest]::Create($Api + $path); $q.Timeout = 15000; $q.UserAgent = $Agent; $q.Headers['Authorization'] = "Bot $Token"
        try { $r = $q.GetResponse(); $s = New-Object IO.StreamReader $r.GetResponseStream(); $t = $s.ReadToEnd(); $s.Close(); return $Json.DeserializeObject($t) }
        catch [Net.WebException] {
            $a = $_.Exception.Response; if (-not $a) { throw }
            $code = [int]$a.StatusCode; $wait = 0.0; [void][double]::TryParse([string]$a.Headers['Retry-After'], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$wait); $a.Close()
            if ($code -eq 429 -and $try -lt 3) { Start-Sleep -Seconds ([Math]::Min(60, [Math]::Ceiling($wait) + 1)); continue }
            if ($code -eq 401) { throw 'STOP:Discord says the token is wrong. Choose Set up in the menu of this face and paste it again.' }
            throw "Discord answered with error $code."
        }
    }
}
function Send-Gateway($o) {
    $b = [Text.Encoding]::UTF8.GetBytes($Json.Serialize($o))
    if (-not $script:Ws.SendAsync((New-Object 'ArraySegment[byte]' (, $b)), 'Text', $true, $None).Wait(10000)) { throw 'Discord stopped answering.' }
}
function Read-History {
    # the newest messages from before the start, from the channels that were used last
    $script:LoadAt = $null; $all = @(); $tries = 0
    $places = @($script:Places.Values | Where-Object { @(0, 5) -contains $_.Type -and $_.Last -and (Test-Channel $_.Id) } | Sort-Object { [decimal]$_.Last } -Descending)
    foreach ($p in $places) {
        if ($tries -ge 5) { break }; $tries++
        try { $all += @(Get-Discord "/channels/$($p.Id)/messages?limit=10" | Where-Object { $_ -and (Test-Wanted $_) } | ForEach-Object { Read-Message $_ }) }
        catch { if ("$_" -like 'STOP:*') { throw } }        # a channel the bot may not read
    }
    $have = @{}; foreach ($m in $all + $script:Latest) { $have[$m.Id] = $m }
    $script:Latest = @($have.Values | Sort-Object { [decimal]$_.Id } | Select-Object -Last $KeepLast)
    Show-Newest
    if ($Wanted.Count -and -not @($script:Places.Values | Where-Object { Test-Channel $_.Id }).Count) { Write-Output "problem: The bot sees no channel named $($Wanted -join ' or '). Check the names under Set up." }
    elseif ($PopUp -eq 'mentions' -and -not $MyName) { Write-Output 'problem: To pop up only for mentions, type your Discord username under Set up.' }
    else { Write-Output 'ok' }
}
function Read-Event([string]$kind, $d) {
    switch ($kind) {
        'READY' {
            $script:Session = [string]$d.session_id; $script:ResumeUrl = [string]$d.resume_gateway_url; $script:Failures = 0; $script:Places = @{}
            if (-not @($d.guilds).Where({ $_ }).Count) { Write-Output "problem: The bot isn't on a Discord server yet. Open its invite link and add it."; Show-Newest }
        }
        'RESUMED' { $script:Failures = 0; Write-Output 'ok' }
        'GUILD_CREATE' {
            foreach ($c in @($d.channels)) { if ($c) { Add-Place $c $d.name $false } }; foreach ($c in @($d.threads)) { if ($c) { Add-Place $c $d.name $true } }
            $script:LoadAt = [datetime]::UtcNow.AddMilliseconds(700)
        }
        { $_ -in 'CHANNEL_CREATE', 'CHANNEL_UPDATE' } { Add-Place $d '' $false }
        'THREAD_CREATE' { Add-Place $d '' $true }
        'MESSAGE_CREATE' {
            if (Test-Wanted $d) {
                $m = Read-Message $d
                if (-not @($script:Latest | Where-Object { $_.Id -eq $m.Id }).Count) {
                    if (Test-PopUp $d) { [void]$script:Waiting.Add($m); Send-Waiting }
                    $script:Latest = @(@($script:Latest) + $m | Select-Object -Last $KeepLast); Show-Newest
                }
            }
        }
        'MESSAGE_DELETE' {
            $script:Waiting = [Collections.ArrayList]@($script:Waiting | Where-Object { $_.Id -ne [string]$d.id })
            if (@($script:Latest | Where-Object { $_.Id -eq [string]$d.id }).Count) { $script:Latest = @($script:Latest | Where-Object { $_.Id -ne [string]$d.id }); Show-Newest }
        }
        'MESSAGE_UPDATE' {
            if ($d.author -and $null -ne $d.content) { foreach ($m in $script:Latest) { if ($m.Id -eq [string]$d.id) { $m.Text = Get-Words $d; Show-Newest } } }
        }
    }
}
function Start-Gateway {
    # one connection, until it ends. Returns Discord's closing code, 0 for a plain drop
    $resume = $script:Session -and $script:ResumeUrl
    if (-not $script:Gateway) { $script:Gateway = [string](Get-Discord '/gateway/bot').url }
    $url = if ($resume) { $script:ResumeUrl } else { $script:Gateway }
    $script:Ws = New-Object Net.WebSockets.ClientWebSocket
    if (-not $script:Ws.ConnectAsync([Uri]"$($url.TrimEnd('/'))/?v=10&encoding=json", $None).Wait(15000)) { throw 'Discord did not answer.' }
    $buffer = New-Object byte[] 65536; $seg = New-Object 'ArraySegment[byte]' (, $buffer); $text = New-Object IO.MemoryStream
    $beat = 0; $next = [datetime]::UtcNow.AddSeconds(30); $answered = $true
    $get = $script:Ws.ReceiveAsync($seg, $None)
    while ($true) {
        if ($get.Wait(100)) {
            $r = $get.Result
            if ($r.MessageType -eq 'Close') { return [int]$script:Ws.CloseStatus }
            $text.Write($buffer, 0, $r.Count)
            if ($r.EndOfMessage) {
                $p = $Json.DeserializeObject([Text.Encoding]::UTF8.GetString($text.GetBuffer(), 0, [int]$text.Length)); $text.SetLength(0)
                if ($null -ne $p.s) { $script:Seq = $p.s }
                switch ([int]$p.op) {
                    10 {
                        $beat = [int]$p.d.heartbeat_interval; $next = [datetime]::UtcNow.AddMilliseconds($beat * (Get-Random -Minimum 0.1 -Maximum 0.9))
                        if ($resume) { Send-Gateway @{ op = 6; d = @{ token = $Token; session_id = $script:Session; seq = $script:Seq } } }
                        else { Send-Gateway @{ op = 2; d = @{ token = $Token; intents = 33281; properties = @{ os = 'windows'; browser = 'pixoo-faces'; device = 'pixoo-faces' } } } }      # servers, messages and their text
                    }
                    0 { Read-Event ([string]$p.t) $p.d }
                    1 { Send-Gateway @{ op = 1; d = $script:Seq } }
                    7 { return 0 }
                    9 { if (-not $p.d) { $script:Session = $null }; Start-Sleep -Seconds 2; return 0 }
                    11 { $answered = $true }
                }
            }
            $get = $script:Ws.ReceiveAsync($seg, $None)
        }
        if ([datetime]::UtcNow -ge $next) {
            if (-not $answered -or -not $beat) { return 0 }         # gone quiet, for example after the PC slept
            $answered = $false; $next = [datetime]::UtcNow.AddMilliseconds($beat); Send-Gateway @{ op = 1; d = $script:Seq }
        }
        if ($script:LoadAt -and [datetime]::UtcNow -ge $script:LoadAt) { Read-History }
        Send-Waiting
    }
}

# ---------------- RUN ----------------
$script:Session = $null; $script:Seq = $null; $script:ResumeUrl = $null; $script:Gateway = $null; $script:LoadAt = $null; $script:Failures = 0; $script:Ws = $null
if (-not $Token) { Show-SetUp 'DISCORD' $Blurple 'BOT TOKEN'; Wait-ForHelp 'This face needs a free Discord bot. The guide of this face shows how to make one.' }
Show-Newest
while ($true) {
    $code = 0; $why = $null
    try { Start-Gateway | ForEach-Object { if ($_ -is [int]) { $code = $_ } else { $_ } } }
    catch { $why = $_.Exception.GetBaseException().Message; if ($why -like 'STOP:*') { Wait-ForHelp $why.Substring(5) } }
    finally { if ($script:Ws) { $script:Ws.Dispose() } }
    if ($code -eq 4004) { Wait-ForHelp 'Discord says the token is wrong. Choose Set up in the menu of this face and paste it again.' }
    if ($code -eq 4014) { Wait-ForHelp 'Turn on Message Content Intent on the Bot page of your Discord app, then choose Show again here.' }
    if (@(4010, 4011, 4012, 4013) -contains $code) { Wait-ForHelp "Discord refused the connection (code $code). This face may need an update." }
    if (@(4003, 4007, 4009) -contains $code) { $script:Session = $null }
    $script:Failures++
    if ($script:Failures -ge 3) { $script:Gateway = $null; $script:Session = $null; Write-Output "problem: Can't reach Discord. Trying again by itself." }
    Start-Sleep -Seconds (@(1, 2, 5, 15, 30, 60, 120)[[Math]::Min($script:Failures - 1, 6)])
}
