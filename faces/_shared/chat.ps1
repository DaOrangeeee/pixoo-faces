# Shared by the chat faces: the newest messages, pop-ups and which messages count. Needs base.ps1.
# A message is @{ Id; Name; Color; Text; Time; Where; UserId; Picture }. Set $BarColor and $PopUpEvery first.
$NameColors = (255, 190, 60), (90, 220, 255), (255, 130, 160), (120, 235, 140), (200, 150, 255), (255, 150, 80)
$script:Latest = @()        # newest messages, oldest first
$Style = Get-Setting 'STYLE' 'list'      # list, bubbles, big or terminal
$KeepLast = if ($Style -eq 'terminal') { 8 } else { 3 }
$script:Waiting = New-Object Collections.ArrayList
$script:NextPop = [datetime]::MinValue
function Get-NameColor([string]$id) { $hash = 0; foreach ($ch in $id.ToCharArray()) { $hash = ($hash * 31 + [int]$ch) % 9973 }; return , $NameColors[$hash % $NameColors.Count] }
function Get-Readable([string]$t) {
    # without emoji and other things our letters can't show, links shortened to their site
    $t = $t -replace 'https?://(?:www\.)?([^/\s>]+)\S*', '$1'
    $plain = ($t -replace '[\uD800-\uDFFF\u200B-\u200F\uFE00-\uFE0F\u2600-\u27BF]', '' -replace '\s+', ' ').Trim()
    if ($plain) { return $plain }; if ($t.Trim()) { return '(emoji)' }; return ''
}
function Test-Mention([string]$text, [string]$word) { return $text -match ('(?i)(?<!\w)' + [regex]::Escape($word) + '(?!\w)') }
function Write-Name($m, $x, $y, $width, $font, $c) {
    $n = Get-Plain ($m.Name -replace '[\uD800-\uDFFF]', '').Trim(); if (-not $n) { $n = 'SOMEONE' }
    if (Test-Drawable $n) { Write-Text (Limit-Text $n $font $width) $x $y $font $c } else { Write-System $m.Name $x ($y - 2) $width 11 $c }
}
function Get-Sender($m) { $n = Get-Plain ($m.Name -replace '[\uD800-\uDFFF]', '').Trim(); if ($n) { return $n }; return 'SOMEONE' }
function Draw-Face($m, $x, $y, $size) {
    # the sender's picture, or their first letter on their colour
    $img = Get-WebPicture $m.Picture
    if ($img) { Draw-Picture $img $x $y $size $size; return }
    Fill-Down $x $y $size $size (Mix-Color $m.Color (255, 255, 255) 0.18) (Mix-Color $m.Color (0, 0, 0) 0.18)
    $i = (Get-Sender $m) -replace '[^A-Z0-9]', ''; if ($i) { $i = $i.Substring(0, 1) } else { $i = '@' }
    $font = if ($size -ge 9) { $Big } else { $Small }; Write-Text $i ($x + [Math]::Floor(($size - (Get-Width $i $font)) / 2)) ($y + [Math]::Floor(($size - $(if ($size -ge 9) { 7 } else { 5 })) / 2)) $font $Ground
}
# bubbles: like a chat on a phone, the newest one at the bottom
function Show-Bubbles([string]$title) {
    Clear-Face $null; Fill-Down 0 0 64 64 (18, 20, 34) (9, 10, 18)
    $bottom = 63; $n = $script:Latest.Count
    for ($i = $n - 1; $i -ge 0 -and $bottom -gt 20; $i--) {
        $m = $script:Latest[$i]; $newest = $i -eq $n - 1; $p = Get-Plain $m.Text; $plain = Test-Drawable $p
        $most = if ($newest) { 4 } else { 2 }; $odd = if (Test-Drawable (Get-Plain $m.Name)) { 0 } else { 3 }; $lines = @(); if ($plain) { $lines = Split-Lines $p $Small 47 $most }
        $tall = $odd + $(if ($plain) { 9 + 6 * $lines.Count } else { 20 }); while ($plain -and $bottom - $tall -lt 9 -and $lines.Count -gt 1) { $lines = Split-Lines $p $Small 47 ($lines.Count - 1); $tall = $odd + 9 + 6 * $lines.Count }
        $top = $bottom - $tall; if ($top -lt 9) { break }
        $wide = [Math]::Min(47, (Get-Width (Get-Sender $m) $Small)); foreach ($l in $lines) { $wide = [Math]::Max($wide, (Get-Width $l $Small)) }; if (-not $plain) { $wide = 47 }; $wide = [Math]::Max(14, $wide) + 5
        $back = Mix-Color (24, 27, 44) $m.Color $(if ($newest) { 0.30 } else { 0.16 }); $ink = if ($newest) { @(255, 255, 255) } else { @(196, 200, 214) }
        Fill-Round 11 $top $wide ($tall - 1) $back; Fill-Box 13 $top ($wide - 4) 1 (Mix-Color $back (255, 255, 255) 0.14); Fill-Box 10 ($bottom - 5) 1 3 $back; Fill-Box 9 ($bottom - 4) 1 2 $back
        Draw-Face $m 0 ($bottom - 9) 8
        Write-Name $m 13 ($top + 2) 47 $Small $(if ($newest) { Mix-Color $m.Color (255, 255, 255) 0.25 } else { Mix-Color $m.Color $back 0.25 })
        if ($plain) { $y = $top + 8 + $odd; foreach ($l in $lines) { Write-Text $l 13 $y $Small $ink; $y += 6 } } else { Write-System $m.Text 13 ($top + 7 + $odd) 49 12 $ink }
        $bottom = $top - 1
    }
    # the title goes on last, so a bubble slides under it
    Fill-Box 0 0 64 8 $BarColor; Fill-Box 0 8 64 1 (Mix-Color $BarColor (0, 0, 0) 0.6); Write-Text (Limit-Words (Get-Plain $title) $Small 62) 1 2 $Small $White
}
# big: only the newest message, to read from across the room
function Show-BigOne([string]$title) {
    $m = $script:Latest[-1]; Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color (16, 17, 28) $m.Color 0.20) (10, 11, 18)
    Fill-Round 1 1 15 15 (Mix-Color $m.Color (255, 255, 255) 0.4); Draw-Face $m 2 2 13
    $sender = Get-Sender $m; if ((Get-Width $sender $Mid) -le 45) { Write-Name $m 18 1 45 $Mid (Mix-Color $m.Color (255, 255, 255) 0.35) } else { Write-Name $m 18 2 45 $Small (Mix-Color $m.Color (255, 255, 255) 0.35) }
    Write-Text (Format-Time $m.Time.LocalDateTime $true) 18 11 $Small $Muted; Fill-Box 1 18 62 1 (Mix-Color (16, 17, 28) $m.Color 0.55)
    $before = if ($script:Latest.Count -gt 1) { $script:Latest[-2] } else { $null }; $bottom = if ($before) { 54 } else { 63 }
    $t = Get-Plain $m.Text
    if (-not (Test-Drawable $t)) { Write-System $m.Text 2 20 60 ($bottom - 21) $White }
    else {
        foreach ($try in @($Big, 9), @($Mid, 9), @($Small, 7)) { if ($try[0] -ne $Small -and -not (Test-Letters $t $try[0])) { continue }; $rows = [Math]::Floor(($bottom - 21 + 2) / $try[1]); $lines = Split-Lines $t $try[0] 61 ($rows + 1); if ($lines.Count -le $rows) { break } }
        if ($lines.Count -gt $rows) { $lines = Split-Lines $t $try[0] 61 $rows }
        $y = 21 + [Math]::Floor(($bottom - 21 - $lines.Count * $try[1] + 2) / 2); foreach ($l in $lines) { Write-Text $l 2 $y $try[0] $White; $y += $try[1] }
    }
    if ($before) { Fill-Box 0 56 64 8 (7, 8, 14); $n = Limit-Text (Get-Sender $before) $Small 26; $x = 1; if (Test-Drawable $n) { Write-Text $n 1 58 $Small (Mix-Color $before.Color (0, 0, 0) 0.25); $x = 4 + (Get-Width $n $Small) }; $p = Get-Plain $before.Text; if (Test-Drawable $p) { Write-Text (Limit-Text $p $Small (63 - $x)) $x 58 $Small $Muted } }
}
# terminal: green letters on an old screen
function Show-Terminal([string]$title) {
    Clear-Face (2, 8, 4); for ($y = 0; $y -lt 64; $y += 2) { Fill-Box 0 $y 64 1 (4, 14, 7) }
    $green = 90, 255, 130; $rows = New-Object Collections.ArrayList
    foreach ($m in $script:Latest) {
        $n = Get-Sender $m; $p = Get-Plain $m.Text; if (-not (Test-Drawable $n)) { $n = 'USER' }; if (-not (Test-Drawable $p)) { $p = '...' }; $n = Limit-Text $n $Small 34
        $first = $true; foreach ($l in (Split-Lines "$n> $p" $Small 61 3)) { [void]$rows.Add(@($l, $(if ($first) { $n.Length } else { 0 }))); $first = $false }
    }
    if ($rows.Count -gt 8) { $rows = $rows.GetRange($rows.Count - 8, 8) }
    $y = 9; $k = 0
    foreach ($r in $rows) { $a = 0.45 + 0.55 * ($k + 1) / $rows.Count; $c = Mix-Color (2, 8, 4) $green $a; Write-Text $r[0] 1 $y $Small $c; if ($r[1]) { Write-Text $r[0].Substring(0, $r[1]) 1 $y $Small (Mix-Color (2, 8, 4) (230, 255, 160) $a) }; $y += 6; $k++ }
    if ($y -le 58) { Write-Text '>' 1 $y $Small $green; Fill-Box 5 $y 3 5 $green }
    Fill-Box 0 0 64 7 (24, 92, 48); Write-Text (Limit-Words (Get-Plain $title) $Small 61) 1 1 $Small (2, 14, 6)
}
function Show-Latest([string]$title, [string[]]$empty = @('NO MESSAGES', 'YET')) {
    if ($script:Latest.Count -and $Style -in 'bubbles', 'big', 'terminal') { switch ($Style) { 'bubbles' { Show-Bubbles $title } 'big' { Show-BigOne $title } 'terminal' { Show-Terminal $title } }; Save-Face $env:FACE_OUTPUT; return }
    Clear-Face $Ground
    Fill-Box 0 0 64 8 $BarColor
    Write-Text (Limit-Words (Get-Plain $title) $Small 62) 1 2 $Small $White
    if (-not $script:Latest.Count) { $y = 28; foreach ($l in $empty) { Write-Middle (Limit-Text (Get-Plain $l) $Small 62) $y $Small $(if ($y -eq 28) { $White } else { $Muted }); $y += 8 }; Save-Face $env:FACE_OUTPUT; return }
    $y = 10
    foreach ($m in $script:Latest) {
        $time = Format-Time $m.Time.LocalDateTime $false
        Write-Right $time 62 $y $Small $Muted
        Write-Name $m 1 $y (58 - (Get-Width $time $Small)) $Small $m.Color
        $p = Get-Plain $m.Text
        if (Test-Drawable $p) { $yy = $y + 6; foreach ($l in (Split-Lines $p $Small 62 2)) { Write-Text $l 1 $yy $Small $White; $yy += 6 } }
        else { Write-System $m.Text 1 ($y + 5) 62 12 $White }
        $y += 18
    }
    Save-Face $env:FACE_OUTPUT
}
function Show-PopUp($m, $more) {
    Clear-Face $Ground
    Fill-Box 0 0 64 17 $BarColor
    $img = Get-WebPicture $m.Picture
    if ($img) { Draw-Picture $img 2 2 13 13 }
    else { Fill-Box 2 2 13 13 $m.Color; $i = (Get-Plain $m.Name) -replace '[^A-Z0-9]', ''; if ($i) { $i = $i.Substring(0, 1) } else { $i = '@' }; Write-Text $i ([Math]::Floor(9 - (Get-Width $i $Big) / 2)) 5 $Big $Ground }
    $sender = Get-Plain ($m.Name -replace '[\uD800-\uDFFF]', '').Trim()
    if ((Get-Width $sender $Mid) -le 45) { Write-Name $m 18 2 45 $Mid $White } else { Write-Name $m 18 3 45 $Small $White }
    if ($m.Where) { Write-Text (Limit-Words (Get-Plain $m.Where) $Small 45) 18 11 $Small (225, 225, 255) }
    $bottom = if ($more -gt 0) { 56 } else { 63 }
    $t = Get-Plain $m.Text
    if (-not (Test-Drawable $t)) { Write-System $m.Text 2 19 60 ($bottom - 19) $White }
    else {
        # large letters when it all fits, small ones otherwise
        $rows = [Math]::Floor(($bottom - 20 + 2) / 9); $lines = Split-Lines $t $Mid 60 ($rows + 1); $step = 9; $font = $Mid
        if ($lines.Count -gt $rows) { $font = $Small; $step = 7; $lines = Split-Lines $t $Small 60 ([Math]::Floor(($bottom - 20 + 2) / 7)) }
        $y = 21; foreach ($l in $lines) { Write-Text $l 2 $y $font $White; $y += $step }
    }
    if ($more -gt 0) { Fill-Box 0 57 64 7 (40, 44, 80); Write-Middle "+$more MORE" 58 $Small $White }
    Send-Alert
}
function Send-Waiting {
    if (-not $script:Waiting.Count -or [datetime]::UtcNow -lt $script:NextPop) { return }
    $m = $script:Waiting[$script:Waiting.Count - 1]; $more = $script:Waiting.Count - 1
    $script:Waiting.Clear(); $script:NextPop = [datetime]::UtcNow.AddSeconds($PopUpEvery)
    Show-PopUp $m $more
}
