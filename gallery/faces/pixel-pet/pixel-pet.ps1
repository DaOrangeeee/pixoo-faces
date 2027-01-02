# A pet that lives on your Pixoo. It sleeps, eats, plays and grows up over the weeks. For the Pixoo Faces app. Nothing leaves this PC.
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
# More tools for the useful faces: a clock for tests, simple art, cities, and the loop that keeps a face going. Needs base.ps1.
$Shift = [timespan]::Zero; if ($env:PIXOO_FACE_NOW) { $Shift = [datetime]::Parse($env:PIXOO_FACE_NOW, $Inv) - [datetime]::Now }      # automated tests
function Get-Now { return [datetime]::Now + $Shift }
function Get-UtcNow { return [datetime]::UtcNow + $Shift }
$Gray = 150, 156, 176; $Yellow = 255, 205, 80; $Sky2 = 120, 190, 255; $Lime = 90, 230, 130; $Coral = 255, 100, 90

function Draw-Art($rows, [int]$x, [int]$y, $colors, [int]$scale = 1) {
    # pixel art: every letter is a colour, a dot is see-through
    for ($r = 0; $r -lt $rows.Count; $r++) { for ($k = 0; $k -lt $rows[$r].Length; $k++) { $p = [string]$rows[$r][$k]; if ($p -ne '.') { Fill-Box ($x + $k * $scale) ($y + $r * $scale) $scale $scale $colors[$p] } } }
}
function Get-Middle([string]$plain, $font, [int]$scale = 1) { return [int][Math]::Floor((64 - (((Get-Width $plain $font) + 1) * $scale - $scale)) / 2) }
function Write-Best([string]$text, $y, $c, $room = 62) {
    # one centered line in the larger letters if they fit, else small ones
    $t = Get-Plain $text; $f = if ((Get-Width $t $Mid) -le $room -and (Test-Letters $t $Mid)) { $Mid } else { $Small }; $t = Limit-Name $t $f $room; Write-Clear $t (Get-Middle $t $f) $(if ($f -eq $Mid) { $y } else { $y + 1 }) $f $c
}
function Show-Bar([string]$left, [string]$right, $c) {
    $ink = if ((Get-Light $c) -gt 150) { 14, 15, 24 } else { $White }; Fill-Box 0 0 64 8 $c; Write-Text $left 1 2 $Small $ink; if ($right) { Write-Right $right 62 2 $Small $ink }
}
function Format-Left([timespan]$t) {
    if ($t.TotalSeconds -le 0) { return 'NOW' }; if ($t.TotalMinutes -lt 60) { return "$([Math]::Ceiling($t.TotalMinutes)) MIN" }
    if ($t.TotalHours -lt 24) { return "$([Math]::Floor($t.TotalHours))H $($t.Minutes)M" }; if ($t.TotalDays -lt 100) { return "$([Math]::Floor($t.TotalDays))D $($t.Hours)H" }; return "$([Math]::Floor($t.TotalDays)) DAYS"
}
function Draw-Cropped($img, $x, $y, $w, $h) {
    # fills the space with the middle of the picture
    $k = [Math]::Max($w / $img.Width, $h / $img.Height); $cw = $w / $k; $ch = $h / $k
    $b = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($b); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'Half'
    $g.DrawImage($img, (New-Object Drawing.Rectangle 0, 0, $w, $h), [single](($img.Width - $cw) / 2), [single](($img.Height - $ch) / 2), [single]$cw, [single]$ch, [Drawing.GraphicsUnit]::Pixel); $g.Dispose(); Draw-Picture $b $x $y $w $h; $b.Dispose()
}
function Get-Page([string]$url, $headers = @{}) {
    # any text from the web
    $script:WebCode = 0; $q = [Net.WebRequest]::Create($url); $q.Timeout = 25000; $q.ReadWriteTimeout = 25000; $q.UserAgent = 'PixooFaces/1.6'; $q.AutomaticDecompression = 'GZip'; foreach ($h in $headers.Keys) { $q.Headers.Add($h, $headers[$h]) }
    try { $r = $q.GetResponse(); $s = New-Object IO.StreamReader $r.GetResponseStream(), ([Text.Encoding]::UTF8); try { return $s.ReadToEnd() } finally { $s.Close(); $r.Close() } }
    catch [Net.WebException] { $a = $_.Exception.Response; if ($a) { $script:WebCode = [int]$a.StatusCode; $a.Close() }; throw }
}
function Read-Utc([string]$t) { return [datetime]::Parse($t, $Inv, ([Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal)) }

# ---------------- SHORT LOOPS ----------------
function Save-Loop($frames, [int]$ms) {
    # several pictures as one GIF, which the Pixoo then plays smoothly by itself. $frames holds copies of $script:Px
    $count = New-Object 'Collections.Generic.Dictionary[int,int]'; $keys = New-Object 'Collections.Generic.List[int[]]'; $cut = 0
    foreach ($try in 0, 2, 3) { $cut = 255 -bxor ((1 -shl $try) - 1); $count.Clear(); $keys.Clear(); foreach ($f in $frames) { $k = New-Object int[] 4096; for ($i = 0; $i -lt 4096; $i++) { $v = (($f[$i * 3 + 2] -band $cut) -shl 16) -bor (($f[$i * 3 + 1] -band $cut) -shl 8) -bor ($f[$i * 3] -band $cut); $k[$i] = $v; $count[$v] = 1 }; $keys.Add($k) }; if ($count.Count -le 1600) { break } }
    # at most 128 colours: the group with the widest spread is split until there are enough
    $groups = New-Object Collections.ArrayList; [void]$groups.Add([int[]]@($count.Keys)); $widest = { param($g) $b = 0; $w = -1; foreach ($s in 16, 8, 0) { $lo = 255; $hi = 0; foreach ($c in $g) { $v = ($c -shr $s) -band 255; if ($v -lt $lo) { $lo = $v }; if ($v -gt $hi) { $hi = $v } }; if ($hi - $lo -gt $w) { $w = $hi - $lo; $b = $s } }; , @($w, $b) }
    $size = New-Object Collections.ArrayList; [void]$size.Add((& $widest $groups[0]))
    while ($groups.Count -lt 128) { $best = -1; $most = 0; for ($i = 0; $i -lt $groups.Count; $i++) { $v = $size[$i][0] * [Math]::Sqrt($groups[$i].Count); if ($size[$i][0] -gt 0 -and $v -gt $most) { $most = $v; $best = $i } }; if ($best -lt 0) { break }; $s = $size[$best][1]; $g = [int[]]@($groups[$best] | Sort-Object { ($_ -shr $s) -band 255 }); $half = [int]($g.Count / 2); if ($half -lt 1) { $half = 1 }; $a = [int[]]$g[0..($half - 1)]; $b = [int[]]$g[$half..($g.Count - 1)]; $groups[$best] = $a; $size[$best] = (& $widest $a); [void]$groups.Add($b); [void]$size.Add((& $widest $b)) }
    $o = New-Object IO.MemoryStream; $put = { param([byte[]]$b) $o.Write($b, 0, $b.Length) }; & $put ([Text.Encoding]::ASCII.GetBytes('GIF89a')); & $put @(64, 0, 64, 0, 0xF6, 0, 0); $table = New-Object byte[] 384; $index = New-Object 'Collections.Generic.Dictionary[int,byte]'
    for ($n = 0; $n -lt $groups.Count; $n++) { $r = 0; $e = 0; $l = 0; foreach ($c in $groups[$n]) { $r += ($c -shr 16) -band 255; $e += ($c -shr 8) -band 255; $l += $c -band 255; $index[$c] = [byte]$n }; $m = $groups[$n].Count; $table[$n * 3] = [byte]($r / $m); $table[$n * 3 + 1] = [byte]($e / $m); $table[$n * 3 + 2] = [byte]($l / $m) }
    & $put $table; & $put @(0x21, 0xFF, 11); & $put ([Text.Encoding]::ASCII.GetBytes('NETSCAPE2.0')); & $put @(3, 1, 0, 0, 0); $cs = [int]($ms / 10)
    foreach ($k in $keys) {
        # the simplest kind of GIF: every dot is one byte, and a mark now and then keeps it that way
        & $put @(0x21, 0xF9, 4, 4, ($cs -band 255), ($cs -shr 8), 0, 0, 0x2C, 0, 0, 0, 0, 64, 0, 64, 0, 0, 7); $d = New-Object byte[] 4139; $at = 0; for ($i = 0; $i -lt 4096; $i++) { if ($i % 100 -eq 0) { $d[$at++] = 128 }; $d[$at++] = $index[$k[$i]] }; $d[$at++] = 129
        for ($i = 0; $i -lt $at; $i += 255) { $n = [Math]::Min(255, $at - $i); $o.WriteByte([byte]$n); $o.Write($d, $i, $n) }; $o.WriteByte(0)
    }
    $o.WriteByte(0x3B); $new = "$($env:FACE_OUTPUT).new"; [IO.File]::WriteAllBytes($new, $o.ToArray()); for ($n = 0; $n -lt 20; $n++) { try { if ([IO.File]::Exists($env:FACE_OUTPUT)) { [IO.File]::Replace($new, $env:FACE_OUTPUT, [NullString]::Value) } else { [IO.File]::Move($new, $env:FACE_OUTPUT) }; return } catch { Start-Sleep -Milliseconds 50 } }; throw 'the picture could not be saved'
}

# ---------------- CITIES, free from open-meteo.com ----------------
$FindUrl = 'https://geocoding-api.open-meteo.com/v1/search'; $MeteoUrl = 'https://api.open-meteo.com/v1/forecast'; if ($TestWeb) { $FindUrl = "$TestWeb/v1/search"; $MeteoUrl = "$TestWeb/v1/forecast" }
$States = @{}; 'AL Alabama;AK Alaska;AZ Arizona;AR Arkansas;CA California;CO Colorado;CT Connecticut;DE Delaware;FL Florida;GA Georgia;HI Hawaii;ID Idaho;IL Illinois;IN Indiana;IA Iowa;KS Kansas;KY Kentucky;LA Louisiana;ME Maine;MD Maryland;MA Massachusetts;MI Michigan;MN Minnesota;MS Mississippi;MO Missouri;MT Montana;NE Nebraska;NV Nevada;NH New Hampshire;NJ New Jersey;NM New Mexico;NY New York;NC North Carolina;ND North Dakota;OH Ohio;OK Oklahoma;OR Oregon;PA Pennsylvania;RI Rhode Island;SC South Carolina;SD South Dakota;TN Tennessee;TX Texas;UT Utah;VT Vermont;VA Virginia;WA Washington;WV West Virginia;WI Wisconsin;WY Wyoming'.Split(';') | ForEach-Object { $States[$_.Substring(0, 2)] = $_.Substring(3) }
function Find-Place([string]$typed) {
    # 'Portland', 'Portland, Maine' and 'Portland ME' all work. Null when there is no such city
    $tries = @($typed); if ($typed -notmatch ',' -and $typed -match '^(.+)\s+(\S+)$') { $tries += "$($Matches[1]), $($Matches[2])" }
    if ($typed -match '^(.+?)(,\s*|\s+)([A-Za-z]{2})$' -and $States[$Matches[3].ToUpperInvariant()]) { $full = "$($Matches[1]), $($States[$Matches[3].ToUpperInvariant()])"; if ($Matches[2] -match ',') { $tries += $full } else { $tries = @($full) + $tries } }
    foreach ($t in $tries) { $a = Get-Feed "${FindUrl}?count=1&language=en&format=json&name=$([Uri]::EscapeDataString($t))"; $r = @($a.results | Where-Object { $_ }); if ($r.Count) { return $r[0] } }
    return $null
}
function Get-Spot($place) { return "latitude=$(([double]$place.latitude).ToString($Inv))&longitude=$(([double]$place.longitude).ToString($Inv))" }

# ---------------- THE LOOP ----------------
function Start-Face([scriptblock]$draw, [string]$title, $c, [string]$sorry, [double]$retry = 60) {
    # $draw makes one picture and returns the seconds until the next. To stop with a message it throws 'HELP|LINE ONE|LINE TWO|what to do'
    if ($TestWeb) { $retry = 1 }; $drawn = $false
    while ($true) {
        $wait = $retry
        try { $wait = [double]@(& $draw)[-1]; $drawn = $true; Write-Output 'ok' }
        catch {
            $m = "$_"; if ($m -like 'HELP|*') { $p = $m.Split('|'); Show-Notice $title $c @($p[1], $p[2] | Where-Object { $_ }); Wait-ForHelp $p[3] }
            if ($env:PIXOO_FACE_TEST) { Write-Output "problem: $sorry ($m, line $($_.InvocationInfo.ScriptLineNumber))" } else { Write-Output "problem: $sorry" }
            if (-not $drawn) { Show-Notice $title $c ('NO ANSWER', 'TRYING AGAIN'); $drawn = $true }
        }
        $until = [datetime]::UtcNow.AddSeconds([Math]::Max(0.2, $wait)); while (($ms = ($until - [datetime]::UtcNow).TotalMilliseconds) -gt 0) { Start-Sleep -Milliseconds ([int][Math]::Min(1000, [Math]::Max(1, $ms))) }
    }
}
# The buttons under the preview in the app. Needs base.ps1 and more.ps1. Older versions of the app have none; the face then works as always.
$script:LiveSets = $null; $script:LiveSeen = 0; $script:LiveStamp = 0L
function Get-Setting([string]$name, [string]$default) {
    # like the one in base.ps1, but it also knows what changed since the script started
    $v = if ($script:LiveSets -and $script:LiveSets.ContainsKey($name)) { [string]$script:LiveSets[$name] } else { [Environment]::GetEnvironmentVariable("FACE_SET_$name") }; if ($null -eq $v -or -not $v.Trim()) { return $default }; return $v.Trim()
}
function Read-Live {
    # null when nothing happened, else the names of the buttons pressed since the last time
    if (-not $env:FACE_LIVE -or -not [IO.File]::Exists($env:FACE_LIVE)) { return $null }
    try { $at = [IO.File]::GetLastWriteTimeUtc($env:FACE_LIVE).Ticks; if ($at -eq $script:LiveStamp) { return $null }; $j = $Json.DeserializeObject([IO.File]::ReadAllText($env:FACE_LIVE)); $script:LiveStamp = $at } catch { return $null }      # being written right now
    $script:LiveSets = $j.settings; $new = @(foreach ($p in $j.presses) { if ($p.n -gt $script:LiveSeen) { $script:LiveSeen = $p.n; [string]$p.name } }); return , $new
}
function Start-Live([scriptblock]$draw, [scriptblock]$onPress, [string]$title, $c, [string]$sorry, [double]$retry = 60) {
    # like Start-Face, and $onPress gets the name of every button. It draws again right after
    if ($TestWeb) { $retry = 1 }; $drawn = $false; $null = Read-Live
    while ($true) {
        $wait = $retry
        try { $wait = [double]@(& $draw)[-1]; $drawn = $true; Write-Output 'ok' }
        catch {
            $m = "$_"; $say = $sorry; if ($m -like 'HELP|*') { $p = $m.Split('|'); Show-Notice $title $c @($p[1], $p[2] | Where-Object { $_ }); $say = $p[3]; $wait = 86400 }
            elseif (-not $drawn) { Show-Notice $title $c ('NO ANSWER', 'TRYING AGAIN') }; $drawn = $true; if ($env:PIXOO_FACE_TEST) { Write-Output "problem: $say ($m, line $($_.InvocationInfo.ScriptLineNumber))" } else { Write-Output "problem: $say" }
        }
        $until = [datetime]::UtcNow.AddSeconds([Math]::Max(0.2, $wait))
        while (($ms = ($until - [datetime]::UtcNow).TotalMilliseconds) -gt 0) { Start-Sleep -Milliseconds ([int][Math]::Min(120, [Math]::Max(1, $ms))); $new = Read-Live; if ($null -ne $new) { foreach ($b in $new) { try { & $onPress $b } catch { Write-Output "problem: $sorry" } }; break } }
    }
}
$Style = Get-Setting 'STYLE' 'cat'; $Name = Get-Plain (Get-Setting 'NAME' ''); $Wake = Get-Number 'WAKE' 7 4 12; $Bed = Get-Number 'BED' 22 18 24; $Typed = Get-Setting 'BORN' ''; $Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'pet.txt'      # cat, dog or dragon
$script:Born = (Get-Now).Date; $d = [datetime]::MinValue
if ($Typed) { if (-not [datetime]::TryParse($Typed, [Globalization.CultureInfo]::CurrentCulture, 'None', [ref]$d) -and -not [datetime]::TryParse($Typed, $Inv, 'None', [ref]$d)) { Show-Notice 'PIXEL PET' (200, 90, 130) ('DATE NOT', 'UNDERSTOOD'); Wait-ForHelp "The birthday '$Typed' was not understood. Try 1/2/2027, or leave it empty." }; $script:Born = $d.Date }
else { $ok = $false; try { $l = @(Get-Content $Memory -ErrorAction Stop) | Where-Object { $_ -like "$Style *" } | Select-Object -Last 1; if ($l) { $ok = [datetime]::TryParseExact($l.Split(' ')[1], 'yyyy-MM-dd', $Inv, 'None', [ref]$d) } } catch { }; if ($ok) { $script:Born = $d } else { try { Add-Content $Memory "$Style $($script:Born.ToString('yyyy-MM-dd', $Inv))" } catch { } } }
$Looks = @{ cat = @((255, 168, 84), (255, 226, 190), (206, 112, 48)); dog = @((196, 140, 92), (250, 232, 206), (122, 78, 50)); dragon = @((94, 206, 130), (236, 246, 170), (46, 140, 92)) }; $C1, $C2, $C3 = $Looks[$Style]; if (-not $C1) { $C1, $C2, $C3 = $Looks['cat'] }; $Ink = 40, 28, 44
function Draw-Pet([double]$x, [double]$y, [double]$s, [string]$do, [int]$k, [int]$way) {
    # x is the middle and y the floor below it. s is how grown up it is
    $up = if ($do -in 'walk', 'play') { [Math]::Abs([Math]::Sin($k * [Math]::PI / 4)) * 2 } elseif ($do -eq 'eat') { -1.5 * ($k % 2) } else { 0.5 * [Math]::Sin($k * [Math]::PI / 6) }; $wag = [Math]::Sin($k * [Math]::PI / $(if ($do -in 'play', 'eat') { 2 } else { 6 })); $hx = $x + $way * 2 * $s; $hy = $y - 16 * $s - $up; if ($do -eq 'eat') { $hy += 4 * $s; $hx += $way * 3 * $s }; $tx = $x - $way * 7 * $s
    if ($Style -eq 'dragon') { Draw-Line $tx ($y - 3 * $s) ($tx - $way * 6 * $s) ($y - (4 + 3 * $wag) * $s) (3 * $s) $C1; Fill-Disc ($tx - $way * 7 * $s) ($y - (5 + 3 * $wag) * $s) (1.7 * $s) $C3; $f = 3 * $wag; foreach ($j in 0..3) { Draw-Line ($x - $way * 3 * $s) ($y - 9 * $s) ($x - $way * (12 - $j) * $s) ($y - (17 + $f - 3 * $j) * $s) 1.6 $C3 } }
    else { Draw-Line $tx ($y - 3 * $s) ($tx - $way * 4 * $s) ($y - (7 + 2 * $wag) * $s) (2.6 * $s) $C1; Draw-Line ($tx - $way * 4 * $s) ($y - (7 + 2 * $wag) * $s) ($tx - $way * (4 + 2 * $wag) * $s) ($y - 12 * $s) (2.4 * $s) $C3 }
    $step = if ($do -in 'walk', 'play') { ($k % 2) * 1.5 } else { 0 }; foreach ($q in -5, -1.6, 1.6, 5) { Fill-Disc ($x + $q * $s) ($y - 1.4 * $s - $(if ([Math]::Abs($q) -gt 3) { $step } else { 1.5 - $step })) (1.9 * $s) $C3 }
    Fill-Disc ($x - 2.5 * $s) ($y - 6 * $s - $up / 2) (5.6 * $s) $C1; Fill-Disc ($x + 2.5 * $s) ($y - 6 * $s - $up / 2) (5.6 * $s) $C1; Fill-Disc ($x + $way * 2 * $s) ($y - 4.6 * $s - $up / 2) (3.6 * $s) $C2
    switch ($Style) { 'dog' { } 'dragon' { foreach ($e in -1, 1) { Draw-Line ($hx + $e * 4 * $s) ($hy - 6 * $s) ($hx + $e * 6 * $s) ($hy - 11 * $s) (2 * $s) (250, 236, 180) } } default { foreach ($e in -1, 1) { for ($j = 0; $j -lt 6; $j++) { $w = [int]([Math]::Ceiling(($j + 0.6) * $s)); Fill-Box ([int][Math]::Round($hx + $e * 5.4 * $s - $w / 2)) ([int]($hy - 11.5 * $s + $j * $s)) ([Math]::Max(1, $w)) ([int][Math]::Ceiling($s)) $(if ($j -lt 2) { $C3 } else { $C1 }) } } } }
    Fill-Disc $hx $hy (8 * $s) $C1; Fill-Disc ($hx + $way * 1.2 * $s) ($hy + 3.4 * $s) (4 * $s) $C2; if ($Style -eq 'dog') { foreach ($e in -1, 1) { Draw-Line ($hx + $e * 7 * $s) ($hy - 5 * $s) ($hx + $e * 8.6 * $s) ($hy + 2 * $s + $up / 2) (4 * $s) $C3 } } elseif ($Style -eq 'cat') { foreach ($e in -2, 0, 2) { Draw-Line ($hx + $e * $s) ($hy - 7.4 * $s) ($hx + $e * $s) ($hy - 5 * $s) 1 $C3 } }
    $fx = $hx + $way * 1.2 * $s; $closed = $do -eq 'sleep' -or ($k -eq 9 -and $do -ne 'eat'); foreach ($e in -1, 1) { $ex = $fx + $e * 3.4 * $s; if ($closed) { Fill-Box ([int]($ex - 1.3 * $s)) ([int]$hy) ([int][Math]::Ceiling(2.6 * $s)) 1 $Ink } else { Fill-Disc $ex ($hy - 0.4 * $s) (1.7 * $s) $Ink; Set-Dot ([int]($ex - 0.6)) ([int]($hy - 1.2 * $s)) (255, 255, 255) }; if ($do -eq 'happy') { Fill-Disc ($ex + $e * 1.8 * $s) ($hy + 2.4 * $s) 1.1 (255, 130, 150) 0.7 } }
    Fill-Disc $fx ($hy + 2.2 * $s) (1.1 * $s) $(if ($Style -eq 'cat') { 250, 120, 140 } else { $Ink }); if ($do -in 'play', 'happy' -or ($do -eq 'eat' -and $k % 2)) { Fill-Disc $fx ($hy + 4.6 * $s) (1.3 * $s) (210, 60, 80) } else { Fill-Box ([int]($fx - 0.9 * $s)) ([int]($hy + 4.4 * $s)) ([int][Math]::Ceiling(1.8 * $s)) 1 $Ink }
}
function Get-Doing([datetime]$n) {
    $h = $n.TimeOfDay.TotalHours; $off = if ($Bed -ge 24) { $h -lt $Wake } else { $h -ge $Bed -or $h -lt $Wake }; if ($off) { return 'sleep' }; foreach ($m in ($Wake + 1), 13, 19) { if ($h -ge $m -and $h -lt $m + 0.5) { return 'eat' }; if ($h -ge $m - 0.75 -and $h -lt $m) { return 'hungry' } }; return @('play', 'happy', 'walk', 'sit')[[int][Math]::Floor($n.TimeOfDay.TotalMinutes / 5) % 4]
}
$script:Treat = ''; $script:TreatEnds = [datetime]::MinValue
$FoodArt = '.ww....', 'wwww...', '.wwrr..', '..rrrr.', '..rrrr.', '...rrww', '....www'; $script:Was = ''
Start-Live {
    $now = Get-Now; $days = [Math]::Max(0, ($now.Date - $script:Born).Days); $do = if ($script:Treat -and $now -lt $script:TreatEnds) { $script:Treat } else { Get-Doing $now }; $s = [Math]::Min(1.35, 0.7 + 0.65 * [Math]::Sqrt($days / 60.0)); $h = $now.TimeOfDay.TotalHours; $dark = $h -lt 6.5 -or $h -ge 19.5; $all = @(); Clear-Face $null
    # the room
    $wall = if ($do -eq 'sleep') { 38, 36, 78 } elseif ($dark) { 104, 78, 108 } else { 158, 196, 214 }; $ground = if ($do -eq 'sleep') { 44, 32, 58 } elseif ($dark) { 122, 80, 62 } else { 196, 146, 98 }; Fill-Box 0 0 64 44 $wall; for ($x = 3; $x -lt 64; $x += 8) { Fill-Shade $x 0 2 44 (255, 255, 255) 0.06 }; Fill-Box 0 44 64 20 $ground; Fill-Box 0 43 64 1 (Mix-Color $wall (255, 255, 255) 0.4); for ($y = 48; $y -lt 64; $y += 5) { Fill-Shade 0 $y 64 1 (0, 0, 0) 0.14 }
    Fill-Box 43 8 17 17 (Mix-Color $wall (255, 255, 255) 0.55); if ($dark) { Fill-Down 44 9 15 15 (10, 14, 50) (40, 46, 104); foreach ($p in (46, 12), (51, 19), (57, 21), (48, 17)) { Set-Dot $p[0] $p[1] (255, 255, 230) }; Fill-Disc 55 13 2.4 (244, 240, 210) } else { Fill-Down 44 9 15 15 (80, 164, 240) (190, 230, 250); Fill-Disc 48 14 2.2 (255, 255, 255); Fill-Disc 51 15 2.6 (255, 255, 255) }; Fill-Box 51 8 1 17 (Mix-Color $wall (255, 255, 255) 0.55); Fill-Box 43 16 17 1 (Mix-Color $wall (255, 255, 255) 0.55)
    Fill-Box 5 10 11 9 (110, 70, 50); Fill-Box 6 11 9 7 (244, 226, 180); Draw-Art @('.r.r.', 'rrrrr', '.rrr.', '..r..') 8 13 @{ r = (232, 84, 110) }; if ($do -eq 'sleep') { Fill-Disc 24 55 9 (110, 70, 140); Fill-Disc 40 55 9 (110, 70, 140); Fill-Box 24 50 17 13 (110, 70, 140); Fill-Disc 32 53 10 (160, 110, 190) } else { Fill-Disc 32 56 15 (Mix-Color $ground (210, 90, 110) 0.55) 0.8 }; $still = $script:Px.Clone(); $line = if ($do -eq 'hungry') { 'HUNGRY' } elseif ($do -eq 'eat') { 'YUM' } elseif ($script:Treat -and $now -lt $script:TreatEnds) { $(if ($do -eq 'happy') { 'LOVES YOU' } else { 'YAY' }) } elseif ($do -eq 'sleep') { 'ASLEEP' } elseif ($days -eq 0) { 'NEW HERE' } else { "$days DAY$(if ($days -gt 1) { 'S' })" }
    foreach ($k in 0..11) {
        $script:Px = $still.Clone(); $v = [Math]::Sin($k * [Math]::PI / 6)
        switch ($do) {
            'sleep' { Draw-Pet 31 57 ($s * 0.95) 'sleep' $k 1; foreach ($z in 0..2) { $q = (($k / 12.0) + $z / 3.0) % 1; Write-Clear 'Z' ([int](42 + $q * 12 + 2 * [Math]::Sin($q * 9))) ([int](36 - $q * 22)) $Small (Mix-Color (210, 214, 255) $wall ($q * 0.7)) } }
            'eat' { Draw-Pet 25 58 $s 'eat' $k 1; Fill-Disc 47 54 4 (196, 120, 64); Fill-Box 41 55 13 5 (70, 130, 220); Fill-Box 42 60 11 1 (40, 90, 170); foreach ($z in 0..2) { $q = (($k / 6.0) + $z / 3.0) % 1; Set-Dot ([int](43 + $z * 4)) ([int](52 - 5 * [Math]::Sin($q * [Math]::PI))) (226, 160, 90) } }
            'play' { $q = $k / 12.0; $b = 46 + 8 * [Math]::Sin(2 * [Math]::PI * $q); Draw-Pet (26 + 4 * $v) 58 $s 'play' $k 1; $by = 57 - 14 * [Math]::Abs([Math]::Sin(2 * [Math]::PI * $q)); Fill-Disc $b $by 3.4 (240, 74, 84); Fill-Disc ($b - 1) ($by - 1) 1.1 (255, 190, 190) }
            'walk' { $q = if ($k -lt 6) { $k / 6.0 } else { 2 - $k / 6.0 }; Draw-Pet (18 + 27 * $q) 58 $s 'walk' $k $(if ($k -lt 6) { 1 } else { -1 }) }
            'hungry' { Draw-Pet 26 58 $s 'sit' $k 1; Fill-Disc 41 31 1.2 $White; Fill-Disc 44 28 1.8 $White; Fill-Round 44 (9 + [int]($v)) 17 15 $White; Draw-Art $FoodArt 49 (13 + [int]($v)) @{ w = (226, 214, 196); r = (190, 90, 56) } }
            'happy' { Draw-Pet 31 58 $s 'happy' $k 1; foreach ($z in 0..1) { $q = (($k / 12.0) + $z / 2.0) % 1; $hx = [int](13 + $z * 32); $hy = [int](38 - 20 * $q); Draw-Art @('.r.r.', 'rrrrr', '.rrr.', '..r..') $hx $hy @{ r = (Mix-Color (255, 90, 130) $wall ($q * 0.8)) } } }
            default { Draw-Pet 31 58 $s 'sit' $k 1 }
        }
        if ($Name) { Write-Clear (Limit-Name $Name $Small (57 - (Get-Width $line $Small))) 2 2 $Small $White; Write-Clear $line (62 - (Get-Width $line $Small)) 2 $Small $Yellow } else { Write-Clear $line (Get-Middle $line $Small) 2 $Small $Yellow }; if ($k -eq 0 -and -not $script:Was) { $script:Was = 'x'; Save-Face $env:FACE_OUTPUT }; $all += , $script:Px.Clone()
    }
    Save-Loop $all $(if ($do -in 'play', 'walk', 'eat') { 130 } else { 220 }); if ($TestWeb) { return 1 }; $to = 300 - ($now.TimeOfDay.TotalSeconds % 300); if ($now -lt $script:TreatEnds) { $to = ($script:TreatEnds - $now).TotalSeconds }; return [Math]::Max(5, $to + 0.5)
} {
    # what you do with it goes on for a minute, also at night
    param($b) $script:Treat = @{ FEED = 'eat'; PLAY = 'play'; CUDDLE = 'happy' }[$b]; $script:TreatEnds = (Get-Now).AddSeconds(60); $script:Was = ''
} 'PIXEL PET' (200, 90, 130) "Can't draw the pet right now."
