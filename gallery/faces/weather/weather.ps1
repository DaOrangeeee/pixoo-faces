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
$City = Get-Setting 'CITY' ''
$Units = if ((Get-Setting 'UNITS' 'f') -eq 'c') { 'celsius' } else { 'fahrenheit' }
$Style = Get-Setting 'STYLE' 'forecast'      # forecast, scene, hours or simple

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
    return Get-Feed "${WeatherUrl}?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&temperature_unit=$Units&timezone=auto&forecast_days=4$(if ($Style -eq 'hours') { '&hourly=temperature_2m,precipitation_probability&forecast_hours=13' })"
}

# ---------------- THE PICTURE ----------------
$Warm = 255, 170, 80; $Cool = 120, 190, 255
function Format-Degrees($v) { return [string][int][Math]::Round([double]$v, [MidpointRounding]::AwayFromZero) }
function Show-Forecast([string]$name, $w) {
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
}
function Get-Heat([double]$v) {
    # a colour for the temperature, from icy to hot
    if ($Units -eq 'celsius') { $v = $v * 9 / 5 + 32 }
    $steps = @(@(-10, @(196, 160, 255)), @(20, @(120, 170, 255)), @(40, @(90, 215, 255)), @(58, @(110, 235, 190)), @(70, @(200, 235, 110)), @(82, @(255, 205, 70)), @(95, @(255, 130, 60)), @(110, @(255, 70, 80)))
    if ($v -le $steps[0][0]) { return , $steps[0][1] }
    for ($i = 1; $i -lt $steps.Count; $i++) { if ($v -le $steps[$i][0]) { return , (Mix-Color $steps[$i - 1][1] $steps[$i][1] (($v - $steps[$i - 1][0]) / ($steps[$i][0] - $steps[$i - 1][0]))) } }
    return , $steps[-1][1]
}
function Write-Degree($x, $y, $scale, $c) { Fill-Box ($x + $scale) $y $scale $scale $c; Fill-Box ($x + $scale) ($y + 2 * $scale) $scale $scale $c; Fill-Box $x ($y + $scale) $scale $scale $c; Fill-Box ($x + 2 * $scale) ($y + $scale) $scale $scale $c }
function Get-Place([string]$name, $word) { $n = Get-Plain $name; if (Test-Drawable $n) { return $n }; return $word }

