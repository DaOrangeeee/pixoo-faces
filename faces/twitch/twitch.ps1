# Twitch chat for the Pixoo Faces app.
# Reads the public chat of one channel the way a visitor without an account does. It can't write anything.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Channel = (Get-Setting 'CHANNEL' '').ToLowerInvariant() -replace '^.*twitch\.tv/', '' -replace '[/?].*$', '' -replace '^[@#]', ''
$PopUp = Get-Setting 'POPUPS' 'none'        # 'none', 'mentions' (messages with the word below) or 'all'
$Word = (Get-Setting 'WORD' $Channel).TrimStart('@')
$PopUpEvery = 10                            # seconds. Messages in between are counted on the next pop-up

$BarColor = 100, 65, 165
. "$PSScriptRoot\..\_shared\chat.ps1"
$Test = $env:PIXOO_FACE_TEST -match '^http://127\.0\.0\.1:(\d+)$'; $TestPort = if ($Test) { [int]$Matches[1] } else { 0 }
if ($Test) { $PopUpEvery = 1 }
$script:NoJoin = 0      # a slow answer is not a wrong name, so it asks a few times
$JoinWait = if ($Test) { 2 } else { 15 }
$Quiet = if ($Test) { 3 } else { 240 }                  # seconds without a word before asking whether the line still works

