# YouTube live chat for the Pixoo Faces app.
# Shows the newest chat messages while a channel is live. Needs a free Google API key, see READ ME.txt beside this file.
# Google gives each key 10,000 units a day. Looking for a live video costs 3 units, reading the chat 5.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$Source = Get-Setting 'CHANNEL' ''          # @handle, or a link to a channel or video
$PopUp = Get-Setting 'POPUPS' 'none'        # 'none', 'mentions' (messages with the word below) or 'all'
$Word = (Get-Setting 'WORD' '').TrimStart('@')
$PopUpEvery = 10                            # seconds. Messages in between are counted on the next pop-up

$BarColor = 200, 20, 30
. "$PSScriptRoot\..\_shared\chat.ps1"
$Key = ([string]$env:YOUTUBE_KEY).Trim()
$Api = 'https://www.googleapis.com/youtube/v3'; $ChatEvery = 10; $LookEvery = 300; $Pause = 60
if ($TestWeb) { $Api = $TestWeb; $ChatEvery = 1; $LookEvery = 2; $Pause = 1; $PopUpEvery = 1 }

# ---------------- ASKING YOUTUBE ----------------
function Get-YouTube([string]$path) {
    try { return Get-Feed "$Api/$path&key=$([Uri]::EscapeDataString($Key))" }
    catch {
        $b = $script:WebBody; $code = $script:WebCode
        if ($code -eq 0) { throw 'OFFLINE' }
        if ($b -match 'API_KEY_INVALID|keyInvalid|API key not valid|API key expired') { throw 'STOP:Google says the API key is wrong. Choose Set up in the menu of this face and paste it again.' }
        if ($b -match 'quotaExceeded|dailyLimitExceeded') { throw 'QUOTA' }
        if ($b -match 'accessNotConfigured|SERVICE_DISABLED|has not been used in project') { throw 'STOP:Turn on YouTube Data API v3 for your Google project. The guide of this face shows where. Then show this face again.' }
        if ($b -match 'API_KEY_[A-Z_]*BLOCKED|ipRefererBlocked') { throw 'STOP:Your Google API key is limited to other uses. Allow it to use YouTube Data API v3, then show this face again.' }
        if ($path -like 'liveChat/*' -and $b -match 'liveChat(Ended|NotFound|Disabled)') { throw 'ENDED' }
        throw "error $code"
    }
}
$script:Title = 'YOUTUBE'; $script:Uploads = ''; $script:Video = ''
function Find-Channel {
    # turns the setting into a video, or into the list of a channel's uploads (live videos are in it too)
    if ($Source -match '(?:[?&]v=|youtu\.be/|/live/|/shorts/|/embed/)([\w-]{11})(?![\w-])') { $script:Video = $Matches[1]; return }
    $ask = if ($Source -match '(?:^|/)(UC[\w-]{22})') { "id=$($Matches[1])" }
        elseif ($Source -match '/user/([^/?#\s]+)') { "forUsername=$([Uri]::EscapeDataString([Uri]::UnescapeDataString($Matches[1])))" }
        else { $n = $Source -replace '^.*youtube\.com/(c/)?', '' -replace '[/?#].*$', '' -replace '^@', ''; "forHandle=$([Uri]::EscapeDataString('@' + [Uri]::UnescapeDataString($n)))" }
    $a = Get-YouTube "channels?part=snippet,contentDetails&$ask"; $c = @($a.items | Where-Object { $_ }) | Select-Object -First 1
    if (-not $c) { throw "STOP:YouTube has no channel '$Source'. Check it under Set up." }
    $script:Title = [string]$c.snippet.title; $script:Uploads = [string]$c.contentDetails.relatedPlaylists.uploads
}
function Find-Chat {
    # the chat of the video that is live now, or nothing
    if ($script:Video) { $ids = $script:Video }
    else {
        try { $a = Get-YouTube "playlistItems?part=contentDetails&maxResults=50&playlistId=$($script:Uploads)" } catch { if ("$_" -eq 'error 404') { return '' }; throw }      # a channel without videos
        $ids = @($a.items | Where-Object { $_ } | ForEach-Object { $_.contentDetails.videoId }) -join ','; if (-not $ids) { return '' }
    }
    $a = Get-YouTube "videos?part=snippet,liveStreamingDetails&id=$ids"; $all = @($a.items | Where-Object { $_ })
    if ($script:Video) { if (-not $all.Count) { throw 'STOP:YouTube does not know this video. Check the link under Set up.' }; $script:Title = [string]$all[0].snippet.channelTitle }
    foreach ($v in $all) { if ($v.snippet.liveBroadcastContent -eq 'live' -and $v.liveStreamingDetails.activeLiveChatId) { return [string]$v.liveStreamingDetails.activeLiveChatId } }
    return ''
}
function Read-Chat {
    # the next page of messages. Returns the seconds to wait before the one after it
    $page = if ($script:Page) { "&pageToken=$([Uri]::EscapeDataString($script:Page))" } else { '' }
    $a = Get-YouTube "liveChat/messages?part=id,snippet,authorDetails&maxResults=200&liveChatId=$([Uri]::EscapeDataString($script:Chat))$page"
    $first = -not $script:Page; $script:Page = [string]$a.nextPageToken; $changed = $false
    foreach ($i in @($a.items)) {
        if (-not $i) { continue }; $s = $i.snippet
        switch ([string]$s.type) {
            'messageDeletedEvent' { $gone = [string]$s.messageDeletedDetails.deletedMessageId; $script:Latest = @($script:Latest | Where-Object { $_.Id -ne $gone }); $script:Waiting = [Collections.ArrayList]@($script:Waiting | Where-Object { $_.Id -ne $gone }); $changed = $true; continue }
            'userBannedEvent' { $gone = [string]$s.userBannedDetails.bannedUserDetails.channelId; $script:Latest = @($script:Latest | Where-Object { $_.UserId -ne $gone }); $script:Waiting = [Collections.ArrayList]@($script:Waiting | Where-Object { $_.UserId -ne $gone }); $changed = $true; continue }
            'chatEndedEvent' { throw 'ENDED' }
        }
        $words = Get-Readable ([string]$s.displayMessage); if (-not $words -or -not $i.authorDetails) { continue }
        $sent = [DateTimeOffset]::Parse([string]$s.publishedAt, $Inv); $id = [string]$i.authorDetails.channelId
        $m = @{ Id = [string]$i.id; UserId = $id; Name = ([string]$i.authorDetails.displayName).TrimStart('@'); Color = (Get-NameColor $id); Text = $words; Time = $sent; Where = $script:Title; Picture = [string]$i.authorDetails.profileImageUrl }
        $script:Latest = @(@($script:Latest) + $m | Select-Object -Last $KeepLast); $changed = $true
        if (-not $first -and ([DateTimeOffset]::Now - $sent).TotalSeconds -lt 120 -and ($PopUp -eq 'all' -or ($PopUp -eq 'mentions' -and $Word -and (Test-Mention $words $Word)))) { [void]$script:Waiting.Add($m) }
    }
    if ($changed -or $first) { Show-Latest $script:Title ('LIVE NOW', 'WAITING FOR CHAT') }
    if ($a.offlineAt) { throw 'ENDED' }
    return [Math]::Max($ChatEvery, [int]$a.pollingIntervalMillis / 1000)
}
function Wait-Seconds($n) { $until = [datetime]::UtcNow.AddSeconds($n); while ([datetime]::UtcNow -lt $until) { Send-Waiting; Start-Sleep -Milliseconds 250 } }