# ---------------- SCENE: the sky as it is right now ----------------
function Draw-Cloud([double]$x, [double]$y, [double]$size, $light, $shade) {
    foreach ($b in @(0, 2.6, 3.2), @(4.6, 0.4, 4.6), @(9.4, 2, 3.8), @(13, 3.4, 2.4)) { Fill-Disc ($x + $b[0] * $size) ($y + ($b[1] + 1.3) * $size) ($b[2] * $size) $shade }
    foreach ($b in @(0, 2.6, 3.2), @(4.6, 0.4, 4.6), @(9.4, 2, 3.8), @(13, 3.4, 2.4)) { Fill-Disc ($x + $b[0] * $size) ($y + $b[1] * $size) ($b[2] * $size) $light }
}
function Show-Scene([string]$name, $w) {
    $day = [int]$w.current.is_day -eq 1; $kind = Get-Kind ([int]$w.current.weather_code) $day; $k = $kind[0]
    $sky = switch ($k) {
        'sun' { @(28, 112, 226), @(140, 208, 255) } 'moon' { @(5, 7, 28), @(34, 38, 92) } 'partly' { @(44, 122, 220), @(160, 212, 250) } 'cloudy' { @(8, 11, 34), @(40, 46, 88) }
        'cloud' { if ($day) { @(92, 116, 150), @(172, 188, 206) } else { @(16, 20, 38), @(48, 54, 80) } } 'rain' { if ($day) { @(44, 60, 92), @(96, 118, 150) } else { @(10, 14, 32), @(36, 46, 76) } }
        'snow' { if ($day) { @(118, 140, 176), @(200, 214, 232) } else { @(18, 24, 52), @(66, 78, 118) } } 'storm' { @(18, 16, 40), @(64, 56, 98) } default { if ($day) { @(120, 130, 146), @(186, 192, 200) } else { @(26, 30, 46), @(70, 76, 96) } }
    }
    Clear-Face $null; Fill-Down 0 0 64 64 $sky[0] $sky[1]
    if ($k -in 'moon', 'cloudy') {
        foreach ($p in (4, 13), (13, 20), (22, 10), (30, 25), (9, 33), (38, 13), (59, 35), (27, 34), (43, 33), (60, 12), (17, 28)) { Set-Dot $p[0] $p[1] (255, 255, 255) (0.35 + ($p[0] % 4) / 6) }
        Fill-Disc 48 20 13 (190, 206, 255) 0.10; Fill-Disc 48 20 8.4 (240, 243, 255); Fill-Disc 45 17 1.7 (204, 211, 236); Fill-Disc 51 22 2.2 (204, 211, 236); Fill-Disc 47 25 1.1 (204, 211, 236)
    }
    if ($k -in 'sun', 'partly') {
        Fill-Disc 48 20 16 (255, 236, 150) 0.14; Fill-Disc 48 20 12.5 (255, 232, 130) 0.22
        for ($n = 0; $n -lt 12; $n++) { $a = $n * [Math]::PI / 6 + 0.26; Draw-Line (48 + [Math]::Cos($a) * 11.5) (20 + [Math]::Sin($a) * 11.5) (48 + [Math]::Cos($a) * 14) (20 + [Math]::Sin($a) * 14) 1.2 (255, 226, 110) }
        Fill-Disc 48 20 8.6 (255, 196, 46); Fill-Disc 47.4 19.2 7 (255, 222, 90)
    }
    $light, $shade = switch ($k) { 'partly' { @(255, 255, 255), @(196, 214, 236) } 'cloudy' { @(104, 114, 158), @(66, 74, 116) } 'cloud' { if ($day) { @(232, 238, 246), @(166, 180, 200) } else { @(92, 100, 132), @(60, 66, 94) } } 'storm' { @(84, 78, 118), @(50, 46, 78) } 'snow' { if ($day) { @(236, 242, 250), @(178, 192, 214) } else { @(110, 122, 164), @(70, 80, 120) } } default { if ($day) { @(150, 166, 192), @(104, 120, 148) } else { @(78, 88, 122), @(48, 56, 86) } } }
    switch ($k) {
        { $_ -in 'partly', 'cloudy' } { Draw-Cloud 28 26 0.95 $light $shade }
        'cloud' { Draw-Cloud 40 13 0.8 (Mix-Color $light $sky[0] 0.35) (Mix-Color $shade $sky[0] 0.35); Draw-Cloud 4 18 0.65 (Mix-Color $light $sky[0] 0.5) (Mix-Color $shade $sky[0] 0.5); Draw-Cloud 25 22 1.15 $light $shade }
        { $_ -in 'rain', 'storm', 'snow' } { Draw-Cloud 43 14 0.8 (Mix-Color $light $sky[0] 0.4) (Mix-Color $shade $sky[0] 0.4); Draw-Cloud 25 17 1.15 $light $shade }
        'rain' { foreach ($p in (26, 29), (32, 32), (38, 28), (44, 33), (50, 29), (56, 32), (29, 37), (41, 37), (47, 38), (53, 36), (59, 39), (61, 27), (35, 39)) { Draw-Line $p[0] $p[1] ($p[0] - 1.4) ($p[1] + 3.6) 1 (130, 200, 255) } }
        'snow' { foreach ($p in (25, 29), (31, 33), (37, 29), (42, 34), (48, 30), (54, 33), (60, 29), (28, 38), (39, 39), (51, 38), (58, 38), (22, 35), (45, 40), (8, 22), (15, 30), (5, 33), (13, 15)) { Set-Dot $p[0] $p[1] (255, 255, 255); if ($p[0] % 2) { foreach ($d in (1, 0), (-1, 0), (0, 1), (0, -1)) { Set-Dot ($p[0] + $d[0]) ($p[1] + $d[1]) (255, 255, 255) 0.45 } } }; for ($x = 0; $x -lt 64; $x++) { $h = [int](3 + 1.6 * [Math]::Sin($x / 7) + [Math]::Sin($x / 3.1)); Fill-Box $x (64 - $h) 1 $h (240, 246, 255) } }
        'storm' { foreach ($p in (26, 30), (33, 33), (57, 30), (61, 35), (29, 38), (54, 38)) { Draw-Line $p[0] $p[1] ($p[0] - 1.4) ($p[1] + 3.6) 1 (120, 150, 220) }; foreach ($l in @(47, 25, 42, 33), @(42, 33, 47, 33), @(47, 33, 41, 43)) { Draw-Line $l[0] $l[1] $l[2] $l[3] 4.5 (255, 236, 130) ; }; foreach ($l in @(47, 25, 42, 33), @(42, 33, 47, 33), @(47, 33, 41, 43)) { Draw-Line $l[0] $l[1] $l[2] $l[3] 1.8 (255, 255, 235) } }
        'fog' { Fill-Disc 47 18 11 (255, 250, 235) 0.10; Fill-Disc 47 18 7 (255, 250, 235) 0.42; $n = 0; foreach ($y in 12, 18, 24, 30, 36) { $off = (4, 14, 0, 18, 7)[$n]; for ($x = $off; $x -lt $off + 46; $x++) { $a = 0.55 * [Math]::Sin([Math]::PI * ($x - $off) / 46); Set-Dot $x $y (245, 248, 252) $a; Set-Dot $x ($y + 1) (245, 248, 252) ($a * 0.8) }; $n++ } }
    }
    # words on a shade that grows towards the bottom
    for ($y = 34; $y -lt 64; $y++) { if ($k -eq 'snow' -and $y -gt 60) { break }; Fill-Shade 0 $y 64 1 (4, 8, 20) (0.42 * ($y - 33) / 30) }
    $edge = Mix-Color $sky[0] (0, 0, 0) 0.75
    Write-Clear (Limit-Words (Get-Place $name $kind[1]) $Small 60) 2 2 $Small (255, 255, 255) 1 $edge
    $t = Format-Degrees $w.current.temperature_2m; $scale = if (((Get-Width $t $Big) + 1) * 3 -le 42) { 3 } else { 2 }; $y = if ($scale -eq 3) { 39 } else { 45 }
    Write-Clear $t 2 $y $Big (255, 255, 255) $scale $edge; $x = 2 + ((Get-Width $t $Big) + 1) * $scale; Write-Degree ($x - 1) $y 1 (255, 255, 255)
    Write-Clear (Format-Degrees $w.daily.temperature_2m_max[0]) (63 - (Get-Width (Format-Degrees $w.daily.temperature_2m_max[0]) $Mid)) 45 $Mid (255, 196, 110) 1 $edge
    Write-Clear (Format-Degrees $w.daily.temperature_2m_min[0]) (63 - (Get-Width (Format-Degrees $w.daily.temperature_2m_min[0]) $Mid)) 54 $Mid (150, 212, 255) 1 $edge
}

