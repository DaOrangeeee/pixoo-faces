# Which of your favorite Twitch streamers are live, for the Pixoo Faces app. It asks decapi.me, a free helper for Twitch, so there is no account or key.
# With "Run in background" on, it pops up when somebody goes live.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'list'; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'       # list or spotlight
$Names = @((Get-Setting 'STREAMERS' '') -split '[,;\s]+' | ForEach-Object { ($_ -replace '^(https?://)?(www\.)?twitch\.tv/', '').Trim('@', '/').ToLowerInvariant() } | Where-Object { $_ -match '^\w{2,25}$' } | Select-Object -Unique -First 9)
$Purple = 145, 70, 255; $LiveRed = 255, 60, 80; $Feed = 'https://decapi.me/twitch'; $Every = 120; if ($TestWeb) { $Feed = "$TestWeb/twitch"; $Every = 1 }
if (-not $Names.Count) { Show-SetUp 'WHO IS LIVE' $Purple 'STREAMERS'; Wait-ForHelp 'Type the names of Twitch streamers under Set up, with commas between them.' }
$script:List = $null; $script:AskAt = [datetime]::MinValue; $script:Page = -1; $script:Was = $null
function Ask-Twitch([string]$what, [string]$n) { $t = (Get-Page "$Feed/$what/$n").Trim(); if ($t -match '^(Error|\[Error|An error|<)' -or $t.Length -gt 300) { throw 'no answer' }; return $t }
function Update-Live {
    $new = @(foreach ($n in $Names) { $t = Ask-Twitch 'uptime' $n; if ($t -match 'offline|not found|No user') { @{ Name = $n; Live = $false } } else {
        $m = 0; foreach ($p in [regex]::Matches($t, '(\d+) (day|hour|minute)')) { $m += [int]$p.Groups[1].Value * $(switch ($p.Groups[2].Value) { 'day' { 1440 } 'hour' { 60 } default { 1 } }) }; $game = ''; $eyes = 0; try { $game = Ask-Twitch 'game' $n; [void][int]::TryParse((Ask-Twitch 'viewercount' $n), [ref]$eyes) } catch { }; @{ Name = $n; Live = $true; Long = $m; Game = $game; Eyes = $eyes } } })
    $script:List = @($new | Sort-Object { if ($_.Live) { 0 } else { 1 } }, { - $_.Eyes })
}
function Format-Eyes([int]$n) { if ($n -ge 100000) { return "$([Math]::Floor($n / 1000))K" }; if ($n -ge 1000) { return ([Math]::Floor($n / 100) / 10).ToString('0.0', $Inv) + 'K' }; return [string]$n }
function Format-Long([int]$m) { if ($m -ge 60) { return "$([Math]::Floor($m / 60))H $($m % 60)M" }; return "$m MIN" }
function Show-Spot($s, [bool]$new, [int]$page, [int]$pages) {
    Clear-Face $null; Fill-Down 0 0 64 64 (100, 50, 200) (24, 10, 60); foreach ($k in 0..5) { Draw-Line (32) 26 (32 + [Math]::Cos($k * 1.047 + 0.3) * 60) (26 + [Math]::Sin($k * 1.047 + 0.3) * 60) 5 (112, 62, 214) }
    Draw-Art ('.wwwwwwww.', 'wppppppppw', 'wppwppwppw', 'wppwppwppw', 'wppwppwppw', 'wppppppppw', 'wppppppppw', '.wwwpwwww.', '...wpw....', '...ww.....') 22 11 @{ w = $White; p = $Purple } 2
    $t = if ($new) { 'NOW LIVE' } else { 'LIVE' }; $w = (Get-Width $t $Small) + 9; $x = [int](32 - $w / 2); Fill-Round $x 1 $w 9 $LiveRed; Fill-Disc ($x + 4) 5 1.2 $White; Write-Text $t ($x + 8) 3 $Small $White
    $n = Get-Plain $s.Name; $f = if ((Get-Width $n $Mid) -le 62) { $Mid } else { $Small }; $n = Limit-Text $n $f 62; Write-Clear $n (Get-Middle $n $f) 34 $f $White; $g = Limit-Name (Get-Plain $s.Game) $Small 62; Write-Clear $g (Get-Middle $g $Small) 44 $Small (190, 200, 255); $t = "$(Format-Eyes $s.Eyes) WATCHING"; if (-not $s.Eyes) { $t = Format-Long $s.Long }; Write-Clear $t (Get-Middle $t $Small) 53 $Small $Yellow
    if ($pages -gt 1) { $x = 33 - $pages * 2; for ($k = 0; $k -lt $pages; $k++) { Fill-Box ($x + $k * 4) 62 2 1 $(if ($k -eq $page) { $White } else { 130, 90, 220 }) } }
}
function Show-Streamers($list, [int]$page) {
    Clear-Face (14, 12, 26); $on = @($list | Where-Object { $_.Live }).Count; Show-Bar 'TWITCH' "$on LIVE" $Purple; $y = 10
    foreach ($s in @($list | Select-Object -Skip ($page * 3) -First 3)) {
        $n = Get-Plain $s.Name; if ($s.Live) { Fill-Box 0 $y 64 17 (36, 24, 66); Fill-Disc 4 ($y + 5) 2.2 $LiveRed; $e = Format-Eyes $s.Eyes; $r = 62; if ($s.Eyes) { Write-Right $e 62 ($y + 3) $Small $Yellow; $r = 60 - (Get-Width $e $Small) }; $f = if ((Get-Width $n $Mid) -le $r - 10) { $Mid } else { $Small }; Write-Text (Limit-Text $n $f ($r - 10)) 9 ($y + $(if ($f -eq $Mid) { 1 } else { 3 })) $f $White; $g = Get-Plain $s.Game; if (-not $g) { $g = Format-Long $s.Long }; Write-Text (Limit-Name $g $Small 53) 9 ($y + 10) $Small (180, 150, 255) }
        else { Fill-Disc 4 ($y + 5) 1.6 (80, 84, 104); Write-Text (Limit-Text $n $Small 52) 9 ($y + 3) $Small $Gray; Write-Text 'OFFLINE' 9 ($y + 10) $Small (84, 88, 110) }; $y += 18
    }
}
Start-Face {
    if (-not $script:List -or [datetime]::UtcNow -ge $script:AskAt) {
        try { Update-Live; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every) } catch { if (-not $script:List) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(120) }
        if ($null -ne $script:Was -and $PopUps) { foreach ($s in $script:List) { if ($s.Live -and $s.Name -notin $script:Was) { Show-Spot $s $true 0 1; Send-Alert } } }; $script:Was = @($script:List | Where-Object { $_.Live } | ForEach-Object { $_.Name })
    }
    $live = @($script:List | Where-Object { $_.Live })
    if ($Style -eq 'spotlight' -and $live.Count) { $pages = $live.Count; $script:Page = ($script:Page + 1) % $pages; Show-Spot $live[$script:Page] $false $script:Page $pages } else { $pages = [Math]::Ceiling($script:List.Count / 3); $script:Page = ($script:Page + 1) % $pages; Show-Streamers $script:List $script:Page }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; if ($pages -gt 1) { return 8 }; return 30
} 'WHO IS LIVE' $Purple "Can't ask Twitch right now. Trying again by itself."
