# The weather for the Pixoo Faces app: now, today and the next three days.
# Free data from open-meteo.com, no account or key. Checks every 15 minutes.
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
$City = Get-Setting 'CITY' ''
$Units = if ((Get-Setting 'UNITS' 'f') -eq 'c') { 'celsius' } else { 'fahrenheit' }

$Sky = 40, 110, 200
$FindUrl = 'https://geocoding-api.open-meteo.com/v1/search'; $WeatherUrl = 'https://api.open-meteo.com/v1/forecast'; $Every = 900; $Retry = 60
if ($TestWeb) { $FindUrl = "$TestWeb/v1/search"; $WeatherUrl = "$TestWeb/v1/forecast"; $Every = 1; $Retry = 1 }

# ---------------- ICONS ----------------
# 11 wide and 9 high. Y sun, M moon, C cloud, G its shadow, B rain, W snow, L lightning
$Paint = @{ 'Y' = (255, 205, 60); 'M' = (225, 230, 255); 'C' = (225, 232, 245); 'G' = (140, 152, 178); 'B' = (80, 170, 255); 'W' = (255, 255, 255); 'L' = (255, 220, 50) }
$Icons = @{
    sun    = '.....Y.....', '.Y.......Y.', '....YYY....', '...YYYYY...', 'Y..YYYYY..Y', '...YYYYY...', '....YYY....', '.Y.......Y.', '.....Y.....'
    moon   = '....MMM....', '...MMM.....', '..MMM......', '..MMM......', '..MMM......', '..MMMM...M.', '...MMMMMMM.', '....MMMMM..', '...........'
    partly = '......Y....', '...Y.....Y.', '.....YYY...', '....YYYYY..', '..CCCYYYY.Y', '.CCCCCYYY..', 'CCCCCCCC...', 'CCCCCCCCC..', '.GGGGGGG...'
    cloudy = '......MM...', '.....MM....', '.....MM....', '.....MMM..M', '..CCC.MMMM.', '.CCCCC.MM..', 'CCCCCCCC...', 'CCCCCCCCC..', '.GGGGGGG...'
    cloud  = '...........', '....CCC....', '...CCCCC...', '.CCCCCCCCC.', 'CCCCCCCCCCC', 'CCCCCCCCCCC', '.GGGGGGGGG.', '...........', '...........'
    rain   = '....CCC....', '..CCCCCCC..', '.CCCCCCCCC.', 'CCCCCCCCCCC', '.GGGGGGGGG.', '...........', '..B..B..B..', '.B..B..B...', '...........'
    snow   = '....CCC....', '..CCCCCCC..', '.CCCCCCCCC.', 'CCCCCCCCCCC', '.GGGGGGGGG.', '..W...W....', '....W...W..', '..W...W....', '....W...W..'
    storm  = '....GGG....', '..GGGGGGG..', '.GGGGGGGGG.', 'GGGGGGGGGGG', '.GGGGLGGGG.', '....LL.....', '...LLLL....', '.....L.....', '....L......'
    fog    = '...........', '.CCCCCCC...', '...........', '...GGGGGGG.', '...........', 'CCCCCCCC...', '...........', '..GGGGGGGGG', '...........'
}
function Get-Kind([int]$code, [bool]$day) {
    # the World Meteorological Organization's weather numbers -> icon and word
    switch ($code) {
        { $_ -le 1 } { if ($day) { return 'sun', 'SUNNY' } else { return 'moon', 'CLEAR' } }
        2 { if ($day) { return 'partly', 'PARTLY' } else { return 'cloudy', 'PARTLY' } }
        3 { return 'cloud', 'CLOUDY' }
        { $_ -in 45, 48 } { return 'fog', 'FOG' }
        { $_ -in 71, 73, 75, 77, 85, 86 } { return 'snow', 'SNOW' }
        { $_ -ge 95 } { return 'storm', 'STORM' }
        { $_ -in 56, 57, 66, 67 } { return 'rain', 'ICY' }
        default { return 'rain', 'RAIN' }
    }
}
function Draw-Icon([string]$name, $x, $y, $scale) {
    $rows = $Icons[$name]
    for ($r = 0; $r -lt 9; $r++) { for ($k = 0; $k -lt 11; $k++) { $p = [string]$rows[$r][$k]; if ($p -ne '.') { Fill-Box ($x + $k * $scale) ($y + $r * $scale) $scale $scale $Paint[$p] } } }
}