# ---------------- HOURS: the next twelve hours as a curve, with the chance of rain ----------------
function Show-Hours([string]$name, $w) {
    Clear-Face $null; Fill-Down 0 0 64 64 (10, 14, 32) (6, 8, 18)
    $kind = Get-Kind ([int]$w.current.weather_code) ([int]$w.current.is_day -eq 1)
    Write-Text (Limit-Words (Get-Place $name $kind[1]) $Small 62) 1 1 $Small (170, 184, 214)
    $t = Format-Degrees $w.current.temperature_2m; $c = Get-Heat $w.current.temperature_2m
    Write-Text $t 1 9 $Big $c 2; Write-Degree (((Get-Width $t $Big) + 1) * 2 + 1) 9 1 $c; Draw-Icon $kind[0] 51 9 1
    $rain = @($w.hourly.precipitation_probability | ForEach-Object { if ($null -eq $_) { 0 } else { [int]$_ } }); $temps = @($w.hourly.temperature_2m | ForEach-Object { [double]$_ }); $most = 0; foreach ($n in $rain) { $most = [Math]::Max($most, $n) }
    if ($most -ge 10) { Write-Right "$most%" 62 20 $Small (90, 180, 255) }
    $n = [Math]::Min(13, $temps.Count); if ($n -lt 2) { return }
    $low = $high = $temps[0]; for ($i = 1; $i -lt $n; $i++) { $low = [Math]::Min($low, $temps[$i]); $high = [Math]::Max($high, $temps[$i]) }
    $span = [Math]::Max(4.0, $high - $low); $top = 31; $bottom = 47
    $at = { param($x) $f = $x * ($n - 1) / 63; $i = [Math]::Min($n - 2, [int][Math]::Floor($f)); $u = $f - $i; $u = $u * $u * (3 - 2 * $u); $temps[$i] + ($temps[$i + 1] - $temps[$i]) * $u }
    foreach ($y in 36, 46) { for ($x = 0; $x -lt 64; $x += 3) { Set-Dot $x $y (70, 84, 120) 0.45 } }
    for ($i = 0; $i -lt $n; $i++) { $h = [int][Math]::Round($rain[$i] * 14 / 100); if ($h) { $x = [int]($i * 63 / ($n - 1)); Fill-Down ($x - 1) (56 - $h) 3 $h (70, 170, 255) (26, 70, 150) } }
    $before = $null
    for ($x = 0; $x -lt 64; $x++) {
        $v = & $at $x; $y = $bottom - ($v - $low) / $span * ($bottom - $top); $c = Get-Heat $v
        for ($j = [int][Math]::Ceiling($y); $j -lt 56; $j++) { Set-Dot $x $j $c (0.42 * (1 - ($j - $y) / (57 - $y))) }
        if ($null -ne $before) { Draw-Line ($x - 1) $before $x $y 1.7 $c }; $before = $y
    }
    # where it is warmest and coldest
    $hi = 0; $lo = 0; for ($i = 1; $i -lt $n; $i++) { if ($temps[$i] -gt $temps[$hi]) { $hi = $i }; if ($temps[$i] -lt $temps[$lo]) { $lo = $i } }
    $x = [int]($hi * 63 / ($n - 1)); $text = Format-Degrees $high; Fill-Disc $x $top 1.6 (255, 255, 255); Write-Clear $text ([Math]::Max(1, [Math]::Min(62 - (Get-Width $text $Small), $x - 3))) ($top - 7) $Small (255, 255, 255) 1 (10, 14, 32)
    Fill-Box 0 56 64 1 (52, 64, 96)
    foreach ($i in 0, 4, 8, 12) { if ($i -ge $n) { continue }; $when = [datetime]::ParseExact([string]$w.hourly.time[$i], 'yyyy-MM-ddTHH:mm', $Inv); $text = if ($i -eq 0) { 'NOW' } elseif ($Hours24) { $when.ToString('%H', $Inv) } else { $when.ToString('%h', $Inv) + $when.ToString('tt', $Inv).Substring(0, 1) }; $wide = Get-Width $text $Small; $x = [int]($i * 63 / ($n - 1)); Write-Text $text ([Math]::Max(1, [Math]::Min(63 - $wide, $x - [Math]::Floor($wide / 2)))) 58 $Small (150, 164, 196) }
}

