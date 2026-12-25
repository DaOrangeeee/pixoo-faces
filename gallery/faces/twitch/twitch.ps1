# Twitch chat for the Pixoo Faces app.
# Reads the public chat of one channel the way a visitor without an account does. It can't write anything.
# Shared by the faces: the start, fonts, drawing and asking the web. tools\build-faces.ps1 copies it into each face.
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
if (-not $env:FACE_OUTPUT) { Write-Output 'problem: Run this face from the Pixoo Faces app.'; exit 1 }
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Inv = [Globalization.CultureInfo]::InvariantCulture
$TestWeb = if ($env:PIXOO_FACE_TEST -match '^http://127\.0\.0\.1:\d+$') { $env:PIXOO_FACE_TEST } else { '' }      # automated tests on this PC
function Get-Setting([string]$name, [string]$default) {
    $v = [Environment]::GetEnvironmentVariable("FACE_SET_$name"); if ($null -eq $v -or -not $v.Trim()) { return $default }; return $v.Trim()
}
function Get-Number([string]$name, [int]$default, [int]$least, [int]$most) {
    $n = 0; if (-not [int]::TryParse((Get-Setting $name ''), [ref]$n)) { $n = $default }; return [Math]::Max($least, [Math]::Min($most, $n))
}

# ---------------- FONTS ----------------
# Each glyph is its rows from top to bottom, '#' is a lit pixel.
$Big = @{}; $Mid = @{}; $Small = @{}
function Add-Font($table, $text) {
    foreach ($line in ($text -split "`r?`n")) {
        if ($line.Trim() -eq '') { continue }
        $parts = $line.Trim() -split '\s+'
        $table[[string]$parts[0]] = $parts[1..($parts.Length - 1)]
    }
}
Add-Font $Big @'
A .###. #...# #...# ##### #...# #...# #...#
B ####. #...# #...# ####. #...# #...# ####.
C .###. #...# #.... #.... #.... #...# .###.
D ####. #...# #...# #...# #...# #...# ####.
E ##### #.... #.... ####. #.... #.... #####
F ##### #.... #.... ####. #.... #.... #....
G .###. #...# #.... #.### #...# #...# .###.
H #...# #...# #...# ##### #...# #...# #...#
I ### .#. .#. .#. .#. .#. ###
J ..### ...#. ...#. ...#. ...#. #..#. .##..
K #...# #..#. #.#.. ##... #.#.. #..#. #...#
L #.... #.... #.... #.... #.... #.... #####
M #...# ##.## #.#.# #.#.# #...# #...# #...#
N #...# ##..# ##..# #.#.# #..## #..## #...#
O .###. #...# #...# #...# #...# #...# .###.
P ####. #...# #...# ####. #.... #.... #....
Q .###. #...# #...# #...# #.#.# #..#. .##.#
R ####. #...# #...# ####. #.#.. #..#. #...#
S .#### #.... #.... .###. ....# ....# ####.
T ##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..
U #...# #...# #...# #...# #...# #...# .###.
V #...# #...# #...# #...# #...# .#.#. ..#..
W #...# #...# #...# #.#.# #.#.# ##.## #...#
X #...# #...# .#.#. ..#.. .#.#. #...# #...#
Y #...# #...# .#.#. ..#.. ..#.. ..#.. ..#..
Z ##### ....# ...#. ..#.. .#... #.... #####
0 .###. #...# #..## #.#.# ##..# #...# .###.
1 .#. ##. .#. .#. .#. .#. ###
2 .###. #...# ....# ...#. ..#.. .#... #####
3 ####. ....# ....# .###. ....# ....# ####.
4 ...#. ..##. .#.#. #..#. ##### ...#. ...#.
5 ##### #.... ####. ....# ....# #...# .###.
6 .###. #.... #.... ####. #...# #...# .###.
7 ##### ....# ...#. ..#.. .#... .#... .#...
8 .###. #...# #...# .###. #...# #...# .###.
9 .###. #...# #...# .#### ....# ....# .###.
@ .###. #...# #.### #.#.# #.### #.... .###.
- ... ... ... ### ... ... ...
& .##.. #..#. #.#.. .#... #.#.# #..#. .##.#
. . . . . . . #
' # # . . . . .
: . . # . . # .
! # # # # # . #
'@
Add-Font $Mid @'
A .##. #..# #..# #### #..# #..# #..#
B ###. #..# #..# ###. #..# #..# ###.
C .##. #..# #... #... #... #..# .##.
D ###. #..# #..# #..# #..# #..# ###.
E #### #... #... ###. #... #... ####
F #### #... #... ###. #... #... #...
G .##. #..# #... #.## #..# #..# .###
H #..# #..# #..# #### #..# #..# #..#
I ### .#. .#. .#. .#. .#. ###
J ..## ...# ...# ...# #..# #..# .##.
K #..# #..# #.#. ##.. #.#. #..# #..#
L #... #... #... #... #... #... ####
M #...# ##.## #.#.# #.#.# #...# #...# #...#
N #..# ##.# ##.# #.## #.## #..# #..#
O .##. #..# #..# #..# #..# #..# .##.
P ###. #..# #..# ###. #... #... #...
Q .##. #..# #..# #..# #..# #.## .###
R ###. #..# #..# ###. #.#. #..# #..#
S .### #... #... .##. ...# ...# ###.
T ### .#. .#. .#. .#. .#. .#.
U #..# #..# #..# #..# #..# #..# .##.
V #...# #...# #...# #...# .#.#. .#.#. ..#..
W #...# #...# #...# #.#.# #.#.# ##.## #...#
X #..# #..# .##. .##. .##. #..# #..#
Y #.# #.# #.# .#. .#. .#. .#.
Z #### ...# ..#. ..#. .#.. #... ####
@ .###. #...# #.### #.#.# #.### #.... .###.
- ... ... ... ### ... ... ...
& .##.. #..#. #.#.. .#... #.#.# #..#. .##.#
. . . . . . . #
' # # . . . . .
0 .##. #..# #..# #..# #..# #..# .##.
1 .#. ##. .#. .#. .#. .#. ###
2 .##. #..# ...# ..#. .#.. #... ####
3 ###. ...# ...# .##. ...# ...# ###.
4 #..# #..# #..# #### ...# ...# ...#
5 #### #... ###. ...# ...# #..# .##.
6 .##. #... #... ###. #..# #..# .##.
7 #### ...# ..#. ..#. .#.. .#.. .#..
8 .##. #..# #..# .##. #..# #..# .##.
9 .##. #..# #..# .### ...# ...# .##.
! # # # # # . #
? .##. #..# ...# ..#. .#.. .... .#..
, .. .. .. .. .. .# #.
: . . # . . # .
; .. .. .# .. .. .# #.
( .# #. #. #. #. #. .#
) #. .# .# .# .# .# #.
" #.# #.# ... ... ... ... ...
+ ... ... .#. ### .#. ... ...
= ... ... ### ... ### ... ...
# .#.#. .#.#. ##### .#.#. ##### .#.#. .#.#.
/ ...# ...# ..#. ..#. .#.. #... #...
% #..# ...# ..#. ..#. .#.. #... #..#
* ... #.# .#. ### .#. #.# ...
_ .... .... .... .... .... .... ####
$ .### #.#. #.#. .##. .#.# .#.# ###.
< ... ..# .#. #.. .#. ..# ...
> ... #.. .#. ..# .#. #.. ...
~ .... .... .#.# #.#. .... .... ....
[ ## #. #. #. #. #. ##
] ## .# .# .# .# .# ##
'@
Add-Font $Small @'
A .#. #.# ### #.# #.#
B ##. #.# ##. #.# ##.
C .## #.. #.. #.. .##
D ##. #.# #.# #.# ##.
E ### #.. ##. #.. ###
F ### #.. ##. #.. #..
G .## #.. #.# #.# .##
H #.# #.# ### #.# #.#
I ### .#. .#. .#. ###
J ..# ..# ..# #.# .#.
K #.# #.# ##. #.# #.#
L #.. #.. #.. #.. ###
M #...# ##.## #.#.# #...# #...#
N #..# ##.# #.## #..# #..#
O .#. #.# #.# #.# .#.
P ### #.# ### #.. #..
Q ### #.# #.# ### ..#
R ##. #.# ##. #.# #.#
S ### #.. ### ..# ###
T ### .#. .#. .#. .#.
U #.# #.# #.# #.# ###
V #.# #.# #.# .#. .#.
W #...# #...# #.#.# ##.## #...#
X #.# #.# .#. #.# #.#
Y #.# #.# .#. .#. .#.
Z ### ..# .#. #.. ###
0 ### #.# #.# #.# ###
1 .#. ##. .#. .#. ###
2 ### ..# ### #.. ###
3 ### ..# .## ..# ###
4 #.# #.# ### ..# ..#
5 ### #.. ### ..# ###
6 ### #.. ### #.# ###
7 ### ..# ..# .#. .#.
8 ### #.# ### #.# ###
9 ### #.# ### ..# ###
@ .###. #.#.# #.### #.... .###.
: . # . # .
/ ..# ..# .#. #.. #..
- ... ... ### ... ...
& .#. #.# .#. #.# .##
. . . . . #
' # # . . .
! # # # . #
? ##. ..# .#. ... .#.
, .. .. .. .# #.
( .# #. #. #. .#
) #. .# .# .# #.
" #.# #.# ... ... ...
+ ... .#. ### .#. ...
= ... ### ... ### ...
# .#.#. ##### .#.#. ##### .#.#.
% #.# ..# .#. #.. #.#
* ... #.# .#. #.# ...
_ ... ... ... ... ###
$ .## ##. .#. .## ##.
; .# .. .# .# #.
< ..# .#. #.. .#. ..#
> #.. .#. ..# .#. #..
~ .... .#.# #.#. .... ....
[ ## #. #. #. ##
] ## .# .# .# ##
'@

