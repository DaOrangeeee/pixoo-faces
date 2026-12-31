# A countdown to your team's next game that turns into the live score, for the Pixoo Faces app. Uses ESPN's free public feeds, no account or key.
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
$Chosen = Get-Setting 'TEAM' ''; $Sport = $Chosen.Split(':')[0]; if (-not $Sport) { $Sport = 'football/nfl' }; $Title = 'GAME DAY'; $Everyone = ''; $College = $Sport -match 'college'
$Kind = switch ($Sport) { { $_ -match '^football' } { 'football'; break } 'basketball/mens-college-basketball' { 'halves'; break } { $_ -match '^basketball' } { 'basketball'; break } 'baseball/mlb' { 'baseball'; break } default { 'hockey' } }
# Shared by the seven sports faces: scores and schedules from ESPN's free public feeds. Needs base.ps1.
# Before it: $Sport (the feed's path), $Title, $Kind ('football', 'basketball', 'halves', 'baseball', 'hockey'),
# $Everyone (what the feed needs to list every college game) and $College.

# ---------------- SETTINGS, chosen in the app ----------------
$Team = Get-Setting 'TEAM' 'all'            # 'all' or a team's number in the feed
$PopUp = Get-Setting 'POPUPS' 'finals'      # 'finals', 'scores' or 'none'
$Style = Get-Setting 'STYLE' 'list'         # 'list', or one game at a time: 'colors', 'stadium' or 'field'
$OneByOne = $Style -in 'colors', 'stadium', 'field'; $PerPage = if ($OneByOne) { 1 } else { 3 }

$Feed = "https://site.api.espn.com/apis/site/v2/sports/$Sport"; $Idle = 600; $LiveTeam = 30; $LiveAll = 45; $PageTime = 8; $PopGap = 12; $Retry = 60
if ($TestWeb) { $Feed = "$TestWeb/$Sport"; $Idle = 2; $LiveTeam = 1; $LiveAll = 1; $PageTime = 1; $PopGap = 1; $Retry = 1 }
$Eastern = [TimeZoneInfo]::FindSystemTimeZoneById('Eastern Standard Time')      # the feed sorts games into American days
$Gold = 255, 205, 80; $SkyBlue = 120, 190, 255; $Red = 215, 35, 45; $GreenBox = 20, 135, 60; $Rule = 44, 50, 72; $RankColor = 255, 170, 60
$Dead = 'STATUS_CANCELED', 'STATUS_POSTPONED', 'STATUS_FORFEIT', 'STATUS_ABANDONED'
$TeamColors = @{}; try { $TeamColors = $Json.DeserializeObject([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'colors.json'))) } catch { }