# ---------------- ASKING ----------------
$States = @{}; 'AL Alabama;AK Alaska;AZ Arizona;AR Arkansas;CA California;CO Colorado;CT Connecticut;DE Delaware;FL Florida;GA Georgia;HI Hawaii;ID Idaho;IL Illinois;IN Indiana;IA Iowa;KS Kansas;KY Kentucky;LA Louisiana;ME Maine;MD Maryland;MA Massachusetts;MI Michigan;MN Minnesota;MS Mississippi;MO Missouri;MT Montana;NE Nebraska;NV Nevada;NH New Hampshire;NJ New Jersey;NM New Mexico;NY New York;NC North Carolina;ND North Dakota;OH Ohio;OK Oklahoma;OR Oregon;PA Pennsylvania;RI Rhode Island;SC South Carolina;SD South Dakota;TN Tennessee;TX Texas;UT Utah;VT Vermont;VA Virginia;WA Washington;WV West Virginia;WI Wisconsin;WY Wyoming'.Split(';') | ForEach-Object { $States[$_.Substring(0, 2)] = $_.Substring(3) }
function Find-City {
    # 'Portland', 'Portland, Maine' and 'Portland ME' all work
    $tries = @($City)
    if ($City -notmatch ',' -and $City -match '^(.+)\s+(\S+)$') { $tries += "$($Matches[1]), $($Matches[2])" }
    if ($City -match '^(.+?)(,\s*|\s+)([A-Za-z]{2})$' -and $States[$Matches[3].ToUpperInvariant()]) {
        # as typed, 'Portland ME' would find Portland Meadows
        $full = "$($Matches[1]), $($States[$Matches[3].ToUpperInvariant()])"; if ($Matches[2] -match ',') { $tries += $full } else { $tries = @($full) + $tries }
    }
    foreach ($t in $tries) { $a = Get-Feed "${FindUrl}?count=1&language=en&format=json&name=$([Uri]::EscapeDataString($t))"; $r = @($a.results | Where-Object { $_ }); if ($r.Count) { return $r[0] } }
    return $null
}
function Get-Weather($place) {
    $lat = ([double]$place.latitude).ToString($Inv); $lon = ([double]$place.longitude).ToString($Inv)
    return Get-Feed "${WeatherUrl}?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&temperature_unit=$Units&timezone=auto&forecast_days=4"
}

# ---------------- THE PICTURE ----------------
$Warm = 255, 170, 80; $Cool = 120, 190, 255
function Format-Degrees($v) { return [string][int][Math]::Round([double]$v, [MidpointRounding]::AwayFromZero) }
function Show-Weather([string]$name, $w) {
    Clear-Face (8, 14, 30)
    $kind = Get-Kind ([int]$w.current.weather_code) ([int]$w.current.is_day -eq 1); $d = $w.daily
    Fill-Box 0 0 64 8 $Sky
    $n = Get-Plain $name; if (Test-Drawable $n) { Write-Middle (Limit-Text $n $Small 62) 2 $Small $White } else { Write-Middle $kind[1] 2 $Small $White }
    Draw-Icon $kind[0] 1 11 2
    $t = Format-Degrees $w.current.temperature_2m; $wide = ((Get-Width $t $Big) + 1) * 2 - 2; $x = 26 + [Math]::Max(0, [Math]::Floor((33 - $wide) / 2))
    Write-Text $t $x 11 $Big $White 2; $x += $wide + 1; Fill-Box $x 11 3 1 $White; Fill-Box $x 13 3 1 $White; Fill-Box $x 12 1 1 $White; Fill-Box ($x + 2) 12 1 1 $White
    $high = Format-Degrees $d.temperature_2m_max[0]; $low = Format-Degrees $d.temperature_2m_min[0]
    $x = 44 - [Math]::Floor(((Get-Width $high $Small) + (Get-Width $low $Small) + 5) / 2)
    Write-Text $high $x 27 $Small $Warm; $x += (Get-Width $high $Small) + 1; Write-Text '/' $x 27 $Small $Muted; Write-Text $low ($x + 4) 27 $Small $Cool
    Fill-Box 0 33 64 1 (40, 60, 100)
    for ($i = 1; $i -le 3; $i++) {
        $left = 21 * ($i - 1) + 1; $c = Get-Kind ([int]$d.weather_code[$i]) $true
        $day = [datetime]::ParseExact([string]$d.time[$i], 'yyyy-MM-dd', $Inv).ToString('ddd', $Inv).ToUpperInvariant()
        Write-Text $day ($left + [Math]::Floor((20 - (Get-Width $day $Small)) / 2)) 35 $Small $Muted
        Draw-Icon $c[0] ($left + 4) 41 1
        $high = Format-Degrees $d.temperature_2m_max[$i]; $low = Format-Degrees $d.temperature_2m_min[$i]
        Write-Text $high ($left + [Math]::Ceiling((20 - (Get-Width $high $Small)) / 2)) 52 $Small $Warm
        Write-Text $low ($left + [Math]::Ceiling((20 - (Get-Width $low $Small)) / 2)) 58 $Small $Cool
    }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- RUN ----------------
if (-not $City) { Show-SetUp 'WEATHER' $Sky 'YOUR CITY'; Wait-ForHelp 'Type your city under Set up.' }
$place = $null; $drawn = $false
while ($true) {
    $wait = $Every
    try {
        if (-not $place) { $place = Find-City; if (-not $place) { Show-Notice 'WEATHER' $Sky ('CITY', 'NOT FOUND'); Wait-ForHelp "No city named '$City' was found. Try only the city, or add the state or country, like Portland, Maine." } }
        $w = Get-Weather $place
        Show-Weather ([string]$place.name) $w; $drawn = $true; Write-Output 'ok'
    } catch {
        $wait = $Retry; Write-Output "problem: Can't get the weather right now. Trying again by itself."
        if (-not $drawn) { Show-Notice 'WEATHER' $Sky ('NO ANSWER', 'TRYING AGAIN'); $drawn = $true }
    }
    $until = [datetime]::UtcNow.AddSeconds($wait); while ([datetime]::UtcNow -lt $until) { Start-Sleep -Milliseconds ([Math]::Min(2000, $wait * 1000)) }
}