# ---------------- DRAWING ----------------
$script:Px = New-Object byte[] 12288      # 64 x 64 x BGR
function Clear-Face($c) { $script:Px = New-Object byte[] 12288; if ($c) { Fill-Box 0 0 64 64 $c } }
function Fill-Box($x, $y, $w, $h, $c) {
    for ($j = [Math]::Max(0, $y); $j -lt [Math]::Min(64, $y + $h); $j++) {
        $i = ($j * 64 + [Math]::Max(0, $x)) * 3
        for ($k = [Math]::Max(0, $x); $k -lt [Math]::Min(64, $x + $w); $k++) { $script:Px[$i] = $c[2]; $script:Px[$i + 1] = $c[1]; $script:Px[$i + 2] = $c[0]; $i += 3 }
    }
}
function Get-Plain([string]$s) {
    # upper case, accents removed, curly quotes and long dashes made simple. Characters that are no text at all go first,
    # because Windows refuses to work with them and one such message would stop the face
    $s = $s -replace '[\uD800-\uDFFF\uFDD0-\uFDEF\uFFFE\uFFFF]', ''
    $d = $s.Normalize([Text.NormalizationForm]::FormD).ToUpperInvariant() -replace '\p{Mn}', ''
    return ($d -replace '[\u2018\u2019\u00B4`]', "'" -replace '[\u201C\u201D]', '"' -replace '[\u2013\u2014]', '-' -replace '\u2026', '..')
}
function Get-Width([string]$plain, $font) {
    $w = 0
    foreach ($ch in $plain.ToCharArray()) { $g = $font[[string]$ch]; if ($g) { $w += $g[0].Length + 1 } else { $w += 3 } }
    return [Math]::Max(0, $w - 1)
}
function Write-Text([string]$plain, $x, $y, $font, $c, $scale = 1) {
    foreach ($ch in $plain.ToCharArray()) {
        $g = $font[[string]$ch]
        if (-not $g) { $x += 3 * $scale; continue }
        for ($r = 0; $r -lt $g.Length; $r++) {
            $row = $g[$r]
            for ($k = 0; $k -lt $row.Length; $k++) { if ($row[$k] -eq '#') {
                if ($scale -gt 1) { Fill-Box ($x + $k * $scale) ($y + $r * $scale) $scale $scale $c; continue }
                $px = $x + $k; $py = $y + $r
                if ($px -ge 0 -and $px -lt 64 -and $py -ge 0 -and $py -lt 64) { $i = ($py * 64 + $px) * 3; $script:Px[$i] = $c[2]; $script:Px[$i + 1] = $c[1]; $script:Px[$i + 2] = $c[0] }
            } }
        }
        $x += ($g[0].Length + 1) * $scale
    }
}
function Write-Right([string]$plain, $right, $y, $font, $c) { Write-Text $plain ($right - (Get-Width $plain $font) + 1) $y $font $c }
function Write-Middle([string]$plain, $y, $font, $c) { Write-Text $plain ([Math]::Floor((65 - (Get-Width $plain $font)) / 2)) $y $font $c }
Add-Type -AssemblyName System.Drawing
function Draw-Picture($img, $x, $y, $w, $h) {
    # an image scaled into the face, see-through parts keep what is there
    $b = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($b)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'Half'; $g.DrawImage($img, (New-Object Drawing.Rectangle 0, 0, $w, $h)); $g.Dispose()
    for ($j = 0; $j -lt $h; $j++) { for ($k = 0; $k -lt $w; $k++) {
        $p = $b.GetPixel($k, $j); if ($p.A -eq 0) { continue }
        $i = (($y + $j) * 64 + $x + $k) * 3; $a = $p.A / 255
        $script:Px[$i] = [byte]($p.B * $a + $script:Px[$i] * (1 - $a)); $script:Px[$i + 1] = [byte]($p.G * $a + $script:Px[$i + 1] * (1 - $a)); $script:Px[$i + 2] = [byte]($p.R * $a + $script:Px[$i + 2] * (1 - $a))
    } }
    $b.Dispose()
}
function Save-Face([string]$path) {
    $b = New-Object Drawing.Bitmap 64, 64, ([Drawing.Imaging.PixelFormat]::Format24bppRgb); $m = New-Object IO.MemoryStream
    try {
        $d = $b.LockBits((New-Object Drawing.Rectangle 0, 0, 64, 64), 'WriteOnly', $b.PixelFormat)
        [Runtime.InteropServices.Marshal]::Copy($script:Px, 0, $d.Scan0, 12288); $b.UnlockBits($d)     # a row is 192 bytes, no padding
        $b.Save($m, [Drawing.Imaging.ImageFormat]::Png); [IO.File]::WriteAllBytes($path, $m.ToArray())
    } finally { $b.Dispose(); $m.Dispose() }
}
function Send-Alert { if ($env:FACE_ALERTS) { Save-Face (Join-Path $env:FACE_ALERTS "$([guid]::NewGuid()).png") } }

