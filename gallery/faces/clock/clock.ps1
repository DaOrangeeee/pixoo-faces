# A clock for the Pixoo Faces app. Sends a new picture once a minute, right when the minute changes.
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

# ---------------- NICER DRAWING, for the styles ----------------
function Mix-Color($a, $b, [double]$f) { return , @([int]($a[0] + ($b[0] - $a[0]) * $f), [int]($a[1] + ($b[1] - $a[1]) * $f), [int]($a[2] + ($b[2] - $a[2]) * $f)) }
function Fill-Down($x, $y, $w, $h, $from, $to) { for ($n = 0; $n -lt $h; $n++) { Fill-Box $x ($y + $n) $w 1 (Mix-Color $from $to ($n / [Math]::Max(1, $h - 1))) } }
function Fill-Round($x, $y, $w, $h, $c) { Fill-Box ($x + 1) $y ($w - 2) $h $c; Fill-Box $x ($y + 1) $w ($h - 2) $c }      # a box without its corners
function Set-Dot([int]$x, [int]$y, $c, [double]$a = 1) {
    if ($x -lt 0 -or $x -gt 63 -or $y -lt 0 -or $y -gt 63 -or $a -le 0) { return }; if ($a -gt 1) { $a = 1 }
    $i = ($y * 64 + $x) * 3; $b = 1 - $a
    $script:Px[$i] = [byte]($c[2] * $a + $script:Px[$i] * $b); $script:Px[$i + 1] = [byte]($c[1] * $a + $script:Px[$i + 1] * $b); $script:Px[$i + 2] = [byte]($c[0] * $a + $script:Px[$i + 2] * $b)
}
function Fill-Shade($x, $y, $w, $h, $c, [double]$a) { for ($j = $y; $j -lt $y + $h; $j++) { for ($k = $x; $k -lt $x + $w; $k++) { Set-Dot $k $j $c $a } } }      # see-through
function Fill-Disc([double]$cx, [double]$cy, [double]$r, $c, [double]$a = 1) {
    # a round shape with soft edges
    for ($j = [int][Math]::Floor($cy - $r - 1); $j -le $cy + $r + 1; $j++) { for ($k = [int][Math]::Floor($cx - $r - 1); $k -le $cx + $r + 1; $k++) {
        $d = $r + 0.5 - [Math]::Sqrt(($k - $cx) * ($k - $cx) + ($j - $cy) * ($j - $cy)); if ($d -gt 0) { Set-Dot $k $j $c ([Math]::Min(1.0, $d) * $a) }
    } }
}
function Draw-Line([double]$x0, [double]$y0, [double]$x1, [double]$y1, [double]$thick, $c) {
    # a smooth line of any direction
    $dx = $x1 - $x0; $dy = $y1 - $y0; $long = [Math]::Max(0.001, $dx * $dx + $dy * $dy); $half = $thick / 2
    for ($j = [int][Math]::Floor([Math]::Min($y0, $y1) - $half - 1); $j -le [Math]::Max($y0, $y1) + $half + 1; $j++) { for ($k = [int][Math]::Floor([Math]::Min($x0, $x1) - $half - 1); $k -le [Math]::Max($x0, $x1) + $half + 1; $k++) {
        $t = (($k - $x0) * $dx + ($j - $y0) * $dy) / $long; if ($t -lt 0) { $t = 0 } elseif ($t -gt 1) { $t = 1 }
        $ex = $k - $x0 - $t * $dx; $ey = $j - $y0 - $t * $dy; $d = $half + 0.5 - [Math]::Sqrt($ex * $ex + $ey * $ey); if ($d -gt 0) { Set-Dot $k $j $c $d }
    } }
}
function Write-Shaded([string]$plain, $x, $y, $font, $from, $to, $scale = 1) {
    # letters that change colour from top to bottom
    foreach ($ch in $plain.ToCharArray()) {
        $g = $font[[string]$ch]; if (-not $g) { $x += 3 * $scale; continue }
        for ($r = 0; $r -lt $g.Length; $r++) { $c = Mix-Color $from $to ($r / [Math]::Max(1, $g.Length - 1)); $row = $g[$r]; for ($k = 0; $k -lt $row.Length; $k++) { if ($row[$k] -eq '#') { Fill-Box ($x + $k * $scale) ($y + $r * $scale) $scale $scale $c } } }
        $x += ($g[0].Length + 1) * $scale
    }
}
function Test-Letters([string]$plain, $font) { foreach ($ch in $plain.ToCharArray()) { if ($ch -ne ' ' -and -not $font[[string]$ch]) { return $false } }; return $true }      # can this font draw all of it?
function Limit-Name([string]$plain, $font, $width) { $t = Limit-Words $plain $font $width; if ((Get-Width $t $font) * 2 -lt $width -and $t -ne $plain) { $t = (Limit-Text $plain $font $width).TrimEnd() }; return $t }      # whole words, unless too little would be left
function Write-Clear([string]$plain, $x, $y, $font, $c, $scale = 1, $edge = @(0, 0, 0)) {
    # letters with a dark edge, to read well on a picture
    foreach ($d in @(1, 0), @(0, 1), @(1, 1), @(-1, 0), @(0, -1)) { Write-Text $plain ($x + $d[0]) ($y + $d[1]) $font $edge $scale }
    Write-Text $plain $x $y $font $c $scale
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
$Use24 = (Get-Setting 'HOURS' '12') -eq '24'
$Theme = Get-Setting 'THEME' 'sunset'
$ShowDate = (Get-Setting 'DATE' '1') -eq '1'
$Style = Get-Setting 'STYLE' 'digits'      # digits, stacked, flip, round, landscape or words

# top and bottom colour of the digits, colour of the small text, background
$Themes = @{
    sunset = @((255, 214, 90), (255, 84, 112), (255, 170, 120), (20, 10, 30))
    ocean  = @((140, 245, 255), (40, 120, 255), (120, 190, 255), (4, 14, 34))
    forest = @((210, 255, 120), (40, 190, 100), (140, 220, 140), (6, 22, 14))
    candy  = @((255, 150, 230), (150, 110, 255), (230, 170, 255), (24, 8, 34))
    white  = @((255, 255, 255), (200, 206, 220), (150, 156, 176), (0, 0, 0))
    night  = @((190, 30, 20), (130, 16, 12), (120, 20, 14), (0, 0, 0))
}
if (-not $Themes.ContainsKey($Theme)) { $Theme = 'sunset' }
$From, $To, $Soft, $Back = $Themes[$Theme]

# Digits 6 wide and 10 high, drawn at double size
$Digits = @{}
Add-Font $Digits @'
0 .####. ###### ##..## ##..## ##..## ##..## ##..## ##..## ###### .####.
1 ..##.. .###.. ####.. ..##.. ..##.. ..##.. ..##.. ..##.. ###### ######
2 .####. ###### ##..## ....## ...### ..###. .###.. ###... ###### ######
3 #####. ###### ....## ....## .####. .####. ....## ....## ###### #####.
4 ##..## ##..## ##..## ##..## ###### ###### ....## ....## ....## ....##
5 ###### ###### ##.... #####. ###### ....## ....## ##..## ###### .####.
6 .####. #####. ##.... ##.... #####. ###### ##..## ##..## ###### .####.
7 ###### ###### ....## ....## ...##. ...##. ..##.. ..##.. ..##.. ..##..
8 .####. ###### ##..## ##..## .####. .####. ##..## ##..## ###### .####.
9 .####. ###### ##..## ##..## ###### .##### ....## ....## .##### .####.
'@
function Get-Shade($row) { $f = $row / 9; return , @(0..2 | ForEach-Object { [int]($From[$_] + ($To[$_] - $From[$_]) * $f) }) }
function Show-Digits([datetime]$t) {
    Clear-Face $Back
    $h = if ($Use24) { $t.ToString('HH', $Inv) } else { $t.ToString('%h', $Inv) }; $text = $h + $t.ToString('mm', $Inv)
    $y = if ($ShowDate) { 22 } elseif ($Use24) { 22 } else { 17 }
    $x = [Math]::Floor((64 - ($text.Length * 14 + 4)) / 2) + 1         # digits 12 wide with gaps of 2, the colon takes 4 more
    for ($i = 0; $i -lt $text.Length; $i++) {
        if ($i -eq $h.Length) { Fill-Box $x ($y + 5) 3 3 (Get-Shade 3); Fill-Box $x ($y + 12) 3 3 (Get-Shade 6); $x += 4 }
        $g = $Digits[[string]$text[$i]]
        for ($r = 0; $r -lt 10; $r++) { $c = Get-Shade $r; for ($k = 0; $k -lt 6; $k++) { if ($g[$r][$k] -eq '#') { Fill-Box ($x + $k * 2) ($y + $r * 2) 2 2 $c } } }
        $x += 14
    }
    $half = $t.ToString('tt', $Inv)
    if ($ShowDate) {
        $day = $t.ToString('dddd', $Inv).ToUpperInvariant()
        if ($Use24) { Write-Middle $day 9 $Mid $Soft }
        else { if ((Get-Width $day $Mid) -gt 47) { $day = $t.ToString('ddd', $Inv).ToUpperInvariant() }; Write-Text $day 3 9 $Mid $Soft; Write-Right $half 60 9 $Mid $To }
        $date = if ($DayFirst) { $t.ToString('d MMM', $Inv) } else { $t.ToString('MMM d', $Inv) }
        Write-Middle $date.ToUpperInvariant() 48 $Big $Soft
    } elseif (-not $Use24) { Write-Middle $half 43 $Big $Soft }
}
function Write-Digits([string]$text, $x, $y, $scale, $a, $b) { foreach ($ch in $text.ToCharArray()) { Write-Shaded ([string]$ch) $x $y $Digits $a $b $scale; $x += 6 * $scale + 2 } }

# ---------------- STACKED: hours over minutes, as large as they go ----------------
function Show-Stacked([datetime]$t) {
    Clear-Face $Back; $between = Mix-Color $From $To 0.5
    $h = if ($Use24) { $t.ToString('HH', $Inv) } else { $t.ToString('hh', $Inv) }; $left = if ($ShowDate -or -not $Use24) { 2 } else { 13 }
    if (-not $Use24 -and $h[0] -eq '0') { $dim = Mix-Color $Back $From 0.13; Write-Digits '0' $left 1 3 $dim $dim; Write-Digits $h.Substring(1) ($left + 20) 1 3 $From $between } else { Write-Digits $h $left 1 3 $From $between }
    Write-Digits $t.ToString('mm', $Inv) $left 33 3 $between $To
    if ($ShowDate) {
        Write-Beside2 $t.ToString('ddd', $Inv) 3 $Mid $Soft; Fill-Box 46 13 14 1 (Mix-Color $Back $Soft 0.4)
        Write-Beside2 $t.ToString('MMM', $Inv) 17 $Small $Soft; $d = $t.ToString('%d', $Inv); Write-Shaded $d (53 - [Math]::Floor((Get-Width $d $Digits) / 2)) 25 $Digits $From $To
    }
    if (-not $Use24) { Write-Beside2 $t.ToString('tt', $Inv) 54 $Mid $To }
}
function Write-Beside2([string]$text, $y, $font, $c) { $text = $text.ToUpperInvariant(); Write-Text $text (53 - [Math]::Floor((Get-Width $text $font) / 2)) $y $font $c }

# ---------------- FLIP: two cards that turn, like in an old station ----------------
function Show-Card([string]$text, $x, $y) {
    Fill-Round $x ($y + 1) 30 35 (0, 0, 0); Fill-Round $x $y 30 34 (58, 61, 74)
    Fill-Down ($x + 1) ($y + 1) 28 16 (52, 55, 68) (40, 42, 53); Fill-Down ($x + 1) ($y + 18) 28 15 (33, 35, 44) (26, 27, 35)
    if ($text.Length -eq 1) { Write-Digits $text ($x + 9) ($y + 7) 2 $From $To } else { Write-Digits $text ($x + 2) ($y + 7) 2 $From $To }
    Fill-Box $x ($y + 17) 30 1 (10, 10, 14); Fill-Box ($x - 1) ($y + 15) 2 5 (120, 126, 146); Fill-Box ($x + 29) ($y + 15) 2 5 (120, 126, 146)
}
function Show-Flip([datetime]$t) {
    Clear-Face (0, 0, 0); Fill-Down 0 0 64 64 (Mix-Color $Back (0, 0, 0) 0.2) (Mix-Color $Back $To 0.10)
    $y = if ($ShowDate) { 14 } elseif ($Use24) { 15 } else { 10 }
    Show-Card $(if ($Use24) { $t.ToString('HH', $Inv) } else { $t.ToString('%h', $Inv) }) 1 $y; Show-Card $t.ToString('mm', $Inv) 33 $y
    if ($ShowDate) {
        $day = $t.ToString('dddd', $Inv).ToUpperInvariant(); $half = if ($Use24) { '' } else { $t.ToString('tt', $Inv) }
        if ($half) { if ((Get-Width $day $Mid) -gt 47) { $day = $day.Substring(0, 3) }; Write-Text $day 2 4 $Mid $Soft; Write-Right $half 61 4 $Mid $To } else { Write-Middle $day 4 $Mid $Soft }
        Write-Middle $(if ($DayFirst) { $t.ToString('d MMMM', $Inv) } else { $t.ToString('MMMM d', $Inv) }).ToUpperInvariant() 53 $Mid $Soft
    } elseif (-not $Use24) { Write-Middle $t.ToString('tt', $Inv) 51 $Big $Soft }
}

# ---------------- ROUND: a clock with hands ----------------
function Show-Round([datetime]$t) {
    Clear-Face (0, 0, 0); $c = 31.5
    Fill-Disc $c $c 31 (Mix-Color $Back $To 0.55); Fill-Disc $c $c 29.4 (Mix-Color $Back (0, 0, 0) 0.15)
    for ($n = 0; $n -lt 60; $n += 5) {
        $a = $n * [Math]::PI / 30; $sin = [Math]::Sin($a); $cos = [Math]::Cos($a); $long = if ($n % 15) { 25.5 } else { 23 }
        Draw-Line ($c + $sin * $long) ($c - $cos * $long) ($c + $sin * 27.2) ($c - $cos * 27.2) $(if ($n % 15) { 1 } else { 2 }) $(if ($n % 15) { Mix-Color $Back $Soft 0.75 } else { $Soft })
    }
    # the words go above or below the middle, wherever the hands leave more room
    $hourAt = ($t.Hour % 12) * 30 + $t.Minute / 2; $minuteAt = $t.Minute * 6; $up = [Math]::Min([Math]::Min($hourAt, 360 - $hourAt), [Math]::Min($minuteAt, 360 - $minuteAt)); $below = [Math]::Min([Math]::Abs($hourAt - 180), [Math]::Abs($minuteAt - 180)); $y = if ($up -gt $below) { 15 } else { 43 }
    if ($ShowDate) { Write-Middle ($t.ToString('ddd', $Inv).ToUpperInvariant() + ' ' + $t.ToString('%d', $Inv)) $y $Small (Mix-Color $Back $Soft 0.85) } elseif (-not $Use24) { Write-Middle $t.ToString('tt', $Inv) $y $Small (Mix-Color $Back $Soft 0.7) }
    $a = ($t.Hour % 12 + $t.Minute / 60) * [Math]::PI / 6; Draw-Line $c $c ($c + [Math]::Sin($a) * 14) ($c - [Math]::Cos($a) * 14) 3.6 $From
    $a = $t.Minute * [Math]::PI / 30; Draw-Line ($c - [Math]::Sin($a) * 4) ($c + [Math]::Cos($a) * 4) ($c + [Math]::Sin($a) * 22.5) ($c - [Math]::Cos($a) * 22.5) 2 $To
    Fill-Disc $c $c 2.6 $To; Fill-Disc $c $c 1 $Back
}

# ---------------- LANDSCAPE: hills under a sky that follows the day ----------------
# hour, top of the sky, bottom of the sky, far hills, near hills
$Skies = @(
    @(0, @(4, 6, 24), @(18, 24, 62), @(16, 20, 46), @(6, 9, 22)), @(4.5, @(8, 10, 40), @(50, 40, 90), @(24, 24, 56), @(8, 11, 26)), @(6, @(44, 52, 120), @(255, 138, 96), @(78, 56, 98), @(26, 24, 46)),
    @(7.5, @(70, 140, 224), @(255, 214, 150), @(70, 112, 120), @(28, 62, 50)), @(10, @(36, 120, 230), @(150, 214, 255), @(76, 150, 128), @(30, 98, 58)), @(16, @(40, 118, 224), @(170, 216, 250), @(80, 148, 120), @(32, 96, 56)),
    @(18, @(74, 82, 178), @(255, 172, 84), @(112, 78, 104), @(42, 44, 48)), @(19.5, @(48, 32, 104), @(248, 88, 92), @(76, 38, 86), @(24, 16, 40)), @(21, @(12, 12, 48), @(64, 42, 102), @(30, 26, 62), @(9, 10, 28)), @(24, @(4, 6, 24), @(18, 24, 62), @(16, 20, 46), @(6, 9, 22)))
function Show-Landscape([datetime]$t) {
    $now = $t.Hour + $t.Minute / 60; $n = 0; while ($Skies[$n + 1][0] -le $now) { $n++ }
    $f = ($now - $Skies[$n][0]) / ($Skies[$n + 1][0] - $Skies[$n][0]); $c = 1..4 | ForEach-Object { , (Mix-Color $Skies[$n][$_] $Skies[$n + 1][$_] $f) }
    Clear-Face $null; Fill-Down 0 0 64 50 $c[0] $c[1]
    $dark = if ($now -lt 5 -or $now -gt 20.5) { 1 } elseif ($now -lt 6.5) { (6.5 - $now) / 1.5 } elseif ($now -gt 19) { ($now - 19) / 1.5 } else { 0 }
    if ($dark -gt 0) { foreach ($s in (3, 4), (11, 30), (19, 2), (27, 33), (35, 5), (44, 31), (52, 3), (60, 8), (6, 36), (57, 35), (38, 38), (23, 39)) { Set-Dot $s[0] $s[1] (255, 255, 255) ($dark * (0.45 + ($s[0] % 5) / 9)) } }
    # the sun crosses from 6 to 20, the moon the rest of the night
    if ($now -ge 5.6 -and $now -le 20.4) { $p = ($now - 6) / 14; $x = 4 + 56 * $p; $y = 45 - 35 * [Math]::Sin([Math]::PI * [Math]::Max(0.0, [Math]::Min(1.0, $p))); $sun = Mix-Color (255, 150, 80) (255, 240, 170) ([Math]::Max(0.0, [Math]::Min(1.0, (44 - $y) / 20))); Fill-Disc $x $y 9 $sun 0.16; Fill-Disc $x $y 7 $sun 0.25; Fill-Disc $x $y 5 $sun }
    else { $p = (($now + 4) % 24) / 9.6; $x = 6 + 52 * $p; $y = 44 - 33 * [Math]::Sin([Math]::PI * $p); Fill-Disc $x $y 7 (200, 214, 255) 0.14; Fill-Disc $x $y 4.4 (236, 240, 255); Fill-Disc ($x - 1) ($y - 1) 1 (196, 204, 230); Fill-Disc ($x + 1.6) ($y + 1.4) 0.7 (196, 204, 230) }
    for ($x = 0; $x -lt 64; $x++) {
        $far = [int](43 - 4 * [Math]::Sin($x / 9 + 0.6) - 2.5 * [Math]::Sin($x / 4.3)); $near = [int](52 - 3.4 * [Math]::Sin($x / 13 + 3.6) - 1.2 * [Math]::Sin($x / 5))
        for ($y = $far; $y -lt $near; $y++) { Set-Dot $x $y (Mix-Color $c[2] $c[1] ([Math]::Min(1.0, ($y - $far) / 22))) }
        Fill-Box $x $near 1 (64 - $near) $c[3]; Set-Dot $x $near (Mix-Color $c[3] $c[1] 0.28)
    }
    # pines and a small house whose window is lit in the evening
    foreach ($p in (5, 53), (10, 54), (58, 51), (53, 52)) { for ($k = 0; $k -lt 7; $k++) { $w = [Math]::Floor($k / 2); Fill-Box ($p[0] - $w) ($p[1] - 6 + $k) (2 * $w + 1) 1 (Mix-Color $c[3] (0, 0, 0) 0.35) } }
    Fill-Box 43 49 6 4 (Mix-Color $c[3] (90, 60, 50) 0.55); foreach ($k in 0..2) { Fill-Box (42 + $k) (48 - $k) (8 - 2 * $k) 1 (Mix-Color $c[3] (130, 60, 50) 0.6) }; Fill-Box 45 50 2 2 $(if ($dark -gt 0.2) { 255, 214, 110 } else { Mix-Color $c[3] $c[0] 0.6 })
    $h = if ($Use24) { $t.ToString('HH', $Inv) } else { $t.ToString('%h', $Inv) }; $text = $h + $t.ToString('mm', $Inv); $x0 = [Math]::Floor((64 - ($text.Length * 14 + 4)) / 2) + 1
    foreach ($pass in @(1, 1, 1), @(0, 1, 1), @(1, 0, 1), @(0, 0, 0)) {
        $x = $x0 + $pass[0]; $y = 10 + $pass[1]
        for ($i = 0; $i -lt $text.Length; $i++) {
            if ($pass[2]) { $a = $b = Mix-Color $c[0] (0, 0, 0) 0.72 } else { $a = 255, 255, 255; $b = Mix-Color (255, 255, 255) $c[1] 0.3 }
            if ($i -eq $h.Length) { Fill-Box $x ($y + 5) 3 3 $a; Fill-Box $x ($y + 12) 3 3 $b; $x += 4 }
            Write-Shaded ([string]$text[$i]) $x $y $Digits $a $b 2; $x += 14
        }
    }
    if ($ShowDate) { $d = $t.ToString('ddd ', $Inv) + $(if ($DayFirst) { $t.ToString('d MMM', $Inv) } else { $t.ToString('MMM d', $Inv) }); if (-not $Use24) { $d += $t.ToString(' tt', $Inv) }; Write-Middle $d.ToUpperInvariant() 58 $Small (Mix-Color (255, 255, 255) $c[1] 0.25) }
    elseif (-not $Use24) { Write-Middle $t.ToString('tt', $Inv) 58 $Small (235, 235, 240) }
}

# ---------------- WORDS: the time as a sentence, with a dot for each extra minute ----------------
$Letters = 'ITLISASTIME', 'ACQUARTERDC', 'TWENTYFIVEX', 'HALFBTENFTO', 'PASTERUNINE', 'ONESIXTHREE', 'FOURFIVETWO', 'EIGHTELEVEN', 'SEVENTWELVE', 'TENSEOCLOCK'
function Show-Words([datetime]$t) {
    Clear-Face (Mix-Color $Back (0, 0, 0) 0.35)
    $part = [Math]::Floor($t.Minute / 5); $hour = $t.Hour; if ($part -gt 6) { $hour++ }
    # row, first letter, how many
    $lit = @(, @(0, 0, 2)) + , @(0, 3, 2) + , @((9, 0, 3), (5, 0, 3), (6, 8, 3), (5, 6, 5), (6, 0, 4), (6, 4, 4), (5, 3, 3), (8, 0, 5), (7, 0, 5), (4, 7, 4), (9, 0, 3), (7, 5, 6), (8, 5, 6))[$(if ($hour % 12) { $hour % 12 } else { 12 })]
    switch ($part) {
        0 { $lit += , @(9, 5, 6) }
        { $_ -in 1, 5, 7, 11 } { $lit += , @(2, 6, 4) } { $_ -in 2, 10 } { $lit += , @(3, 5, 3) } { $_ -in 3, 9 } { $lit += , @(1, 0, 1); $lit += , @(1, 2, 7) } { $_ -in 4, 5, 7, 8 } { $lit += , @(2, 0, 6) } 6 { $lit += , @(3, 0, 4) }
        { $_ -ge 1 -and $_ -le 6 } { $lit += , @(4, 0, 4) } { $_ -gt 6 } { $lit += , @(3, 9, 2) }
    }
    $on = @{}; foreach ($w in $lit) { for ($k = 0; $k -lt $w[2]; $k++) { $on[$w[0] * 20 + $w[1] + $k] = $true } }
    $dim = Mix-Color $Back $Soft 0.16
    for ($r = 0; $r -lt 10; $r++) { $c = Mix-Color $From $To ($r / 9); for ($k = 0; $k -lt 11; $k++) { $ch = [string]$Letters[$r][$k]; Write-Text $ch ([Math]::Floor($k * 5.9) + 2 - [Math]::Floor($Small[$ch][0].Length / 2)) ($r * 6 + 1) $Small $(if ($on[$r * 20 + $k]) { $c } else { $dim }) } }
    for ($k = 0; $k -lt 4; $k++) { Fill-Box (25 + $k * 4) 62 2 1 $(if ($k -lt $t.Minute % 5) { $To } else { $dim }) }
}
function Show-Clock([datetime]$t) {
    switch ($Style) { 'stacked' { Show-Stacked $t } 'flip' { Show-Flip $t } 'round' { Show-Round $t } 'landscape' { Show-Landscape $t } 'words' { Show-Words $t } default { Show-Digits $t } }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- RUN ----------------
if ($env:PIXOO_FACE_NOW) { Show-Clock ([datetime]::Parse($env:PIXOO_FACE_NOW, $Inv)); Write-Output 'ok'; exit 0 }      # automated tests: draw this time once
$shown = ''
while ($true) {
    $now = [datetime]::Now; $minute = $now.ToString('yyyy-MM-dd HH:mm', $Inv)
    if ($minute -ne $shown) { [TimeZoneInfo]::ClearCachedData(); $now = [datetime]::Now; Show-Clock $now; $shown = $minute; Write-Output 'ok' }
    # short waits, so the clock is right soon after the PC wakes up or its time changes
    Start-Sleep -Milliseconds ([Math]::Max(20, [Math]::Min(1000, 60010 - ([datetime]::Now.Second * 1000 + [datetime]::Now.Millisecond))))
}
