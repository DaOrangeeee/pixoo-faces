# Shared by the chat faces: the newest messages, pop-ups and which messages count. Needs base.ps1.
# A message is @{ Id; Name; Color; Text; Time; Where; UserId; Picture }. Set $BarColor and $PopUpEvery first.
$NameColors = (255, 190, 60), (90, 220, 255), (255, 130, 160), (120, 235, 140), (200, 150, 255), (255, 150, 80)
$script:Latest = @()        # newest messages, oldest first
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
function Show-Latest([string]$title, [string[]]$empty = @('NO MESSAGES', 'YET')) {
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