function Test-Drawable([string]$plain) {
    # false for text that is mostly letters our small fonts do not have, such as Japanese
    $letters = 0; $missing = 0
    foreach ($ch in $plain.ToCharArray()) { if ([char]::IsLetter($ch)) { $letters++; if (-not $Small[[string]$ch]) { $missing++ } } }
    return $missing * 4 -le $letters
}
function Write-System([string]$text, $x, $y, $w, $h, $c) {
    $b = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($b); $g.TextRenderingHint = 'SingleBitPerPixelGridFit'
    $f = New-Object Drawing.Font 'Segoe UI', 10, ([Drawing.FontStyle]::Regular), ([Drawing.GraphicsUnit]::Pixel)
    $sf = [Drawing.StringFormat]::GenericTypographic.Clone(); $sf.FormatFlags = 0      # else a line that does not fully fit is left out
    $g.DrawString($text, $f, [Drawing.Brushes]::White, (New-Object Drawing.RectangleF -1, -1, ($w + 2), ($h + 14)), $sf)
    for ($j = 0; $j -lt $h; $j++) { for ($k = 0; $k -lt $w; $k++) { if ($b.GetPixel($k, $j).A -gt 128) { Fill-Box ($x + $k) ($y + $j) 1 1 $c } } }
    $f.Dispose(); $g.Dispose(); $b.Dispose()
}
function Split-Lines([string]$plain, $font, $width, $most) {
    # word wrap; the last line ends in .. when there is more
    $lines = New-Object Collections.ArrayList; $line = ''; $cut = $false
    $words = New-Object Collections.Queue (, @($plain -split '\s+' | Where-Object { $_ }))
    while ($words.Count) {
        $word = [string]$words.Dequeue(); $try = if ($line) { "$line $word" } else { $word }
        if ((Get-Width $try $font) -le $width) { $line = $try; continue }
        if ($line) { [void]$lines.Add($line); $line = '' }
        if ($lines.Count -ge $most) { $cut = $true; break }
        while ((Get-Width $word $font) -gt $width) {
            $n = $word.Length; while ($n -gt 1 -and (Get-Width $word.Substring(0, $n) $font) -gt $width) { $n-- }
            [void]$lines.Add($word.Substring(0, $n)); $word = $word.Substring($n)
            if ($lines.Count -ge $most) { $cut = $true; break }
        }
        if ($cut) { break }
        $line = $word
    }
    if (-not $cut -and $line) { if ($lines.Count -lt $most) { [void]$lines.Add($line) } else { $cut = $true } }
    if ($cut) { $l = [string]$lines[$most - 1]; while ($l -and (Get-Width "$l.." $font) -gt $width) { $l = $l.Substring(0, $l.Length - 1) }; $lines[$most - 1] = "$l.." }
    return , $lines
}
function Limit-Text([string]$plain, $font, $width) { while ($plain -and (Get-Width $plain $font) -gt $width) { $plain = $plain.Substring(0, $plain.Length - 1) }; return $plain }
function Limit-Words([string]$plain, $font, $width) {
    # whole words if at least one fits, else as many letters as fit
    if ((Get-Width $plain $font) -le $width) { return $plain }
    $t = $plain; while ($t.Contains(' ')) { $t = $t.Substring(0, $t.LastIndexOf(' ')).TrimEnd(); if ($t -and (Get-Width $t $font) -le $width) { return $t } }
    return Limit-Text $plain $font $width
}