# ---------------- READING THE FEED ----------------
function Read-Color([string]$hex) { if ($hex -notmatch '^[0-9A-Fa-f]{6}$') { return $null }; return , @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($hex.Substring($_, 2), 16) }) }
function Get-TeamColor([string]$id, [string]$main, [string]$other) {
    # the team's colour, or its second one when the first is nearly black
    $pair = ([string]$TeamColors[$id]).Split(' '); if (-not $main) { $main = $pair[0] }; if (-not $other -and $pair.Length -gt 1) { $other = $pair[1] }
    $a = Read-Color $main; $b = Read-Color $other
    if ($a -and (Get-Light $a) -ge 28) { return , $a }; if ($b -and (Get-Light $b) -ge 28) { return , $b }; return , @(70, 80, 110)
}
function Read-Side($c) {
    $s = $c.score; if ($s -is [Collections.IDictionary]) { $s = $s.displayValue }
    $rank = 0; if ($College -and $c.curatedRank -and [int]$c.curatedRank.current -le 25) { $rank = [int]$c.curatedRank.current }
    $t = $c.team; $abbr = [string]$t.abbreviation; $name = [string]$t.shortDisplayName; if (-not $name) { $name = [string]$t.location }; if (-not $name) { $name = [string]$t.displayName }; if (-not $abbr) { $abbr = $name }
    if ($name -eq 'TBD' -or -not $name) { $name = 'TBD'; $abbr = 'TBD' }
    return @{ Id = [string]$t.id; Abbr = (Get-Plain $abbr); Name = (Get-Plain $name); Score = [string]$s; Rank = $rank; Color = (Get-TeamColor $t.id $t.color $t.alternateColor); Away = ($c.homeAway -eq 'away') }
}
function Read-Game($e) {
    $c = @($e.competitions)[0]; if (-not $c -or @($c.competitors).Count -lt 2) { return $null }
    $st = $c.status; if (-not $st) { $st = $e.status }; if (-not $st) { return $null }
    $one = @($c.competitors | Where-Object { $_.homeAway -eq 'away' })[0]; $two = @($c.competitors | Where-Object { $_.homeAway -ne 'away' })[0]
    if (-not $one -or -not $two) { $one, $two = $c.competitors }
    $utc = [datetime]::Parse([string]$e.date, $Inv, ([Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal))
    $known = $e.timeValid -ne $false -and $c.timeValid -ne $false -and [string]$st.type.shortDetail -notmatch '^TB[AD]$'
    # a game without a set time carries midnight in the east: keep the American day
    $local = if ($known) { $utc.ToLocalTime() } else { [TimeZoneInfo]::ConvertTimeFromUtc($utc, $Eastern) }
    return @{ Id = [string]$e.id; Utc = $utc; Local = $local; Known = $known; State = [string]$st.type.state; Done = [bool]$st.type.completed; Status = [string]$st.type.name
        Detail = [string]$st.type.shortDetail; Period = [int]$st.period; Clock = [string]$st.displayClock; Neutral = [bool]$c.neutralSite; First = (Read-Side $one); Second = (Read-Side $two) }
}
function Read-Games($events) { foreach ($e in @($events)) { if ($e) { $g = $null; try { $g = Read-Game $e } catch { }; if ($g) { $g } } } }     # one odd entry must not hide the rest
function Get-State($g) {
    # one or two short words: how the game stands
    if ($Dead -contains $g.Status) { return @($(switch ($g.Status) { 'STATUS_POSTPONED' { 'PPD' } 'STATUS_FORFEIT' { 'FORF' } default { 'CANC' } }), '') }
    $n = $g.Period; $normal = switch ($Kind) { 'halves' { 2 } 'baseball' { 9 } 'hockey' { 3 } default { 4 } }
    $over = if ($n -le $normal) { '' } elseif ($Kind -eq 'baseball') { [string]$n } elseif ($Kind -eq 'hockey' -and $g.Detail -match 'SO|Shootout') { 'SO' } elseif ($n -eq $normal + 1) { 'OT' } else { "$($n - $normal)OT" }
    if ($g.State -eq 'post') { return @('FINAL', $over) }
    if ($g.State -ne 'in') { return @($(if ($g.Known) { Format-Time $g.Local $false } else { 'TBA' }), '') }
    if ($g.Status -match 'DELAY') { return @('DELAY', '') }
    if ($Kind -eq 'baseball') { if ($g.Detail -match '^(Top|Bot|Mid|End)\w*\s+(\d+)') { return @($Matches[1].ToUpperInvariant(), $Matches[2]) }; return @('LIVE', '') }
    if ($g.Status -match 'HALFTIME') { return @('HALF', '') }
    $p = if ($over) { $over } else { ('1ST', '2ND', '3RD', '4TH')[[Math]::Max(1, [Math]::Min(4, $n)) - 1] }
    if ($g.Status -match 'END_PERIOD|END_OF') { return @('END', $p) }
    return @($p, $(if ($g.Clock -eq '0:00' -or $g.Clock -eq '0.0' -or $p -eq 'SO') { '' } else { $g.Clock }))
}
function Test-Near($g) {
    # being played, or about to be, or should have ended by now but nobody said so
    if ($g.Done -or $Dead -contains $g.Status -or $g.State -eq 'post') { return $false }
    if ($g.State -eq 'in') { return $true }
    $now = [datetime]::UtcNow; return ($g.Known -and $g.Utc -lt $now.AddMinutes(2) -and $g.Utc -gt $now.AddHours(-6))
}
function Get-Wait($games, [int]$live) {
    # seconds until the next look: often during a game, right at the start of the next one, else now and then
    $wait = $Idle
    foreach ($g in $games) { if (Test-Near $g) { return $live }; $s = ($g.Utc - [datetime]::UtcNow).TotalSeconds; if ($g.State -eq 'pre' -and $g.Known -and $s -gt 0) { $wait = [Math]::Min($wait, [Math]::Max($live, $s)) } }
    return $wait
}

# ---------------- ONE TEAM ----------------
$script:Ranks = @{}; $script:RanksAt = [datetime]::MinValue
function Update-Ranks {
    if (-not $College -or [datetime]::UtcNow -lt $script:RanksAt) { return }
    try {
        $all = @((Get-Feed "$Feed/rankings").rankings); $poll = $null
        foreach ($type in 'cfp', 'ap', 'usa') { if (-not $poll) { $poll = @($all | Where-Object { $_ -and $_.type -eq $type -and @($_.ranks).Count })[0] } }
        $new = @{}; if ($poll) { foreach ($r in $poll.ranks) { if ([int]$r.current -ge 1 -and [int]$r.current -le 25) { $new[[string]$r.team.id] = [int]$r.current } } }
        $script:Ranks = $new; $script:RanksAt = [datetime]::UtcNow.AddHours(1)
    } catch { }          # keep the last poll that did arrive
}
$script:Extra = @(); $script:ExtraAt = [datetime]::MinValue; $script:ExtraFor = ''
function Get-Schedule {
    # the season's games, with last season's or the playoffs' when the feed's normal answer lacks them
    try { $a = Get-Feed "$Feed/teams/$Team/schedule" } catch { if ($script:WebCode -eq 404 -or $script:WebBody -match 'request for team') { throw 'NOTEAM' }; throw }
    $games = @(Read-Games $a.events); $done = @($games | Where-Object { $_.Done }).Count; $ahead = @($games | Where-Object { $_.State -eq 'pre' }).Count
    $year = [int]$a.season.year; $for = "$year $($done -gt 0) $($ahead -gt 2)"
    if (($done -eq 0 -or $ahead -lt 3) -and $year -and ([datetime]::UtcNow -gt $script:ExtraAt -or $for -ne $script:ExtraFor)) {
        $more = @()
        foreach ($part in 3, 2) {       # 3 is after the regular season, 2 the regular season
            if ($part -eq 2 -and ($done -or @($more | Where-Object { $_.Done }).Count)) { break }
            try { $more += @(Read-Games (Get-Feed "$Feed/teams/$Team/schedule?season=$year&seasontype=$part").events) } catch { if ($script:WebCode -eq 0) { throw } }
        }
        $script:Extra = $more; $script:ExtraAt = [datetime]::UtcNow.AddHours(3); $script:ExtraFor = $for
    }
    $have = @{}; foreach ($g in @($script:Extra) + $games) { if ($g) { $have[$g.Id] = $g } }
    $script:Mine = @{ Abbr = (Get-Plain ([string]$a.team.abbreviation)); Name = (Get-Plain ([string]$a.team.displayName)); Record = ([string]$a.team.recordSummary -replace ',.*$', ''); Color = (Get-TeamColor $Team $a.team.color '') }
    return @($have.Values | Sort-Object { $_.Utc })
}
function Get-Sides($g) { if ($g.First.Id -eq $Team) { return $g.First, $g.Second }; return $g.Second, $g.First }
function Get-Rank([string]$id) { if ($script:Ranks.ContainsKey($id)) { return [string]$script:Ranks[$id] }; return '' }
function Write-TeamLine([string]$name, [string]$rank, $y, $room, $c) {
    # rank then name, in the largest letters that leave the score clear
    if ($rank -and (Get-Width $rank $Small) + 2 + (Get-Width $name $Small) -gt $room) { $rank = '' }
    $x = 1; if ($rank) { Write-Text $rank 1 ($y + 1) $Small $RankColor; $x += (Get-Width $rank $Small) + 2 }
    $left = $room - $x + 1
    if ((Get-Width $name $Big) -le $left) { Write-Text $name $x $y $Big $c } elseif ((Get-Width $name $Mid) -le $left) { Write-Text $name $x $y $Mid $c } else { Write-Text (Limit-Text $name $Small $left) $x ($y + 1) $Small $c }
}
function Write-Beside([string]$text, $y, $c) { Write-Text $text (53 - [Math]::Floor((Get-Width $text $Small) / 2)) $y $Small $c }
function Show-Team($games) {
    Clear-Face $null
    $now = [datetime]::UtcNow; $bar = $script:Mine.Color; $ink = if ((Get-Light $bar) -gt 140) { @(10, 10, 20) } else { $White }; $ours = Get-Bright $bar 150
    $live = @($games | Where-Object { $_.State -eq 'in' })[0]; $last = @($games | Where-Object { $_.Done -and $Dead -notcontains $_.Status })[-1]
    $next = @($games | Where-Object { $_.State -eq 'pre' -and $Dead -notcontains $_.Status -and $_.Utc -gt $now.AddHours(-12) } | Select-Object -First 3)
    # top bar: rank, name and record
    Fill-Box 0 0 64 9 $bar
    $rank = Get-Rank $Team; $x = 2; if ($rank) { Write-Text $rank $x 2 $Small $ink; $x += (Get-Width $rank $Small) + 3 }
    $rec = $script:Mine.Record; $f = if ((Get-Width $rec $Big) + (Get-Width $script:Mine.Abbr $Big) + $x + 4 -le 63) { $Big } else { $Small }
    Write-Text $script:Mine.Abbr $x 1 $(if ((Get-Width $script:Mine.Abbr $Big) + (Get-Width $rec $f) + $x + 3 -le 63) { $Big } else { $Mid }) $ink; Write-Right $rec 62 $(if ($f -eq $Big) { 1 } else { 2 }) $f $ink

    # the game being played, or the last one
    $g = if ($live) { $live } else { $last }
    if ($g) {
        $us, $them = Get-Sides $g
        Write-TeamLine $us.Abbr (Get-Rank $Team) 12 (39 - (Get-Width $us.Score $Big)) $ours; Write-TeamLine $them.Abbr (Get-Rank $them.Id) 21 (39 - (Get-Width $them.Score $Big)) $White
        Write-Right $us.Score 41 12 $Big $ours; Write-Right $them.Score 41 21 $Big $White
        if ($live) { $w = Get-State $g; Fill-Box 43 11 21 9 $Red; Write-Beside $w[0] 13 $White; if ($w[1]) { Write-Beside $w[1] 22 $Gold } else { Write-Beside 'LIVE' 22 $Gold } }
        else {
            $a = 0; $b = 0; [void][int]::TryParse($us.Score, [ref]$a); [void][int]::TryParse($them.Score, [ref]$b)
            $w, $c = if ($a -gt $b) { 'W', $GreenBox } elseif ($a -lt $b) { 'L', $Red } else { 'T', @(90, 96, 120) }
            Fill-Box 49 11 9 9 $c; Write-Text $w 51 12 $Big $White; Write-Beside (Format-Day $g.Local) 22 $SkyBlue
        }
    } else { Write-Middle 'NO RESULT' 14 $Small $White; Write-Middle 'YET' 21 $Small $Muted }
    Fill-Box 0 30 64 1 $Rule
    if (-not $next.Count) { Write-Middle 'NO GAMES' 41 $Mid $White; Write-Middle 'SET YET' 52 $Small $Muted; Save-Face $env:FACE_OUTPUT; return }

    # the next game, large
    $n = $next[0]; $us, $them = Get-Sides $n; $day = $n.Local.ToString('ddd', $Inv).ToUpperInvariant() + ' ' + (Format-Day $n.Local); $time = if ($n.Known) { Format-Time $n.Local $true } else { 'TBA' }
    if ((Get-Width $day $Small) + (Get-Width $time $Small) -gt 59 -and $n.Known) { $time = Format-Time $n.Local $false }
    Write-Text $day 1 33 $Small $SkyBlue; Write-Right $time 62 33 $Small $Gold
    $away = $us.Away -and -not $n.Neutral; $rank = Get-Rank $them.Id; $rankRoom = if ($rank) { (Get-Width $rank $Small) + 2 } else { 0 }
    $before = if ($away) { '@' } else { 'VS' }
    foreach ($p in @($before, $them.Name, $Big), @('', $them.Name, $Big), @($before, $them.Name, $Mid), @('', $them.Name, $Mid), @($before, $them.Abbr, $Big), @('', $them.Abbr, $Mid)) {
        if (-not $p[0] -and $away -and $p[1] -ne $them.Abbr) { continue }         # never drop the @
        $room = if ($p[0]) { (Get-Width $p[0] $p[2]) + 3 } else { 0 }
        if (1 + $room + $rankRoom + (Get-Width $p[1] $p[2]) -le 63) { break }
    }
    if ($p[0]) { Write-Text $p[0] 1 40 $p[2] $Muted }; if ($rank) { Write-Text $rank (1 + $room) 41 $Small $RankColor }
    Write-Text $p[1] (1 + $room + $rankRoom) 40 $p[2] $White
    Fill-Box 0 49 64 1 $Rule

    # the two after that: date, opponent, time
    $y = 52
    foreach ($m in @($next | Select-Object -Skip 1)) {
        $us, $them = Get-Sides $m; $date = Format-Day $m.Local; $time = if ($m.Known) { Format-Time $m.Local $false } else { 'TBA' }; $rank = Get-Rank $them.Id
        $x = 2 + [Math]::Max(11, (Get-Width $date $Small)); $away = $us.Away -and -not $m.Neutral
        $need = (Get-Width $them.Abbr $Small) + $(if ($away) { 7 } else { 1 }) + $(if ($rank) { (Get-Width $rank $Small) + 2 } else { 0 })
        if ($x + $need + (Get-Width $time $Small) -gt 60 -and $m.Known) { $time = $time -replace '[AP]$', '' }
        if ($x + $need + (Get-Width $time $Small) -gt 60) { $time = $time -replace ':00$', '' }
        if ($x + $need + (Get-Width $time $Small) -gt 60 -and $rank) { $rank = ''; $need = (Get-Width $them.Abbr $Small) + $(if ($away) { 7 } else { 1 }) }
        $right = 62; if ($x + $need + (Get-Width $time $Small) -gt 60) { $x -= 1; $right = 63 }
        Write-Text $date 1 $y $Small $SkyBlue; Write-Right $time $right $y $Small $Gold
        $x += 1; if ($away) { Write-Text '@' $x $y $Small $Muted; $x += 6 }; if ($rank) { Write-Text $rank $x $y $Small $RankColor; $x += (Get-Width $rank $Small) + 2 }
        Write-Text (Limit-Text $them.Abbr $Small ($right - (Get-Width $time $Small) - $x)) $x $y $Small $White
        $y += 7
    }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- ALL GAMES ----------------
$BarColors = @{ football = @(150, 84, 30); basketball = @(200, 84, 20); halves = @(200, 84, 20); baseball = @(20, 90, 160); hockey = @(40, 110, 150) }
$script:DayName = 'TODAY'
function Get-Today {
    # today's games. A day ends at 5 in the morning in the east, so late games stay. No games: those of the next day that has some
    $day = [TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow, $Eastern).AddHours(-5).ToString('yyyyMMdd', $Inv)
    $games = @(Read-Games (Get-Feed "$Feed/scoreboard?limit=400&dates=$day$Everyone").events); $script:DayName = 'TODAY'
    if (-not $games.Count) {
        $later = @(Read-Games (Get-Feed "$Feed/scoreboard?limit=400$Everyone").events | Where-Object { $_.State -eq 'pre' -and $_.Utc -gt [datetime]::UtcNow } | Sort-Object { $_.Utc })
        if ($later.Count) { $first = $later[0].Local; $games = @($later | Where-Object { $_.Local.Date -eq $first.Date }); $script:DayName = if (($first.Date - [datetime]::Today).TotalDays -le 6) { $first.ToString('ddd', $Inv).ToUpperInvariant() + ' ' + (Format-Day $first) } else { $first.ToString('MMM d', $Inv).ToUpperInvariant() } }
    }
    # being played first, then still to come, then finished. Ranked teams lead each group
    return @($games | Sort-Object { if ($_.State -eq 'in') { 0 } elseif ($_.State -eq 'pre' -and $Dead -notcontains $_.Status) { 1 } else { 2 } }, { $r = @($_.First.Rank, $_.Second.Rank | Where-Object { $_ }); if ($r.Count) { ($r | Measure-Object -Minimum).Minimum } else { 99 } }, { $_.Utc })
}
function Write-Row($s, $y, $c, [bool]$score) {
    Fill-Box 0 $y 2 7 (Get-Bright $s.Color 85)
    $x = 4; $room = 37; if ($score) { $room -= (Get-Width $s.Score $Mid) + 2; Write-Right $s.Score 40 $y $Mid $c }
    $rank = if ($s.Rank) { [string]$s.Rank } else { '' }; $need = (Get-Width $rank $Small) + 2
    if ($rank -and $need + (Get-Width $s.Abbr $Small) -le $room) { Write-Text $rank $x ($y + 1) $Small $RankColor; $x += $need; $room -= $need }
    if ((Get-Width $s.Abbr $Mid) -le $room) { Write-Text $s.Abbr $x $y $Mid $c } else { Write-Text (Limit-Text $s.Abbr $Small $room) $x ($y + 1) $Small $c }
}
function Write-Status([string]$text, $y, $c) { if ((Get-Width $text $Small) -gt 20) { $text = $text -replace '[AP]$', '' }; Write-Right $text 62 $y $Small $c }
function Show-All($games, [int]$page) {
    Clear-Face $null; $bar = $BarColors[$Kind]
    Fill-Box 0 0 64 8 $bar; Write-Text $Title 1 2 $Small $White
    $right = $script:DayName; if ((Get-Width "$Title $right" $Small) -gt 60) { $right = $right -replace '^\w+ (?=\d)', '' }; Write-Right $right 62 2 $Small (255, 236, 200)
    if (-not $games.Count) { Write-Middle 'NO GAMES' 27 $Mid $White; Write-Middle 'TODAY' 39 $Mid $Muted; Save-Face $env:FACE_OUTPUT; return }
    $y = 10
    foreach ($g in @($games | Select-Object -Skip ($page * 3) -First 3)) {
        $w = Get-State $g; $a = 0; $b = 0; [void][int]::TryParse($g.First.Score, [ref]$a); [void][int]::TryParse($g.Second.Score, [ref]$b); $score = $g.State -ne 'pre' -and $Dead -notcontains $g.Status
        $c1 = $White; $c2 = $White; if ($g.Done -and $score) { if ($a -lt $b) { $c1 = $Muted } elseif ($b -lt $a) { $c2 = $Muted } }
        Write-Row $g.First $y $c1 $score; Write-Row $g.Second ($y + 8) $c2 $score
        $c = if ($g.State -eq 'in') { @(255, 100, 90) } elseif ($g.State -eq 'pre') { $Gold } else { $Muted }
        if ($w[1]) { Write-Status $w[0] ($y + 1) $c; Write-Status $w[1] ($y + 9) $(if ($g.State -eq 'in') { $Gold } else { $c }) } else { Write-Status $w[0] ($y + 5) $c }
        if ($y -lt 46) { Fill-Box 0 ($y + 16) 64 1 $Rule }
        $y += 18
    }
    Save-Face $env:FACE_OUTPUT
}

# ---------------- ONE GAME, IN THREE STYLES ----------------
function Get-Facts($g) {
    # what every style needs to know: the scores, who leads, and one line about how it stands
    $w = Get-State $g; $a = 0; $b = 0; [void][int]::TryParse($g.First.Score, [ref]$a); [void][int]::TryParse($g.Second.Score, [ref]$b)
    $score = $g.State -ne 'pre' -and $Dead -notcontains $g.Status; $live = $g.State -eq 'in'; $over = $g.Done -and $score
    $line = ($w | Where-Object { $_ }) -join ' '; $brief = $line
    if ($g.State -eq 'pre' -and $Dead -notcontains $g.Status) { $line = $(if ($g.Local.Date -eq [datetime]::Today) { 'TODAY' } elseif (($g.Local.Date - [datetime]::Today).TotalDays -le 6) { $g.Local.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $g.Local }) + ' ' + $w[0] }
    elseif ($over -and $g.Local.Date -ne [datetime]::Today) { $line += ' ' + (Format-Day $g.Local) }
    return @{ Score = $score; Live = $live; Over = $over; Line = $line; Brief = $brief; Word = $w[0]; More = $w[1]; LostFirst = ($over -and $a -lt $b); LostSecond = ($over -and $b -lt $a) }
}
function Get-Fitting([string]$text, $room, $fonts) { foreach ($f in $fonts) { if ((Test-Letters $text $f[0]) -and (Get-Width $text $f[0]) * $f[1] + $f[1] - 1 -le $room) { return $f } }; return $fonts[-1] }
function Write-Fitting([string]$text, $x, $y, $tall, $room, $c, $fonts, [bool]$middle, $edge) {
    # the largest letters that fit, in the middle of the space's height
    $f = Get-Fitting $text $room $fonts; if ((Get-Width $text $f[0]) * $f[1] -gt $room) { $text = Limit-Text $text $f[0] $room }
    $wide = ((Get-Width $text $f[0]) + 1) * $f[1] - $f[1]; $high = $(if ($f[0] -eq $Small) { 5 } else { 7 }) * $f[1]
    if ($middle) { $x += [Math]::Floor(($room - $wide) / 2) }; $y += [Math]::Floor(($tall - $high) / 2)
    if ($edge) { Write-Clear $text $x $y $f[0] $c $f[1] $edge } else { Write-Text $text $x $y $f[0] $c $f[1] }
}
$Sizes = @(@($Big, 2), @($Mid, 2), @($Big, 1), @($Mid, 1), @($Small, 1))
function Write-Foot([int]$page, [int]$pages, $c) {
    # which game this is: small dots, or numbers when there are many
    if ($pages -le 1) { return }
    if ($pages -le 12) { $x = 32 - [Math]::Floor(($pages * 4 - 2) / 2); for ($i = 0; $i -lt $pages; $i++) { Fill-Box ($x + $i * 4) 62 2 1 $(if ($i -eq $page) { $White } else { $c }) } }
    else { Fill-Box 0 62 64 1 (Mix-Color (0, 0, 0) $c 0.6); Fill-Box ([Math]::Floor($page * 64 / $pages)) 62 ([Math]::Max(3, [Math]::Ceiling(64 / $pages))) 1 $White }
}

# team colours: the two teams as blocks of their own colour
function Show-Colors($g, [int]$page, [int]$pages) {
    Clear-Face (6, 7, 12); $f = Get-Facts $g; $y = 0
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $c = Get-Bright $t.Color 45; $lost = $side[1]; if ($lost) { $c = Mix-Color $c (10, 11, 18) 0.62 }
        Fill-Down 0 $y 64 23 (Mix-Color $c (255, 255, 255) 0.10) (Mix-Color $c (0, 0, 0) 0.22); Fill-Box 0 $y 64 1 (Mix-Color $c (255, 255, 255) 0.35)
        # slanted stripes, like on a jersey
        for ($n = 0; $n -lt 23; $n++) { $x = 60 - $n; foreach ($k in 0, 1, 2, 6, 7) { Set-Dot ($x + $k - 6) ($y + $n) (255, 255, 255) 0.07 } }
        $ink = if ((Get-Light $c) -gt 150) { @(12, 14, 24) } elseif ($lost) { @(150, 154, 170) } else { @(255, 255, 255) }
        $room = 60; if ($f.Score) { $s = Get-Fitting $t.Score 36 $Sizes; $wide = ((Get-Width $t.Score $s[0]) + 1) * $s[1] - $s[1]; Fill-Shade (60 - $wide) ($y + 1) ($wide + 4) 22 $(if ($ink[0] -lt 40) { @(255, 255, 255) } else { @(0, 0, 0) }) 0.24; Write-Text $t.Score (62 - $wide) ($y + 12 - [Math]::Floor(7 * $s[1] / 2)) $s[0] $ink $s[1]; $room -= $wide + 5 }
        $rank = if ($t.Rank) { [string]$t.Rank } else { '' }
        if ($rank -and -not $f.Score) { $wide = Get-Width "#$rank" $Mid; Write-Text "#$rank" (62 - $wide) ($y + 9) $Mid (Mix-Color $ink $c 0.25); $room -= $wide + 3; $rank = '' }
        if ($rank) { Write-Text $rank 2 ($y + 2) $Small (Mix-Color $ink $c 0.25) }
        Write-Fitting $t.Abbr 2 ($y + $(if ($rank) { 6 } else { 1 })) $(if ($rank) { 17 } else { 22 }) $room $ink $(if ($rank) { , @($Big, 1) + $Sizes[3..4] } else { $Sizes }) $false $null
        $y += 24
    }
    if ($f.Live) { Fill-Round 1 50 62 11 $Red; Write-Fitting $f.Line 3 50 11 58 $White $Sizes[2..4] $true $null }
    else { Write-Fitting $f.Line 1 49 12 62 $(if ($f.Over) { @(200, 206, 222) } elseif ($f.Score) { $Muted } else { $Gold }) $Sizes[2..4] $true $null }
    Write-Foot $page $pages (70, 76, 100)
}

# stadium: a board of light bulbs, with the unlit ones showing
$Segments = @{ '0' = 'abcdef'; '1' = 'bc'; '2' = 'abged'; '3' = 'abgcd'; '4' = 'fgbc'; '5' = 'afgcd'; '6' = 'afgedc'; '7' = 'abc'; '8' = 'abcdefg'; '9' = 'abfgcd'; ' ' = '' }
function Draw-Segments([string]$ch, $x, $y, $w, $h, $on, $off) {
    $half = [Math]::Floor(($h - 3) / 2); $lit = [string]$Segments[$ch]
    foreach ($s in @('a', 1, 0, ($w - 2), 2), @('g', 1, ($half + 1), ($w - 2), 2), @('d', 1, ($h - 2), ($w - 2), 2), @('f', 0, 1, 2, $half), @('b', ($w - 2), 1, 2, $half), @('e', 0, ($half + 2), 2, $half), @('c', ($w - 2), ($half + 2), 2, $half)) { if (-not $lit.Contains($s[0])) { Fill-Box ($x + $s[1]) ($y + $s[2]) $s[3] $s[4] $off } }
    foreach ($s in @('a', 1, 0, ($w - 2), 2), @('g', 1, ($half + 1), ($w - 2), 2), @('d', 1, ($h - 2), ($w - 2), 2), @('f', 0, 1, 2, $half), @('b', ($w - 2), 1, 2, $half), @('e', 0, ($half + 2), 2, $half), @('c', ($w - 2), ($half + 2), 2, $half)) { if ($lit.Contains($s[0])) { Fill-Box ($x + $s[1]) ($y + $s[2]) $s[3] $s[4] $on } }
}
function Show-Stadium($g, [int]$page, [int]$pages) {
    $f = Get-Facts $g; $amber = 255, 176, 40; $bulb = 255, 74, 48; $board = 10, 22, 20
    Clear-Face (3, 5, 6); Fill-Round 0 0 64 64 (92, 100, 112); Fill-Box 1 1 62 62 (38, 44, 52); Fill-Box 2 2 60 60 $board; for ($y = 3; $y -lt 62; $y += 2) { Fill-Box 2 $y 60 1 (8, 18, 17) }
    Write-Middle $Title 4 $Small (Mix-Color $board $amber 0.8); Fill-Box 5 11 54 1 (40, 66, 58)
    $x = 3
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $on = if ($side[1]) { Mix-Color $board $bulb 0.55 } else { $bulb }
        Write-Fitting $t.Abbr $x 13 9 28 $(if ($side[1]) { Mix-Color $board $amber 0.6 } else { $amber }) $Sizes[2..4] $true $null
        $s = if ($f.Score) { [string]$t.Score } else { '' }; if ($s.Length -gt 3) { $s = $s.Substring(0, 3) }; $wide = if ($s.Length -eq 3) { 7 } else { 11 }; $count = if ($s.Length -eq 3) { 3 } else { 2 }; $s = $s.PadLeft($count); $left = $x + [Math]::Floor((28 - ($count * ($wide + 2) - 2)) / 2)
        for ($i = 0; $i -lt $count; $i++) { Draw-Segments ([string]$s[$i]) ($left + $i * ($wide + 2)) 24 $wide 17 $on (30, 20, 20) }
        Fill-Box ($x + 2) 43 24 1 (Get-Bright $t.Color 110); $x += 30
    }
    foreach ($y in 29, 35) { Fill-Box 31 $y 2 2 $(if ($f.Live) { $amber } else { Mix-Color $board $amber 0.25 }) }
    Fill-Round 4 47 56 12 (4, 9, 9); Write-Fitting $(if ((Get-Width $f.Line $Small) -le 52) { $f.Line } else { $f.Brief }) 6 47 12 52 $(if ($f.Live) { @(110, 255, 140) } else { $amber }) $Sizes[2..4] $true $null
    if ($pages -gt 1) { if ($pages -le 12) { $x = 32 - [Math]::Floor(($pages * 4 - 2) / 2); for ($i = 0; $i -lt $pages; $i++) { Fill-Box ($x + $i * 4) 60 2 1 $(if ($i -eq $page) { $amber } else { 50, 60, 54 }) } } }
}

