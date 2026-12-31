# The song or video that plays on this PC, for the Pixoo Faces app. Windows tells it, so there is no account, and nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'cover'        # cover, record or words

# ---------------- ASKING WINDOWS ----------------
$script:Manager = $null; $script:Key = ''; $script:Cover = $null
if (-not $TestWeb) { Add-Type -AssemblyName System.Runtime.WindowsRuntime; $AsTask = @([WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0] }
function Wait-Windows($work, [type]$kind) { $t = $AsTask.MakeGenericMethod($kind).Invoke($null, @($work)); if (-not $t.Wait(5000)) { throw 'Windows did not answer' }; return $t.Result }
function Get-Playing {
    if ($TestWeb) {
        $j = Get-Feed "$TestWeb/playing"; if (-not $j.title) { return $null }; if ("$($j.title)|$($j.artist)" -ne $script:Key) { $script:Key = "$($j.title)|$($j.artist)"; $script:Cover = $null; if ($j.cover) { $script:Cover = [Drawing.Image]::FromStream((New-Object IO.MemoryStream (, [Convert]::FromBase64String($j.cover)))) } }
        return @{ Title = [string]$j.title; Artist = [string]$j.artist; On = [bool]$j.on; Part = [double]$j.part }
    }
    if (-not $script:Manager) { $m = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]; $script:Manager = Wait-Windows ($m::RequestAsync()) $m }
    # the one that is really playing, else the one Windows puts first
    $s = $null; foreach ($x in $script:Manager.GetSessions()) { if ("$($x.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing') { $s = $x; break } }; if (-not $s) { $s = $script:Manager.GetCurrentSession() }; if (-not $s) { return $null }
    $p = Wait-Windows ($s.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType = WindowsRuntime]); if (-not $p -or -not $p.Title) { return $null }
    $key = "$($p.Title)|$($p.Artist)"
    if ($key -ne $script:Key -or -not $script:Cover) {
        $script:Key = $key; $script:Cover = $null
        if ($p.Thumbnail) { try { $o = Wait-Windows ($p.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]); $in = [IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($o); $ms = New-Object IO.MemoryStream; $in.CopyTo($ms); $in.Dispose(); $script:Cover = [Drawing.Image]::FromStream($ms) } catch { } }
    }
    $part = 0.0; try { $l = $s.GetTimelineProperties(); $on = "$($s.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing'; $long = $l.EndTime.TotalSeconds; if ($long -gt 0) { $at = $l.Position.TotalSeconds; if ($on) { $at += ([DateTimeOffset]::UtcNow - $l.LastUpdatedTime).TotalSeconds }; $part = [Math]::Max(0.0, [Math]::Min(1.0, $at / $long)) } } catch { }
    return @{ Title = [string]$p.Title; Artist = [string]$p.Artist; On = ("$($s.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing'); Part = $part }
}

# ---------------- THE PICTURES ----------------
$Note = '..wwwwww', '..wwwwww', '..w....w', '..w....w', '..w....w', '.ww...ww', 'www..www', 'ww...ww.'
function Get-Accent {
    # the strongest colour of the cover
    if (-not $script:Cover) { return , @(255, 90, 140) }; $b = New-Object Drawing.Bitmap $script:Cover, 12, 12; $best = -1; $c = 255, 90, 140
    for ($i = 0; $i -lt 144; $i++) { $p = $b.GetPixel($i % 12, [Math]::Floor($i / 12)); $v = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)) - [Math]::Min($p.R, [Math]::Min($p.G, $p.B)); if ($v -gt $best) { $best = $v; $c = $p.R, $p.G, $p.B } }; $b.Dispose(); return , (Get-Bright $c 110)
}
function Write-Any([string]$text, $y, [int]$most, $c, $x = 2, $room = 60) {
    # up to $most small lines. Letters our font lacks, such as Japanese, come from Windows. Returns the next free line
    $t = Get-Plain $text; if (-not (Test-Drawable $t)) { Write-System $text $x $y $room ([Math]::Min(12, $most * 7)) $c; return $y + 13 }
    foreach ($l in (Split-Lines $t $Small $room $most)) { Write-Clear $l $x $y $Small $c; $y += 7 }; return $y
}
function Draw-Part([double]$f, $c, [bool]$on) { Fill-Shade 0 62 64 2 (0, 0, 0) 0.55; $w = [int][Math]::Round(64 * $f); if ($w) { Fill-Box 0 62 $w 2 $(if ($on) { $c } else { $Gray }) } }
function Draw-Label([int]$turn) {
    # the middle of the record, turned
    if (-not $script:Cover) { $c = Get-Accent; Fill-Disc 24 22 9 $c; $a = $turn * [Math]::PI / 180; Fill-Disc (24 + [Math]::Cos($a) * 6) (22 + [Math]::Sin($a) * 6) 1.2 (Mix-Color $c (0, 0, 0) 0.6); Fill-Disc 24 22 1.2 (10, 10, 14); return }
    $b = New-Object Drawing.Bitmap 21, 21; $g = [Drawing.Graphics]::FromImage($b); $g.TranslateTransform(10.5, 10.5); $g.RotateTransform($turn); $g.InterpolationMode = 'HighQualityBicubic'; $side = [Math]::Min($script:Cover.Width, $script:Cover.Height); $g.DrawImage($script:Cover, (New-Object Drawing.RectangleF -11, -11, 22, 22), (New-Object Drawing.RectangleF (($script:Cover.Width - $side) / 2), (($script:Cover.Height - $side) / 2), $side, $side), [Drawing.GraphicsUnit]::Pixel); $g.Dispose()
    for ($j = 0; $j -lt 21; $j++) { for ($i = 0; $i -lt 21; $i++) { if (($i - 10) * ($i - 10) + ($j - 10) * ($j - 10) -le 92) { $q = $b.GetPixel($i, $j); Fill-Box (14 + $i) (12 + $j) 1 1 ($q.R, $q.G, $q.B) } } }; $b.Dispose(); Fill-Disc 24 22 1.2 (10, 10, 14)
}
function Draw-Bars([int]$k, $c, [bool]$on) { $n = 0; foreach ($h in 5, 9, 6, 11, 4, 8, 10, 6, 9, 5) { $q = if ($on) { [int](2 + 4.5 * (1 + [Math]::Sin($k * [Math]::PI / 6 * (1 + $n % 3) + $h)) ) } else { 2 }; Fill-Down (17 + $n * 4) (13 - $q) 3 $q (Mix-Color $c (255, 255, 255) 0.4) $c; $n++ } }
function Show-Playing($p, [int]$beat) {
    $c = Get-Accent; $t = $p.Title; $a = $p.Artist -replace ' - Topic$', ''; Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (0, 0, 0) 0.7) (Mix-Color $c (0, 0, 0) 0.92)
    if ($Style -eq 'record') {
        Fill-Disc 24 22 20 (16, 16, 22); foreach ($r in 18, 15.5, 13) { for ($n = 0; $n -lt 90; $n++) { $q = $n * [Math]::PI / 45; $s = [Math]::Pow([Math]::Max(0.0, [Math]::Cos($q * 2 + 1)), 4); Set-Dot ([int](24 + [Math]::Cos($q) * $r)) ([int](22 + [Math]::Sin($q) * $r)) (120, 122, 140) (0.12 + 0.5 * $s) } }
        Draw-Label 0; $x = if ($p.On) { 40 } else { 50 }; Draw-Line 56 5 56 20 1.6 (200, 204, 220); Draw-Line 56 20 $x $(if ($p.On) { 32 } else { 36 }) 1.6 (200, 204, 220); Fill-Disc 56 5 3 (120, 124, 144)
        $y = Write-Any $t 45 1 $White; [void](Write-Any $a $y 1 $c)
    } elseif ($Style -eq 'words') {
        Draw-Art $Note 3 4 @{ w = $c }; Draw-Bars 0 $c $p.On
        $plain = Get-Plain $t; $f = if ((Split-Lines $plain $Mid 60 4).Count -le 3) { $Mid } else { $Small }; if (Test-Drawable $plain) { $y = 18; foreach ($l in (Split-Lines $plain $f 60 $(if ($f -eq $Mid) { 3 } else { 4 }))) { Write-Text $l 2 $y $f $White; $y += $(if ($f -eq $Mid) { 9 } else { 7 }) } } else { $y = Write-Any $t 18 2 $White }
        [void](Write-Any $a ([Math]::Max($y + 1, 47)) 2 $c)
    } else {
        if ($script:Cover) { Draw-Cropped $script:Cover 0 0 64 64 } else { Draw-Art $Note 16 4 @{ w = $c } 4 }
        $lines = [Math]::Min(2, (Split-Lines (Get-Plain $t) $Small 60 2).Count); $top = 61 - 7 * ($lines + $(if ($a) { 1 } else { 0 })); for ($y = $top - 8; $y -lt 64; $y++) { Fill-Shade 0 $y 64 1 (0, 0, 0) ([Math]::Min(0.78, ($y - $top + 9) / 11)) }
        $y = Write-Any $t $top $lines $White; if ($a) { [void](Write-Any $a $y 1 $c) }
    }
    Draw-Part $p.Part $c $p.On
}
$script:Shown = ''; $script:Song = ''
Start-Face {
    $p = $null; try { $p = Get-Playing } catch { $script:Manager = $null; throw }
    if (-not $p) { $script:Shown = ''; Clear-Face $null; Fill-Down 0 0 64 64 (30, 16, 44) (10, 8, 20); Draw-Art $Note 20 8 @{ w = (255, 90, 140) } 3; Write-Middle 'NOTHING' 39 $Mid $White; Write-Middle 'IS PLAYING' 50 $Small $Gray; Save-Face $env:FACE_OUTPUT; return 3 }
    # drawn again for a new song, when it stops or goes on, and now and then for the line at the bottom
    $now = "$($p.Title)|$($p.Artist)|$($p.On)|$([bool]$script:Cover)|$([int][Math]::Floor($p.Part * 12))"; if ($now -eq $script:Shown) { return 1.5 }; Show-Playing $p 0
    $song = $now -replace '\|\d+$', ''; $new = $song -ne $script:Song; $script:Song = $song; if (-not $p.On -or $Style -eq 'cover') { Save-Face $env:FACE_OUTPUT; $script:Shown = $now; return 1.5 }; if ($new) { Save-Face $env:FACE_OUTPUT }
    $still = $script:Px.Clone(); $all = @(); $c = Get-Accent; foreach ($k in 0..11) { $script:Px = $still.Clone(); if ($Style -eq 'record') { Draw-Label ($k * 30); $x = 40; Draw-Line 56 20 $x 32 1.6 (200, 204, 220) } else { Fill-Box 17 2 40 11 (Mix-Color $c (0, 0, 0) 0.72); Draw-Bars $k $c $true }; $all += , $script:Px }
    Save-Loop $all $(if ($Style -eq 'record') { 120 } else { 90 }); $script:Shown = $now; return 1.5
} 'MUSIC' (190, 40, 110) "Windows doesn't say what is playing. Windows 10 or newer is needed." 5