# ---------------- PLAIN PICTURES ----------------
$White = 240, 240, 240; $Muted = 150, 156, 176; $Ground = 14, 15, 24
function Get-Light($c) { return ($c[0] * 299 + $c[1] * 587 + $c[2] * 114) / 1000 }
function Get-Bright($c, $least = 120) {
    # the same colour, light enough to read on black
    $l = Get-Light $c; if ($l -ge $least) { return , $c }
    $f = ($least - $l) / (255 - $l); return , @($c | ForEach-Object { [int]($_ + (255 - $_) * $f) })
}
function Show-Notice([string]$title, $c, [string[]]$lines) {
    # a title bar and one to four short lines
    Clear-Face $Ground; Fill-Box 0 0 64 11 $c
    $ink = if ((Get-Light $c) -gt 150) { $Ground } else { $White }; $t = Get-Plain $title
    $font = if ((Get-Width $t $Mid) -le 62) { $Mid } else { $Small }
    Write-Middle (Limit-Words $t $font 62) $(if ($font -eq $Small) { 3 } else { 2 }) $font $ink
    $y = 38 - 5 * $lines.Count; foreach ($l in $lines) { Write-Middle (Get-Plain $l) $y $(if ((Get-Width $l $Mid) -le 62) { $Mid } else { $Small }) $White; $y += 11 }
    Save-Face $env:FACE_OUTPUT
}
function Show-SetUp([string]$title, $c, [string]$need) {
    # a switch-like slider picture, so it is clear that something has to be chosen first
    Show-Notice $title $c @()
    $n = 0; foreach ($at in 10, 24, 16) { $y = 16 + $n * 6; Fill-Box 12 ($y + 1) 40 1 $Muted; Fill-Box ($at + 8) ($y - 1) 5 5 (90, 220, 255); $n++ }
    Write-Middle 'SET ME UP' 38 $Mid $White; Write-Middle 'IN THE APP' 48 $Small $Muted; Write-Middle (Get-Plain $need) 56 $Small (255, 205, 80)
    Save-Face $env:FACE_OUTPUT
}
function Wait-ForHelp([string]$why) { Write-Output "problem: $why"; while ($true) { Start-Sleep -Seconds 60 } }      # trying again would not help; new settings or keys restart this script