# field: where the game is played, seen from above
function Draw-Field($g) {
    $one = Get-Bright $g.First.Color 40; $two = Get-Bright $g.Second.Color 40; $chalk = 255, 255, 255
    if ($Kind -eq 'football') {
        for ($x = 0; $x -lt 64; $x++) { $c = if ([Math]::Floor(($x - 8) / 6) % 2) { 34, 122, 52 } else { 28, 106, 46 }; Fill-Box $x 0 1 64 $c }
        Fill-Box 0 0 7 64 $one; Fill-Box 57 0 7 64 $two; Fill-Box 7 0 1 64 $chalk; Fill-Box 56 0 1 64 $chalk
        for ($x = 14; $x -lt 56; $x += 6) { for ($y = 0; $y -lt 64; $y++) { Set-Dot $x $y $chalk 0.38 } }
        for ($x = 9; $x -lt 56; $x += 2) { foreach ($y in 21, 42) { Set-Dot $x $y $chalk 0.5 } }
    } elseif ($Kind -in 'basketball', 'halves') {
        for ($y = 0; $y -lt 64; $y++) { $c = (@(206, 140, 78), @(198, 132, 72), @(212, 147, 84))[[Math]::Floor($y / 4) % 3]; Fill-Box 0 $y 64 1 $c }
        for ($y = 0; $y -lt 64; $y += 4) { for ($x = ($y * 7) % 19; $x -lt 64; $x += 19) { Fill-Box $x $y 1 4 (178, 116, 62) } }
        Fill-Box 0 21 13 22 $one; Fill-Box 51 21 13 22 $two; foreach ($b in @(0, 21, 13, 1), @(0, 42, 13, 1), @(13, 21, 1, 22), @(51, 21, 13, 1), @(51, 42, 13, 1), @(50, 21, 1, 22), @(31, 0, 2, 64)) { Fill-Box $b[0] $b[1] $b[2] $b[3] $chalk }
        for ($n = 0; $n -lt 90; $n++) { $a = $n * [Math]::PI / 45; Set-Dot ([int](31.5 + 11 * [Math]::Cos($a))) ([int](31.5 + 11 * [Math]::Sin($a))) $chalk }
        for ($n = -30; $n -le 30; $n++) { $a = $n * [Math]::PI / 60; $dx = 25 * [Math]::Cos($a); $dy = 27 * [Math]::Sin($a); Set-Dot ([int]$dx) ([int](31.5 + $dy)) $chalk 0.8; Set-Dot ([int](63 - $dx)) ([int](31.5 + $dy)) $chalk 0.8 }
    } elseif ($Kind -eq 'baseball') {
        for ($y = 0; $y -lt 64; $y++) { for ($x = 0; $x -lt 64; $x++) { $c = if ([Math]::Floor(($x + $y) / 7) % 2) { 40, 128, 58 } else { 34, 114, 50 }; Set-Dot $x $y $c } }
        Fill-Disc 31.5 46 25 (176, 116, 70); for ($n = 0; $n -lt 17; $n++) { Fill-Box (31 - $n) (30 + $n) (2 + 2 * $n) 1 (38, 122, 55); Fill-Box (31 - $n) (63 - $n) (2 + 2 * $n) 1 (38, 122, 55) }
        Fill-Disc 31.5 46 3 (176, 116, 70); Draw-Line 31.5 63 -14 17.5 1 $chalk; Draw-Line 31.5 63 77 17.5 1 $chalk; foreach ($b in @(30, 28), @(13, 45), @(47, 45), @(30, 61)) { Fill-Box $b[0] $b[1] 3 3 $chalk }
        Fill-Box 0 0 32 4 $one; Fill-Box 32 0 32 4 $two
    } else {
        Fill-Down 0 0 64 64 (226, 240, 250) (204, 226, 242); Fill-Box 0 0 5 64 $one; Fill-Box 59 0 5 64 $two; Fill-Box 5 0 1 64 (200, 40, 50); Fill-Box 58 0 1 64 (200, 40, 50)
        Fill-Box 20 0 2 64 (40, 90, 200); Fill-Box 42 0 2 64 (40, 90, 200); Fill-Box 31 0 2 64 (210, 40, 50)
        for ($n = 0; $n -lt 90; $n++) { $a = $n * [Math]::PI / 45; Set-Dot ([int](31.5 + 10 * [Math]::Cos($a))) ([int](31.5 + 10 * [Math]::Sin($a))) (40, 90, 200) }
        foreach ($p in @(13, 14), @(13, 49), @(50, 14), @(50, 49)) { Fill-Disc $p[0] $p[1] 1.6 (210, 40, 50) }
    }
}
function Show-Field($g, [int]$page, [int]$pages) {
    Clear-Face $null; Draw-Field $g; $f = Get-Facts $g; $x = 2
    foreach ($side in @($g.First, $f.LostFirst), @($g.Second, $f.LostSecond)) {
        $t = $side[0]; $c = Get-Bright $t.Color 60; $ink = if ((Get-Light $c) -gt 150) { @(12, 14, 24) } else { @(255, 255, 255) }
        Fill-Shade ($x + 1) 15 28 32 (0, 0, 0) 0.45; Fill-Round $x 14 29 32 (13, 15, 24); Fill-Round $x 14 29 11 $c; Fill-Box $x 24 29 1 (Mix-Color $c (0, 0, 0) 0.45)
        Write-Fitting $t.Abbr ($x + 1) 14 10 27 $ink $Sizes[2..4] $true $null
        if ($f.Score) { Write-Fitting $t.Score ($x + 1) 26 19 27 $(if ($side[1]) { @(130, 136, 156) } else { @(255, 255, 255) }) $Sizes $true $null }
        elseif ($t.Rank) { Write-Fitting "#$($t.Rank)" ($x + 1) 26 19 27 $RankColor $Sizes[3..4] $true $null } else { Write-Fitting $(if ($x -eq 2) { 'AWAY' } else { 'HOME' }) ($x + 1) 26 19 27 $Muted $Sizes[4..4] $true $null }
        $x += 31
    }
    $k = Get-Fitting $f.Line 58 $Sizes[2..4]; $wide = [Math]::Min(62, (Get-Width $f.Line $k[0]) + 6); $left = 32 - [Math]::Floor($wide / 2)
    Fill-Round $left 49 $wide 11 $(if ($f.Live) { $Red } else { @(13, 15, 24) }); Write-Fitting $f.Line ($left + 1) 49 11 ($wide - 2) $(if ($f.Live -or $f.Over) { @(255, 255, 255) } else { $Gold }) $Sizes[2..4] $true $null
    Fill-Round 20 2 24 9 (13, 15, 24); Write-Fitting $Title 21 2 9 22 (225, 230, 240) $Sizes[4..4] $true $null
    Write-Foot $page $pages (120, 126, 140)
}
function Show-Game($g, [int]$page, [int]$pages) {
    switch ($Style) { 'colors' { Show-Colors $g $page $pages } 'stadium' { Show-Stadium $g $page $pages } default { Show-Field $g $page $pages } }
    Save-Face $env:FACE_OUTPUT
}
function Get-TeamPages($games) {
    # one team, one game at a time: the game being played, else the last one and the next two
    $good = @($games | Where-Object { $Dead -notcontains $_.Status }); $live = @($good | Where-Object { $_.State -eq 'in' }); if ($live.Count) { return @($live[0]) }
    return @(@($good | Where-Object { $_.Done } | Select-Object -Last 1) + @($good | Where-Object { $_.State -eq 'pre' -and $_.Utc -gt [datetime]::UtcNow.AddHours(-12) } | Select-Object -First 2))
}
function Show-Page($games, [int]$page) {
    # whatever this face shows right now
    if (-not $OneByOne) { if ($Team -eq 'all') { Show-All $games $page } else { Show-Team $games }; return }
    if ($games.Count) { Show-Game $games[$page] $page $games.Count } elseif ($Team -eq 'all') { Show-All $games 0 } else { Show-Notice $Title $BarColors[$Kind] ('NO GAMES', 'SET YET') }
}
$Team = $Chosen.Split(':')[-1]; $Look = Get-Setting 'STYLE' 'banner'; $TeamColors = @{}; try { $TeamColors = $Json.DeserializeObject([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'colors.json')))[$Sport] } catch { }      # banner or board
if (-not $Chosen) { Show-SetUp 'GAME DAY' (30, 110, 70) 'YOUR TEAM'; Wait-ForHelp 'Choose your team under Set up.' }
$Balls = @{
    football = @('....bbbbbb....', '..bbbbbbbbbb..', '.bbbbwbwbwbbb.', 'bbbbwwwwwwwbbb', '.bbbbwbwbwbbb.', '..bbbbbbbbbb..', '....bbbbbb....')
    basketball = @('...ooodooo...', '.oodoodooodo.', '.ooodododooo.', 'oooodododoooo', 'ddddddddddddd', 'oooodododoooo', '.ooodododooo.', '.oodoodooodo.', '...ooodooo...')
    baseball = @('...wwwww...', '.wrwwwwwrw.', '.wwrwwwrww.', 'wwwrwwwrwww', 'wwwrwwwrwww', 'wwwrwwwrwww', '.wwrwwwrww.', '.wrwwwwwrw.', '...wwwww...')
    hockey = @('..kkkkkkkkk..', 'kkgggggggggkk', 'kkkkkkkkkkkkk', 'kkkkkkkkkkkkk', '.kkkkkkkkkkk.', '..kkkkkkkkk..')
}; $Balls.halves = $Balls.basketball; $BallColors = @{ b = (150, 78, 34); w = $White; o = (236, 120, 40); d = (90, 40, 16); r = (220, 50, 50); k = (34, 36, 46); g = (90, 96, 116) }
function Get-Until($g) {
    # the large number and the word below it
    $t = $g.Utc - (Get-UtcNow); if (-not $g.Known) { $d = [int]($g.Local.Date - (Get-Now).Date).TotalDays; if ($d -le 0) { return 'TODAY', '' }; return [string]$d, $(if ($d -eq 1) { 'DAY' } else { 'DAYS' }) }
    if ($t.TotalSeconds -le 0) { return 'SOON', '' }; if ($t.TotalHours -ge 48) { return [string][int][Math]::Floor($t.TotalDays), 'DAYS' }; if ($t.TotalMinutes -ge 60) { return ('{0}:{1:00}' -f [Math]::Floor($t.TotalHours), $t.Minutes), 'HOURS' }; return ('{0}:{1:00}' -f [Math]::Floor($t.TotalMinutes), $t.Seconds), 'MINUTES'
}
function Get-When($g) { $d = [int]($g.Local.Date - (Get-Now).Date).TotalDays; $day = if ($d -eq 0) { 'TODAY' } elseif ($d -eq 1) { 'TOMORROW' } elseif ($d -le 6) { $g.Local.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $g.Local }; return "$day $(if ($g.Known) { Format-Time $g.Local $false } else { 'TBA' })" }
function Write-Side($s, $x, $y, $w, $c) { $r = Get-Rank $s.Id; $f = if ((Get-Width $s.Abbr $Big) -le $w) { $Big } elseif ((Get-Width $s.Abbr $Mid) -le $w) { $Mid } else { $Small }; $n = Limit-Text $s.Abbr $f $w; Write-Clear $n ($x + [int][Math]::Floor(($w - (Get-Width $n $f)) / 2)) $y $f $White; if ($r) { $r = "#$r"; Write-Clear $r ($x + [int][Math]::Floor(($w - (Get-Width $r $Small)) / 2)) ($y + 9) $Small $RankColor } }
function Show-Next($g) {
    $us, $them = Get-Sides $g; $a = $us.Color; $b = $them.Color; if ([Math]::Abs($a[0] - $b[0]) + [Math]::Abs($a[1] - $b[1]) + [Math]::Abs($a[2] - $b[2]) -lt 90) { $b = Mix-Color $b (0, 0, 0) 0.5 }; $n, $unit = Get-Until $g; $when = Get-When $g; $mark = if ($us.Away -and -not $g.Neutral) { '@' } else { 'VS' }; Clear-Face $null
    if ($Look -eq 'board') {
        Fill-Box 0 0 64 64 (18, 20, 24); Fill-Box 1 1 62 62 (70, 76, 88); Fill-Box 2 2 60 60 (10, 12, 14); Fill-Box 3 3 29 12 (Mix-Color $a (0, 0, 0) 0.35); Fill-Box 33 3 28 12 (Mix-Color $b (0, 0, 0) 0.35); $n1 = $us.Abbr; $n2 = $them.Abbr; $k = 3; foreach ($t in $n1, $n2) { $f = if ((Get-Width $t $Mid) -le 26) { $Mid } else { $Small }; $t = Limit-Text $t $f 27; Write-Text $t ($k + [int][Math]::Floor((29 - (Get-Width $t $f)) / 2)) $(if ($f -eq $Mid) { 6 } else { 7 }) $f $White; $k = 33 }
        $s = if (((Get-Width $n $Big) + 1) * 2 -le 58) { 2 } else { 1 }; $led = 255, 70, 50; Fill-Box 4 18 56 20 (28, 8, 8); Write-Text $n (Get-Middle $n $Big $s) $(if ($s -eq 2) { 21 } else { 25 }) $Big $led $s; if ($unit) { Write-Middle $unit 41 $Small $Yellow }; Write-Middle $when 50 $Small $White; $r = $script:Mine.Record; if ($r) { Write-Middle "$($us.Abbr) $r" 57 $Small $Gray }; return
    }
    # two halves in the teams' colours, cut across
    for ($y = 0; $y -lt 64; $y++) { $cut = [int](40 - $y * 0.28); $k = 0.12 + 0.5 * $y / 64; Fill-Box 0 $y $cut 1 (Mix-Color $a (0, 0, 0) $k); Fill-Box $cut $y (64 - $cut) 1 (Mix-Color $b (0, 0, 0) $k); Fill-Box $cut $y 1 1 $White }
    Write-Side $us 1 3 29; Write-Side $them 37 3 26; Fill-Shade 0 21 64 43 (6, 8, 16) 0.6; $s = if (((Get-Width $n $Big) + 1) * 2 -2 -le 62) { 2 } else { 1 }; Write-Clear $n (Get-Middle $n $Big $s) $(if ($s -eq 2) { 24 } else { 27 }) $Big $White $s; if ($unit) { Write-Clear $unit (Get-Middle $unit $Small) 41 $Small $Yellow }
    Write-Clear $when (Get-Middle $when $Small) 56 $Small $White; $ball = $Balls[$Kind]; if ($unit) { Draw-Art $ball 2 (48 - [Math]::Floor($ball.Count / 2) - 3) $BallColors }; Write-Clear $mark (61 - (Get-Width $mark $Small)) 47 $Small $Gray
}
$script:Games = @(); $script:AskAt = [datetime]::MinValue; $script:Told = $false
Start-Face {
    $now = [datetime]::UtcNow
    if (-not $script:Games.Count -or $now -ge $script:AskAt) { try { Update-Ranks; $script:Games = @(Get-Schedule); $script:AskAt = $now.AddSeconds($Idle) } catch { if ("$_" -eq 'NOTEAM') { throw 'HELP|TEAM|NOT FOUND|This team was not found. Choose it again under Set up.' }; if (-not $script:Games.Count) { throw }; $script:AskAt = $now.AddSeconds(60) } }
    $live = $false; for ($i = 0; $i -lt $script:Games.Count; $i++) { if (Test-Near $script:Games[$i]) { $live = $true; try { $new = Read-Game (Get-Feed "$Feed/scoreboard/$($script:Games[$i].Id)"); if ($new) { $script:Games[$i] = $new } } catch { } } }
    # the live game, else a result for six hours, else the next game
    $on = @($script:Games | Where-Object { $_.State -eq 'in' })[0]; $ahead = @($script:Games | Where-Object { $_.State -eq 'pre' -and $Dead -notcontains $_.Status -and ($_.Utc -gt $now.AddHours(-6)) })[0]; $done = @($script:Games | Where-Object { $_.Done })[-1]; $wait = 60
    $pick = if ($on) { $on } elseif ($done -and $done.Utc -gt $now.AddHours(-9)) { $done } else { $null }
    if ($pick) { if ($Look -eq 'board') { Show-Stadium $pick 0 1 } else { Show-Colors $pick 0 1 }; $wait = if ($on) { $LiveTeam } else { 120 } }
    elseif ($ahead) { Show-Next $ahead; $left = ($ahead.Utc - $now).TotalSeconds; $wait = if ($left -lt 3600 -and $ahead.Known) { if ($left -le 0) { $LiveTeam } elseif ($left -lt 60) { 1 } else { [Math]::Min(15, $left - 59) } } else { 60 - [datetime]::Now.Second } }
    elseif ($done) { if ($Look -eq 'board') { Show-Stadium $done 0 1 } else { Show-Colors $done 0 1 }; $wait = 600 }
    else { Show-Notice $Title $BarColors[$Kind] ('NO GAMES', 'SET YET'); $wait = 600 }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return [Math]::Max(1, $wait)
} 'GAME DAY' (30, 110, 70) "Can't get the schedule right now. Trying again by itself."