# ---------------- SIMPLE: one number to read from across the room ----------------
function Show-Simple([string]$name, $w) {
    $c = Get-Heat $w.current.temperature_2m; $kind = Get-Kind ([int]$w.current.weather_code) ([int]$w.current.is_day -eq 1)
    Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (0, 0, 0) 0.93) (Mix-Color $c (0, 0, 0) 0.78)
    Write-Middle (Limit-Words (Get-Place $name $kind[1]) $Small 62) 2 $Small (Mix-Color $c (255, 255, 255) 0.35)
    $t = Format-Degrees $w.current.temperature_2m; $scale = 4; while ($scale -gt 2 -and (Get-Width $t $Big) * $scale + 2 * $scale -gt 62) { $scale-- }
    $wide = ((Get-Width $t $Big) + 1) * $scale - $scale; $x = [Math]::Floor((64 - $wide - 5) / 2) + $(if ($t[0] -eq '-') { 0 } else { 1 }); $y = 25 - [Math]::Floor(7 * $scale / 2)
    Write-Shaded $t $x $y $Big (Mix-Color $c (255, 255, 255) 0.45) $c $scale; $d = if ($scale -gt 3) { 2 } else { 1 }; if ($x + $wide + 1 + 3 * $d -gt 64) { $d = 1 }; Write-Degree ($x + $wide + 1) $y $d (Mix-Color $c (255, 255, 255) 0.45)
    Draw-Icon $kind[0] 3 47 1; Write-Text $kind[1] 18 44 $Mid (Mix-Color $c (255, 255, 255) 0.6)
    $high = Format-Degrees $w.daily.temperature_2m_max[0]; $low = Format-Degrees $w.daily.temperature_2m_min[0]
    Write-Text $high 18 55 $Small $Warm; $x = 19 + (Get-Width $high $Small); Write-Text '/' $x 55 $Small $Muted; Write-Text $low ($x + 4) 55 $Small $Cool
}
function Show-Weather([string]$name, $w) {
    switch ($Style) { 'scene' { Show-Scene $name $w } 'hours' { Show-Hours $name $w } 'simple' { Show-Simple $name $w } default { Show-Forecast $name $w } }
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