# ---------------- ASKING THE WEB ----------------
Add-Type -AssemblyName System.Web.Extensions
$Json = New-Object Web.Script.Serialization.JavaScriptSerializer; $Json.MaxJsonLength = [int]::MaxValue; $Json.RecursionLimit = 200
$script:WebCode = 0; $script:WebBody = ''       # what the last failed question got back
function Get-Feed([string]$url) {
    $script:WebCode = 0; $script:WebBody = ''
    $q = [Net.WebRequest]::Create($url); $q.Timeout = 25000; $q.ReadWriteTimeout = 25000; $q.UserAgent = 'PixooFaces/1.2'; $q.AutomaticDecompression = 'GZip'      # some servers' deflate is a kind .NET can't read
    try { $r = $q.GetResponse(); $s = New-Object IO.StreamReader $r.GetResponseStream(), ([Text.Encoding]::UTF8); try { $t = $s.ReadToEnd() } finally { $s.Close(); $r.Close() }; return $Json.DeserializeObject($t) }
    catch [Net.WebException] {
        $a = $_.Exception.Response; if (-not $a) { throw }
        $script:WebCode = [int]$a.StatusCode; try { $s = New-Object IO.StreamReader $a.GetResponseStream(); $script:WebBody = $s.ReadToEnd(); $s.Close() } catch { }; $a.Close()
        throw "error $($script:WebCode)"
    }
}
$script:Pictures = @{}
function Get-WebPicture([string]$url) {
    # profile pictures, only from the chat services' own picture servers
    if ($url -notmatch '^https://(cdn\.discordapp\.com|[\w.-]+\.(ggpht|googleusercontent)\.com)/') { return $null }
    if (-not $script:Pictures.ContainsKey($url)) {
        $img = $null
        try { $q = [Net.WebRequest]::Create($url); $q.Timeout = 2500; $q.UserAgent = 'PixooFaces/1.2'; $r = $q.GetResponse(); $ms = New-Object IO.MemoryStream; $r.GetResponseStream().CopyTo($ms); $r.Close(); $img = [Drawing.Image]::FromStream($ms) } catch { }
        if ($script:Pictures.Count -gt 100) { $script:Pictures.Clear() }
        $script:Pictures[$url] = $img
    }
    return $script:Pictures[$url]
}