# ---------------- READING CHAT ----------------
function Send-Line([string]$text) { $b = [Text.Encoding]::UTF8.GetBytes("$text`r`n"); $script:Line.Write($b, 0, $b.Length) }
function Read-Tag([string]$tags, [string]$name) { if ($tags -match "(?:^|;)$name=([^;]*)") { return $Matches[1].Replace('\s', ' ').Replace('\:', ';').Replace('\\', '\') }; return '' }
function Read-ChatLine([string]$tags, [string]$nick, [string]$text) {
    if ($text -match '^\x01ACTION (.*)\x01$') { $text = $Matches[1] }
    $words = Get-Readable $text; if (-not $words) { return }
    $name = Read-Tag $tags 'display-name'; if (-not $name) { $name = $nick }
    $hex = Read-Tag $tags 'color'; $user = Read-Tag $tags 'user-id'
    $color = if ($hex -match '^#[0-9A-Fa-f]{6}$') { Get-Bright @(1, 3, 5 | ForEach-Object { [Convert]::ToInt32($hex.Substring($_, 2), 16) }) } else { Get-NameColor $nick }
    $m = @{ Id = (Read-Tag $tags 'id'); UserId = $user; Name = $name; Color = $color; Text = $words; Time = [DateTimeOffset]::Now; Where = "#$Channel"; Picture = '' }
    $script:Latest = @(@($script:Latest) + $m | Select-Object -Last $KeepLast); $script:Changed = $true
    if ($PopUp -eq 'all' -or ($PopUp -eq 'mentions' -and (Test-Mention $text $Word))) { [void]$script:Waiting.Add($m) }
}
function Remove-Messages($which) {
    $left = @($script:Latest | Where-Object { -not (& $which $_) }); if ($left.Count -ne $script:Latest.Count) { $script:Latest = $left; $script:Changed = $true }
    $script:Waiting = [Collections.ArrayList]@($script:Waiting | Where-Object { -not (& $which $_) })
}
function Read-Line([string]$line) {
    # one line of the chat protocol: @tags :sender COMMAND #channel :text
    if ($line -notmatch '^(?:@(\S+) )?(?::(\S+) )?(\S+) ?(.*)$') { return }
    $tags = [string]$Matches[1]; $from = [string]$Matches[2]; $command = $Matches[3]; $rest = [string]$Matches[4]
    $text = ''; $at = $rest.IndexOf(' :'); if ($at -ge 0) { $text = $rest.Substring($at + 2) } elseif ($rest.StartsWith(':')) { $text = $rest.Substring(1) }
    switch ($command) {
        'PRIVMSG' { Read-ChatLine $tags ($from -replace '!.*$', '') $text }
        'PING' { Send-Line "PONG $rest" }
        'ROOMSTATE' { if (-not $script:Joined) { $script:Joined = $true; $script:NoJoin = 0; $script:Failures = 0; Write-Output 'ok' } }
        'CLEARMSG' { $id = Read-Tag $tags 'target-msg-id'; Remove-Messages { param($m) $m.Id -eq $id } }
        'CLEARCHAT' { $id = Read-Tag $tags 'target-user-id'; Remove-Messages { param($m) -not $id -or $m.UserId -eq $id } }
        'NOTICE' { if ((Read-Tag $tags 'msg-id') -match 'suspended|banned|tos') { throw "STOP:Twitch has closed the channel $Channel." } }
        'RECONNECT' { throw 'Twitch asked to connect again.' }
    }
}
function Start-Chat {
    # one connection, until it ends
    $script:Joined = $false; $script:Tcp = New-Object Net.Sockets.TcpClient
    $place = if ($Test) { '127.0.0.1' } else { 'irc.chat.twitch.tv' }; $port = if ($Test) { $TestPort } else { 6697 }
    if (-not $script:Tcp.ConnectAsync($place, $port).Wait(15000)) { throw 'no answer' }
    $script:Line = $script:Tcp.GetStream()
    if (-not $Test) { $tls = New-Object Net.Security.SslStream $script:Line; $tls.AuthenticateAsClient($place, $null, [Security.Authentication.SslProtocols]::Tls12, $true); $script:Line = $tls }
    $script:Line.WriteTimeout = 10000
    Send-Line 'CAP REQ :twitch.tv/tags twitch.tv/commands'
    Send-Line "NICK justinfan$(Get-Random -Minimum 10000 -Maximum 99999)"
    Send-Line "JOIN #$Channel"
    $since = [datetime]::UtcNow; $heard = $since; $asked = $false
    $buffer = New-Object byte[] 32768; $chars = New-Object char[] 32768; $decoder = [Text.Encoding]::UTF8.GetDecoder(); $kept = ''
    $get = $script:Line.ReadAsync($buffer, 0, $buffer.Length)
    while ($true) {
        if ($get.Wait(100)) {
            if ($get.Result -le 0) { throw 'closed' }
            $heard = [datetime]::UtcNow; $asked = $false
            $kept += New-Object string ($chars, 0, $decoder.GetChars($buffer, 0, $get.Result, $chars, 0))
            $lines = $kept -split "`r?`n"; $kept = $lines[-1]
            for ($i = 0; $i -lt $lines.Length - 1; $i++) { if ($lines[$i]) { Read-Line $lines[$i] } }
            $get = $script:Line.ReadAsync($buffer, 0, $buffer.Length)
        }
        $now = [datetime]::UtcNow
        if (-not $script:Joined -and ($now - $since).TotalSeconds -gt $JoinWait) { if (++$script:NoJoin -lt 3) { throw 'Twitch did not answer.' }; throw "STOP:Twitch has no channel named $Channel. Check the name under Set up." }
        if (($now - $heard).TotalSeconds -gt $Quiet) { if ($asked) { throw 'gone quiet' }; $asked = $true; $heard = $now.AddSeconds(15 - $Quiet); if ($Test) { $heard = $now.AddSeconds(-1) }; Send-Line 'PING :pixoo' }      # for example after the PC slept
        # a busy chat brings many messages a second: draw at most about once a second
        if ($script:Changed -and $now -ge $script:NextDraw) { $script:Changed = $false; $script:NextDraw = $now.AddMilliseconds(1100); Show-Latest "#$Channel" ('WAITING FOR', 'CHAT') }
        Send-Waiting
    }
}

# ---------------- RUN ----------------
if (-not $Channel) { Show-SetUp 'TWITCH CHAT' $BarColor 'CHANNEL NAME'; Wait-ForHelp 'Type the name of a Twitch channel under Set up.' }
if ($Channel -notmatch '^\w{1,25}$') { Show-SetUp 'TWITCH CHAT' $BarColor 'CHANNEL NAME'; Wait-ForHelp "'$Channel' can't be a Twitch channel. Type only the name from its address, like twitch.tv/name." }
$script:Failures = 0; $script:Changed = $false; $script:NextDraw = [datetime]::MinValue; $script:Tcp = $null
Show-Latest "#$Channel" ('WAITING FOR', 'CHAT')
while ($true) {
    try { Start-Chat }
    catch { $why = $_.Exception.GetBaseException().Message; if ($why -like 'STOP:*') { Show-Notice 'TWITCH CHAT' $BarColor ('NO SUCH', 'CHANNEL'); Wait-ForHelp $why.Substring(5) } }
    finally { if ($script:Tcp) { $script:Tcp.Close() } }
    $script:Failures++
    if ($script:Failures -ge 3) { Write-Output "problem: Can't reach Twitch. Trying again by itself." }
    Start-Sleep -Seconds (@(1, 2, 5, 15, 30, 60)[[Math]::Min($script:Failures - 1, 5)])
}