# ---------------- RUN ----------------
if (-not $Key) { Show-SetUp 'YOUTUBE CHAT' $BarColor 'GOOGLE KEY'; Wait-ForHelp 'This face needs a free Google API key. The guide of this face shows how to get one.' }
if (-not $Source) { Show-SetUp 'YOUTUBE CHAT' $BarColor 'CHANNEL'; Wait-ForHelp 'Type a YouTube channel or video link under Set up.' }
$script:Chat = ''; $script:Page = ''; $script:Shown = ''; $script:Failures = 0; $known = $false
$needsWord = $PopUp -eq 'mentions' -and -not $Word
function Show-Once([string]$key, [string]$title, [string[]]$lines) { if ($script:Shown -ne $key) { Show-Notice $title $BarColor $lines; $script:Shown = $key } }
Show-Notice 'YOUTUBE' $BarColor ('LOOKING', 'FOR LIVE CHAT')
while ($true) {
    try {
        if (-not $known) { Find-Channel; $known = $true }
        if (-not $script:Chat) {
            $script:Chat = Find-Chat
            if ($script:Chat) { $script:Page = ''; $script:Latest = @(); $script:Shown = 'live' }
            else { Show-Once 'off' $script:Title ('NOT LIVE', 'RIGHT NOW') }
        }
        $wait = if ($script:Chat) { Read-Chat } else { $LookEvery }
        $script:Failures = 0
        if ($needsWord) { Write-Output 'problem: To pop up only for messages with your word, type the word under Set up.' } else { Write-Output 'ok' }
    } catch {
        $why = $_.Exception.GetBaseException().Message; $wait = $Pause
        if ($why -like 'STOP:*') { Show-Notice 'YOUTUBE' $BarColor ('NEEDS', 'YOUR HELP'); Wait-ForHelp $why.Substring(5) }
        elseif ($why -eq 'ENDED') { $script:Chat = ''; $script:Waiting.Clear(); Show-Once 'off' $script:Title ('NOT LIVE', 'RIGHT NOW'); Write-Output 'ok'; $wait = $LookEvery }
        elseif ($why -eq 'QUOTA') {
            # the free amount starts again at midnight in California
            $zone = [TimeZoneInfo]::FindSystemTimeZoneById('Pacific Standard Time'); $there = [TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow, $zone)
            $again = [TimeZoneInfo]::ConvertTimeToUtc([datetime]::SpecifyKind($there.Date.AddDays(1).AddMinutes(2), 'Unspecified'), $zone); $at = Format-Time $again.AddMinutes(-2).ToLocalTime() $true
            Show-Once 'quota' $script:Title ('FREE LIMIT', 'USED UP', "BACK $at"); $wait = if ($TestWeb) { 2 } else { ($again - [datetime]::UtcNow).TotalSeconds }
            Write-Output "problem: Today's free YouTube allowance is used up. Chat comes back by itself at $at."
        } else { $script:Failures++; if ($script:Failures -ge 3) { Write-Output "problem: Can't reach YouTube. Trying again by itself." }; $wait = [Math]::Min(5, $script:Failures) * $Pause / 2 }
    }
    Wait-Seconds $wait
}