# ---------------- TIMES, THE WAY THIS PC WRITES THEM ----------------
$Hours24 = [Globalization.CultureInfo]::CurrentCulture.DateTimeFormat.ShortTimePattern -cmatch 'H'
$DayFirst = [Globalization.CultureInfo]::CurrentCulture.DateTimeFormat.ShortDatePattern -match '^d'
function Format-Time([datetime]$t, [bool]$long) {
    if ($Hours24) { return $t.ToString('H:mm', $Inv) }
    if ($long) { return $t.ToString('h:mm tt', $Inv) }
    return $t.ToString('h:mm', $Inv) + $t.ToString('tt', $Inv).Substring(0, 1)
}
function Format-Day([datetime]$t) { return $t.ToString($(if ($DayFirst) { 'd/M' } else { 'M/d' }), $Inv) }

# ---------------- SETTINGS, chosen in the app ----------------
$Channel = (Get-Setting 'CHANNEL' '').ToLowerInvariant() -replace '^.*twitch\.tv/', '' -replace '[/?].*$', '' -replace '^[@#]', ''
$PopUp = Get-Setting 'POPUPS' 'none'        # 'none', 'mentions' (messages with the word below) or 'all'
$Word = (Get-Setting 'WORD' $Channel).TrimStart('@')
$PopUpEvery = 10                            # seconds. Messages in between are counted on the next pop-up

$BarColor = 100, 65, 165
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
    $script:Latest = @(@($script:Latest) + $m | Select-Object -Last 3); $script:Changed = $true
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
