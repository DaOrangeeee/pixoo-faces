# A Minecraft server's players for the Pixoo Faces app.
# Asks the server for its public player count, the same way the game's server list does. Java Edition only.
# With "Run in background" on, it pops up when the server goes down and when it is back.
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
