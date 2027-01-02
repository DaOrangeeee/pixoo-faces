# A tiny place that lives with you: its sun, moon, clouds, rain and snow are the real ones of your city. For the Pixoo Faces app. Weather free from open-meteo.com, no account or key.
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
$City = Get-Setting 'CITY' ''; $Style = Get-Setting 'STYLE' 'town'; $Info = (Get-Setting 'INFO' '1') -eq '1'; $Hot = Get-Setting 'UNITS' 'f'      # town, beach or mountain
if (-not $City) { Show-SetUp 'TINY WORLD' (50, 120, 90) 'YOUR CITY'; Wait-ForHelp 'Type your city under Set up.' }
$script:Place = $null; $script:W = $null; $script:AskAt = [datetime]::MinValue; $Frames = 20
function Get-Any([int]$n, [double]$step, [int]$most) { $v = ($n + 1) * $step; return [int][Math]::Floor(($v - [Math]::Floor($v)) * $most) }      # spread out evenly, without rows or lines
function Mix-Light($c) { return Mix-Color $c (16, 20, 62) (0.68 * (1 - $script:Day)) }
function Paint($x, $y, $w, $h, $c) { Fill-Box $x $y $w $h (Mix-Light $c) }
function Draw-Window($x, $y, $w, $h, [int]$n) { $on = $script:Day -lt 0.45 -and (($n * 7 + 3) % 10) -lt $script:Awake; Fill-Box $x $y $w $h $(if ($on) { 255, 214, 110 } else { Mix-Light (96, 130, 170) }) }
function Draw-Pine($x, $base, $h) { for ($j = 0; $j -lt $h; $j++) { $w = [int][Math]::Floor((($j % 4) + 1 + $j / 3.0) * 0.7); Paint ($x - $w) ($base - $h + $j) (2 * $w + 1) 1 $(if ($script:Snow -and $j % 4 -lt 2) { 232, 240, 250 } else { 34, (104 - $j), 66 }) }; Paint $x $base 1 2 (90, 60, 40) }
function Draw-House($x, $base, $w, $h, $wall, $roof, [int]$n) {
    Paint $x ($base - $h) $w $h $wall; for ($j = 0; $j -lt 5; $j++) { Paint ($x - 1 + $j) ($base - $h - 1 - $j) ($w + 2 - 2 * $j) 1 $(if ($script:Snow -and $j -gt 1) { 236, 242, 250 } else { $roof }) }
    for ($k = 0; $k * 4 + 3 -lt $w; $k++) { for ($l = 0; $l * 5 + 6 -lt $h; $l++) { Draw-Window ($x + 1 + $k * 4) ($base - $h + 2 + $l * 5) 2 2 ($n + $k * 3 + $l) } }; Paint ($x + [int]($w / 2) - 1) ($base - 4) 2 4 (96, 58, 40)
}
function Draw-Cloud([double]$x, [double]$y, [double]$s, $c) { foreach ($p in @(0, 0, 3.2), @(-4, 1.2, 2.3), @(4, 1, 2.6), @(1.5, -1.6, 2.4)) { Fill-Disc ($x + $p[0] * $s) ($y + $p[1] * $s) ($p[2] * $s) $c 0.9 } }
function Draw-Still([datetime]$n) {
    # everything that stands still: sky, sun or moon, clouds and land
    $rise = [datetime]::Parse($script:W.daily.sunrise[0], $Inv).TimeOfDay.TotalHours; $set = [datetime]::Parse($script:W.daily.sunset[0], $Inv).TimeOfDay.TotalHours; $h = $n.TimeOfDay.TotalHours; $edge2 = [Math]::Min($h - $rise, $set - $h)
    $script:Day = [Math]::Max(0.0, [Math]::Min(1.0, ($edge2 + 0.5) / 1.2)); $glow = [Math]::Max(0.0, 1 - [Math]::Abs($edge2 - 0.1) / 1.1); $cover = [double]$script:W.current.cloud_cover / 100; $code = [int]$script:W.current.weather_code
    $script:Snow = $code -in 71, 73, 75, 77, 85, 86; $script:Rain = $code -in 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99; $script:Storm = $code -ge 95; $script:Fog = $code -in 45, 48; $script:Hard = $code -in 55, 65, 67, 75, 82, 86, 95, 96, 99; $script:Awake = if ($h -gt 23.5 -or $h -lt 5.5) { 2 } elseif ($h -gt 22) { 5 } else { 8 }
    $top = Mix-Color (8, 12, 42) (58, 142, 232) $script:Day; $low = Mix-Color (34, 40, 92) (184, 224, 250) $script:Day; $dull = $cover * $(if ($script:Rain -or $script:Snow) { 0.75 } else { 0.4 }); $top = Mix-Color $top (Mix-Color (22, 24, 44) (120, 134, 156) $script:Day) $dull; $low = Mix-Color $low (Mix-Color (40, 42, 66) (186, 196, 208) $script:Day) $dull; $low = Mix-Color $low (255, 138, 84) ($glow * (1 - $dull) * 0.85); $top = Mix-Color $top (112, 64, 140) ($glow * (1 - $dull) * 0.5); Fill-Down 0 0 64 46 $top $low
    if ($script:Day -lt 0.4) { for ($k = 0; $k -lt 26 * (1 - $cover * 0.9); $k++) { Set-Dot (Get-Any $k 0.618034 64) (Get-Any $k 0.754878 34) (255, 255, 240) (0.3 + 0.1 * ($k % 6)) } }
    if ($edge2 -gt -0.3) { $v = ($h - $rise) / [Math]::Max(1.0, $set - $rise); $x = 6 + 52 * $v; $y = 38 - 27 * [Math]::Sin([Math]::PI * [Math]::Max(0.0, [Math]::Min(1.0, $v))); if (-not $script:Rain -and -not $script:Snow) { Fill-Disc $x $y 8 (255, 230, 140) (0.25 * (1 - $cover * 0.7)); Fill-Disc $x $y 4.6 (Mix-Color (255, 236, 130) (255, 150, 80) $glow) (1 - $cover * 0.5) } }
    else { $d = (($h - $set + 24) % 24) / (24 - $set + $rise); $x = 6 + 52 * $d; $y = 36 - 25 * [Math]::Sin([Math]::PI * [Math]::Max(0.0, [Math]::Min(1.0, $d))); $age = ((((Get-UtcNow) - (New-Object datetime 2000, 1, 6, 18, 14, 0)).TotalDays % 29.530588) + 29.530588) % 29.530588 / 29.530588; if ($cover -lt 0.9) { Fill-Disc $x $y 4.4 (236, 238, 220); $s = if ($age -lt 0.5) { -1 } else { 1 }; $off = 8.8 * $(if ($age -lt 0.5) { 2 * $age } else { 2 - 2 * $age }); if ($off -lt 8.6) { for ($j = -5; $j -le 5; $j++) { for ($k = -5; $k -le 5; $k++) { if ([Math]::Sqrt($k * $k + $j * $j) -lt 5.2 -and [Math]::Sqrt([Math]::Pow($k - $s * $off, 2) + $j * $j) -lt 4.7) { $yy = [int]($y + $j); if ($yy -ge 0) { Set-Dot ([int]($x + $k)) $yy (Mix-Color $top $low ([Math]::Min(1.0, $yy / 45))) } } } } } } }
    $many = [int][Math]::Round($cover * 7); $gray = Mix-Color (Mix-Color (44, 48, 78) (250, 252, 255) $script:Day) (Mix-Color (34, 36, 56) (140, 150, 168) $script:Day) $(if ($script:Rain -or $script:Snow) { 0.8 } else { 0.1 }); $gray = Mix-Color $gray (255, 170, 130) ($glow * 0.35); $move = $n.TimeOfDay.TotalMinutes * 0.6
    for ($k = 0; $k -lt $many; $k++) { $x = (($k * 23 + $move * (0.7 + 0.15 * ($k % 3))) % 84) - 10; Draw-Cloud $x (10 + ($k * 7) % 13) (0.8 + 0.18 * ($k % 3)) $gray }
    $grass = if ($script:Snow) { 232, 240, 250 } else { 92, 168, 84 }
    switch ($Style) {
        'beach' {
            for ($y = 38; $y -lt 54; $y++) { Paint 0 $y 64 1 (Mix-Color (28, 96, 176) (80, 200, 210) (($y - 38) / 16)) }; for ($y = 54; $y -lt 64; $y++) { Paint 0 $y 64 1 $(if ($script:Snow) { 230, 236, 246 } else { 240, 214, 150 }) }; for ($x = 0; $x -lt 22; $x++) { $t = [int](5 * [Math]::Sin([Math]::PI * ($x + 6) / 30)); Paint $x (38 - $t) 1 $t (70, 130, 90) }
            Paint 5 21 4 14 (244, 244, 244); Paint 5 25 4 3 (214, 60, 56); Paint 5 31 4 3 (214, 60, 56); Paint 4 18 6 3 (60, 64, 84); Paint 5 16 4 2 (214, 60, 56)
            for ($k = 0; $k -lt 17; $k++) { Paint (50 + [int](3 * [Math]::Sin($k / 8.0))) (57 - $k) 2 1 (134, 92, 58) }; foreach ($p in @(-9, 3), @(-8, -2), @(-3, -5), @(5, -5), @(9, -1), @(8, 4)) { Draw-Line 53 40 (53 + $p[0]) (40 + $p[1]) 2 (Mix-Light (52, 150, 76)) }; Paint 20 58 11 2 (232, 84, 84); Paint 24 58 3 2 (250, 250, 250); Draw-Line 33 60 33 49 1 (Mix-Light (220, 220, 220)); for ($j = 0; $j -lt 4; $j++) { Paint (32 - 2 * $j) (48 + $j) (3 + 4 * $j) 1 $(if ($j % 2) { 255, 210, 80 } else { 240, 90, 110 }) }
        }
        'mountain' {
            foreach ($m in @(14, 26, 20), @(46, 32, 17), @(31, 22, 15)) { for ($y = 46 - $m[1]; $y -lt 48; $y++) { $w = ($y - 46 + $m[1]) * $m[2] / $m[1]; $deep = $y - 46 + $m[1]; $c = if ($deep -lt 8 + ($y * 7 % 3) -or $script:Snow) { 236, 242, 252 } else { 98, 106, 140 }; Paint ([int]($m[0] - $w)) $y ([int]$w) 1 $c; Paint $m[0] $y ([int]$w + 1) 1 (Mix-Color $c (40, 44, 90) 0.3) } }
            for ($x = 0; $x -lt 64; $x++) { $t = [int](46 + 2.5 * [Math]::Sin($x / 9.0)); Paint $x $t 1 (64 - $t) $(if ($script:Snow) { 226, 234, 246 } else { Mix-Color (96, 170, 86) (52, 120, 62) (($x % 7) / 12.0) }) }; foreach ($p in @(4, 54, 13), @(11, 58, 11), @(57, 55, 14), @(50, 60, 10), @(18, 52, 8)) { Draw-Pine $p[0] $p[1] $p[2] }; Draw-House 28 59 14 8 (150, 96, 58) (110, 54, 44) 1; Paint 38 44 2 4 (110, 84, 80)
        }
        default {
            for ($x = 0; $x -lt 64; $x++) { $t = [int](41 + 3 * [Math]::Sin($x / 10.0 + 1)); Paint $x $t 1 (60 - $t) (Mix-Color $grass (40, 90, 80) 0.35) }; Draw-House 2 53 11 13 (226, 190, 140) (176, 74, 62) 1; Draw-House 16 53 9 20 (150, 176, 206) (70, 84, 122) 4; Draw-House 28 53 13 11 (238, 226, 206) (96, 130, 92) 8; Draw-House 52 53 10 16 (214, 140, 120) (110, 62, 72) 6
            Paint 46 48 2 5 (110, 74, 50); Fill-Disc 47 44 4.2 (Mix-Light $(if ($script:Snow) { 230, 238, 248 } else { 70, 156, 76 })); Paint 0 53 64 2 $grass; Paint 0 55 64 7 (74, 78, 96); for ($x = 1; $x -lt 64; $x += 8) { Paint $x 58 4 1 (222, 214, 160) }; Paint 0 62 64 2 (150, 152, 160); foreach ($x in 14, 43) { Paint $x 45 1 9 (60, 62, 80); Paint ($x - 1) 44 3 1 (60, 62, 80); if ($script:Day -lt 0.45) { Fill-Disc ($x + 0.5) 46 3.6 (255, 220, 130) 0.35; Fill-Box ($x - 1) 45 3 1 (255, 240, 180) } }
        }
    }
    if ($script:Fog) { for ($y = 20; $y -lt 64; $y++) { Fill-Shade 0 $y 64 1 (Mix-Color (70, 76, 104) (214, 220, 228) $script:Day) (0.35 + 0.2 * [Math]::Sin($y / 4.0)) } }
}
function Draw-Moving([int]$k) {
    $f = $k / [double]$Frames
    switch ($Style) {
        'beach' { for ($n = 0; $n -lt 5; $n++) { $y = 40 + $n * 3; for ($x = 0; $x -lt 64; $x += 11) { $q = ($x + $n * 5 + [int](3 * [Math]::Sin(2 * [Math]::PI * ($f + $n * 0.23)))) % 64; Paint $q $y 4 1 (200, 236, 250) } }; $e = [int][Math]::Round(1.4 * [Math]::Sin(2 * [Math]::PI * $f)); Paint 0 (53 + $e) 64 1 (236, 250, 255); $b = [int][Math]::Round([Math]::Sin(2 * [Math]::PI * $f)); Paint 30 (42 + $b) 11 2 (200, 84, 60); Paint 35 (32 + $b) 1 10 (230, 230, 230); for ($j = 0; $j -lt 8; $j++) { Paint 36 (33 + $j + $b) ([int]($j * 0.7) + 1) 1 (250, 250, 250) }; if ($script:Day -lt 0.45) { $a = [Math]::Cos(2 * [Math]::PI * $f); for ($x = 10; $x -lt 64; $x++) { $w = ($x - 8) * 0.12; if ($a -gt 0) { Fill-Shade $x ([int](19 - $w)) 1 ([int](2 * $w) + 1) (255, 244, 190) (0.5 * $a * (1 - $x / 80)) } }; Fill-Box 5 19 4 1 (255, 244, 190) } }
        'mountain' { $q = if ($f -lt 0.5) { 2 * $f } else { 2 - 2 * $f }; Draw-Line 8 20 62 10 0.7 (Mix-Light (70, 74, 96)); $x = 12 + 44 * $q; $y = 20 - 10 * ($x - 8) / 54; Fill-Box ([int]$x) ([int]$y + 1) 1 2 (Mix-Light (70, 74, 96)); Paint ([int]$x - 3) ([int]$y + 3) 7 5 (224, 70, 60); Fill-Box ([int]$x - 2) ([int]$y + 4) 5 2 $(if ($script:Day -lt 0.45) { 255, 220, 130 } else { 180, 220, 244 }); for ($n = 0; $n -lt 4; $n++) { $v = ($n / 4.0 + $f) % 1; Fill-Disc (39 + 2 * [Math]::Sin($v * 6)) (43 - $v * 12) (1 + 1.3 * $v) (Mix-Light (220, 222, 230)) (0.5 * (1 - $v)) } }
        default { $x = [int](-14 + 84 * $f); Paint ($x + 2) 52 7 3 (230, 70, 66); Paint $x 55 12 3 (230, 70, 66); Fill-Box ($x + 3) 53 2 2 (Mix-Light (190, 226, 246)); Fill-Box ($x + 6) 53 2 2 (Mix-Light (190, 226, 246)); Fill-Box ($x + 2) 58 2 1 (16, 16, 24); Fill-Box ($x + 8) 58 2 1 (16, 16, 24); if ($script:Day -lt 0.45) { for ($w = 0; $w -lt 9; $w++) { Fill-Shade ($x + 12 + $w) (55 - [int]($w / 4)) 1 (3 + [int]($w / 2)) (255, 244, 180) (0.5 * (1 - $w / 9.0)) }; Fill-Box $x 56 1 1 (255, 60, 50) }; $p = [int](66 - 72 * (($f + 0.4) % 1)); $s = $k % 2; if ($script:Awake -gt 2) { Paint $p 58 2 3 (80, 110, 200); Paint $p 56 2 2 (240, 200, 160); Paint ($p - $s) 61 1 2 (40, 44, 70); Paint ($p + 1 + $s) 61 1 2 (40, 44, 70); if ($script:Rain -or $script:Snow) { Paint ($p - 2) 54 6 1 (250, 200, 60); Paint ($p - 1) 53 4 1 (250, 200, 60) } } }
    }
    if ($script:Rain) { for ($n = 0; $n -lt $(if ($script:Hard) { 46 } else { 24 }); $n++) { $y = [int][Math]::Floor(((Get-Any $n 0.754878 64) + 64 * 3 * $f) % 64); $x = Get-Any $n 0.618034 64; Set-Dot $x $y (170, 206, 250) 0.75; if ($y -gt 0) { Set-Dot $x ($y - 1) (170, 206, 250) 0.4 } } }; if ($script:Snow) { for ($n = 0; $n -lt $(if ($script:Hard) { 46 } else { 28 }); $n++) { $y = [int][Math]::Floor(((Get-Any $n 0.754878 64) + 64 * $f) % 64); $x = [int][Math]::Floor(((Get-Any $n 0.618034 64) + 2 * [Math]::Sin(2 * [Math]::PI * $f + $n)) % 64); if ($x -lt 0) { $x += 64 }; Set-Dot $x $y (255, 255, 255) 0.9 } }
    if ($script:Storm -and $k -in 6, 8) { Fill-Shade 0 0 64 46 (230, 236, 255) 0.4; $x = 40; $y = 8; foreach ($p in @(-4, 9), @(3, 7), @(-5, 11)) { Draw-Line $x $y ($x + $p[0]) ($y + $p[1]) 1.4 (255, 250, 190); $x += $p[0]; $y += $p[1] } }
}
Start-Face {
    if (-not $script:Place) { $script:Place = Find-Place $City; if (-not $script:Place) { throw "HELP|CITY|NOT FOUND|No city named '$City' was found. Try only the city, or add the state or country, like Portland, Maine." } }
    if (-not $script:W -or [datetime]::UtcNow -ge $script:AskAt) { try { $script:W = Get-Feed "${MeteoUrl}?$(Get-Spot $script:Place)&current=temperature_2m,weather_code,cloud_cover&daily=sunrise,sunset&timezone=auto&forecast_days=1&temperature_unit=$(if ($Hot -eq 'c') { 'celsius' } else { 'fahrenheit' })"; $script:AskAt = [datetime]::UtcNow.AddSeconds($(if ($TestWeb) { 1 } else { 900 })) } catch { if (-not $script:W) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(120) } }
    $now = (Get-UtcNow).AddSeconds([double]$script:W.utc_offset_seconds); Clear-Face $null; Draw-Still $now; $still = $script:Px.Clone(); $words = { if ($Info) { Write-Clear (Format-Time $now $false) 2 2 $Small $White; $t = "$([int][Math]::Round([double]$script:W.current.temperature_2m))$([char]176)"; if (-not (Test-Letters $t $Small)) { $t = $t.TrimEnd([char]176) }; Write-Clear $t (62 - (Get-Width $t $Small)) 2 $Small $Yellow } }
    $all = @(); foreach ($k in 0..($Frames - 1)) { $script:Px = $still.Clone(); Draw-Moving $k; & $words; if ($k -eq 0 -and -not $script:Once) { $script:Once = $true; Save-Face $env:FACE_OUTPUT }; $all += , $script:Px.Clone() }; Save-Loop $all 150; if ($TestWeb) { return 3 }; return [Math]::Max(5, 60 - $now.Second + 0.3)
} 'TINY WORLD' (50, 120, 90) "Can't look outside right now. Trying again by itself."
