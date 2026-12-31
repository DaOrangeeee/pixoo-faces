# The next events of your own calendar, for the Pixoo Faces app. It reads the private link that Google, Outlook and Apple calendars offer.
# The link stays on this PC, encrypted by the app, and only your calendar's server is asked. With "Run in background" on, it pops up before events.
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
$Link = "$env:CALENDAR_LINK".Trim() -replace '^webcals?://', 'https://'; $Before = Get-Setting 'POPUPS' '10'      # minutes, or none
$Style = Get-Setting 'STYLE' 'list'        # list, next or day
$Blue = 50, 110, 220; $Bars = (90, 170, 255), (255, 140, 90), (120, 230, 140); $Every = 300; if ($TestWeb) { $Every = 1 }
if (-not $Link) { Show-SetUp 'CALENDAR' $Blue 'YOUR LINK'; Wait-ForHelp 'Paste the private link of your calendar under Set up. The guide shows where to find it.' }
if ($Link -notmatch '^https://' -and -not $TestWeb) { Show-Notice 'CALENDAR' $Blue ('LINK NOT', 'RIGHT'); Wait-ForHelp 'That is not a calendar link. It starts with https:// and usually ends in .ics. The guide shows where to find it.' }

# ---------------- READING THE CALENDAR FILE ----------------
$Zones = @{}; 'America/New_York=Eastern Standard Time;America/Detroit=Eastern Standard Time;America/Toronto=Eastern Standard Time;America/Chicago=Central Standard Time;America/Denver=Mountain Standard Time;America/Phoenix=US Mountain Standard Time;America/Los_Angeles=Pacific Standard Time;America/Vancouver=Pacific Standard Time;America/Anchorage=Alaskan Standard Time;Pacific/Honolulu=Hawaiian Standard Time;America/Halifax=Atlantic Standard Time;America/Mexico_City=Central Standard Time (Mexico);America/Sao_Paulo=E. South America Standard Time;Europe/London=GMT Standard Time;Europe/Dublin=GMT Standard Time;Europe/Lisbon=GMT Standard Time;Europe/Paris=Romance Standard Time;Europe/Madrid=Romance Standard Time;Europe/Brussels=Romance Standard Time;Europe/Berlin=W. Europe Standard Time;Europe/Amsterdam=W. Europe Standard Time;Europe/Rome=W. Europe Standard Time;Europe/Vienna=W. Europe Standard Time;Europe/Zurich=W. Europe Standard Time;Europe/Stockholm=W. Europe Standard Time;Europe/Oslo=W. Europe Standard Time;Europe/Copenhagen=Romance Standard Time;Europe/Prague=Central Europe Standard Time;Europe/Warsaw=Central European Standard Time;Europe/Athens=GTB Standard Time;Europe/Helsinki=FLE Standard Time;Europe/Istanbul=Turkey Standard Time;Europe/Moscow=Russian Standard Time;Asia/Dubai=Arabian Standard Time;Asia/Kolkata=India Standard Time;Asia/Bangkok=SE Asia Standard Time;Asia/Singapore=Singapore Standard Time;Asia/Shanghai=China Standard Time;Asia/Hong_Kong=China Standard Time;Asia/Seoul=Korea Standard Time;Asia/Tokyo=Tokyo Standard Time;Australia/Sydney=AUS Eastern Standard Time;Australia/Melbourne=AUS Eastern Standard Time;Australia/Brisbane=E. Australia Standard Time;Australia/Perth=W. Australia Standard Time;Pacific/Auckland=New Zealand Standard Time;UTC=UTC;Etc/UTC=UTC'.Split(';') | ForEach-Object { $q = $_.Split('='); $Zones[$q[0]] = $q[1] }
function Read-When([string]$rule, [string]$v) {
    # its own wall time and zone, so repeats keep their hour when the clocks change
    $m = [regex]::Match($v, '^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)?(Z?))?'); if (-not $m.Success) { return $null }; $g = $m.Groups
    $d = New-Object datetime ([int]$g[1].Value), ([int]$g[2].Value), ([int]$g[3].Value); if (-not $g[4].Success) { return @{ At = $d; All = $true; Zone = $null } }
    $d = $d.AddHours([int]$g[4].Value).AddMinutes([int]$g[5].Value); $zone = [TimeZoneInfo]::Local; if ($g[7].Value) { $zone = [TimeZoneInfo]::Utc } elseif ($rule -match 'TZID="?([^";:]+)') { $id = $Matches[1]; if ($Zones[$id]) { $id = $Zones[$id] }; try { $zone = [TimeZoneInfo]::FindSystemTimeZoneById($id) } catch { } }
    return @{ At = $d; All = $false; Zone = $zone }
}
function To-Local([datetime]$d, $zone) { if (-not $zone) { return $d }; $d = [datetime]::SpecifyKind($d, 'Unspecified'); if ($zone.IsInvalidTime($d)) { $d = $d.AddHours(1) }; return [TimeZoneInfo]::ConvertTime($d, $zone, [TimeZoneInfo]::Local) }
$DayNames = 'SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA'
function Get-Repeats([datetime]$first, [string]$rule, [datetime]$until) {
    # every start in its own zone, in order
    $r = @{}; foreach ($p in $rule.Split(';')) { $q = $p.Split('='); if ($q.Count -eq 2) { $r[$q[0].ToUpperInvariant()] = $q[1] } }
    $step = [Math]::Max(1, [int]('0' + $r.INTERVAL)); $most = if ($r['COUNT']) { [int]$r['COUNT'] } else { 100000 }; if ($r.UNTIL) { $u = Read-When '' $r.UNTIL; $e = $u.At; if ($u.All) { $e = $e.AddDays(1) } else { $e = $e.AddHours(14) }; if ($e -lt $until) { $until = $e } }
    $days = @(if ($r.BYDAY) { $r.BYDAY.Split(',') }); $n = 0
    for ($k = 0; $k -lt 12000; $k++) {
        $some = @(switch ($r.FREQ) {
            'DAILY' { $d = $first.AddDays($k * $step); if (-not $days.Count -or $DayNames[[int]$d.DayOfWeek] -in $days) { $d }; if ($d -gt $until) { $d } }
            'WEEKLY' { $week = $first.AddDays( - (([int]$first.DayOfWeek + 6) % 7) + 7 * $k * $step); if ($days.Count) { foreach ($i in 0..6) { $d = $week.AddDays($i); if ($DayNames[[int]$d.DayOfWeek] -in $days) { $d } } } else { $first.AddDays(7 * $k * $step) } }
            'MONTHLY' { $m = (New-Object datetime $first.Year, $first.Month, 1).AddMonths($k * $step) + $first.TimeOfDay; $long = [datetime]::DaysInMonth($m.Year, $m.Month)
                if ($days.Count) { $hits = @(foreach ($i in 0..($long - 1)) { $d = $m.AddDays($i); foreach ($w in $days) { if ($w -match '^([+-]?\d*)(\w\w)$' -and $DayNames[[int]$d.DayOfWeek] -eq $Matches[2]) { $nth = $Matches[1]; if (-not $nth -or ([int]$nth -gt 0 -and [Math]::Ceiling(($i + 1) / 7) -eq [int]$nth) -or ([int]$nth -lt 0 -and [Math]::Ceiling(($long - $i) / 7) -eq - [int]$nth)) { $d } } } }); if ($r.BYSETPOS) { $s = [int]$r.BYSETPOS; if ($s -lt 0) { $s += $hits.Count } else { $s-- }; if ($s -ge 0 -and $s -lt $hits.Count) { $hits[$s] } } else { $hits } }
                else { foreach ($x in $(if ($r.BYMONTHDAY) { $r.BYMONTHDAY.Split(',') } else { $first.Day })) { $x = [int]$x; if ($x -lt 0) { $x += $long + 1 }; if ($x -ge 1 -and $x -le $long) { $m.AddDays($x - 1) } } } }
            'YEARLY' { $y = $first.Year + $k * $step; if ($y -lt 9000 -and $first.Day -le [datetime]::DaysInMonth($y, $first.Month)) { (New-Object datetime $y, $first.Month, $first.Day) + $first.TimeOfDay } }
            default { $first } })
        foreach ($d in $some) { if ($d -lt $first) { continue }; if ($d -gt $until -or $n -ge $most) { return }; $n++; $d }
        if ($r.FREQ -notin 'DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY') { return }; if ($r.FREQ -eq 'YEARLY' -and $first.Year + $k * $step -gt $until.Year) { return }
    }
}
function Read-Calendar([string]$text, [datetime]$from, [datetime]$to) {
    if ($text -notmatch 'BEGIN:VCALENDAR') { throw 'HELP|NOT A|CALENDAR|The link does not lead to a calendar. Copy the private address that ends in .ics. The guide shows where to find it.' }
    $all = @(); $moved = @{}; $text = $text -replace '\r?\n[ \t]', ''
    foreach ($b in [regex]::Matches($text, '(?s)BEGIN:VEVENT\r?\n(.*?)END:VEVENT')) {
        $e = @{ Title = ''; Rule = ''; Out = @() }; $part = $b.Groups[1].Value -replace '(?s)BEGIN:VALARM.*?END:VALARM\r?\n?', ''
        foreach ($l in ($part -split '\r?\n')) {
            $m = [regex]::Match($l, '^([A-Z-]+)((?:;[^:"]*(?:"[^"]*")?)*):(.*)$'); if (-not $m.Success) { continue }; $v = $m.Groups[3].Value; $p = $m.Groups[2].Value
            switch ($m.Groups[1].Value) { 'SUMMARY' { $e.Title = $v -replace '\\n', ' ' -replace '\\(.)', '$1' } 'DTSTART' { $e.Start = Read-When $p $v } 'DTEND' { $e.End = Read-When $p $v } 'DURATION' { if ($v -match '^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?)?') { $e.Long = New-Object timespan ([int]('0' + $Matches[1])), ([int]('0' + $Matches[2])), ([int]('0' + $Matches[3])), 0 } } 'RRULE' { $e.Rule = $v } 'EXDATE' { foreach ($x in $v.Split(',')) { $w = Read-When $p $x; if ($w) { $e.Out += (To-Local $w.At $w.Zone) } } } 'UID' { $e.Uid = $v } 'RECURRENCE-ID' { $e.Was = Read-When $p $v } 'STATUS' { $e.Status = $v } }
        }
        if (-not $e.Start) { continue }; if ($e.Was) { $moved["$($e.Uid)|$((To-Local $e.Was.At $e.Was.Zone).ToString('s'))"] = $true }; if ($e.Status -eq 'CANCELLED') { continue }
        if ($e.End) { $e.Long = (To-Local $e.End.At $e.End.Zone) - (To-Local $e.Start.At $e.Start.Zone) } elseif (-not $e.Long) { $e.Long = New-Object timespan $(if ($e.Start.All) { 24 } else { 0 }), 0, 0 }; $all += $e
    }
    $found = @(foreach ($e in $all) {
        $starts = if ($e.Rule) { @(Get-Repeats $e.Start.At $e.Rule $to.AddDays(1)) } else { @($e.Start.At) }
        foreach ($s in $starts) { $l = To-Local $s $e.Start.Zone; if ($l -gt $to -or $l + $e.Long -le $from -or ($e.Rule -and ($l -in $e.Out -or $moved["$($e.Uid)|$($l.ToString('s'))"]))) { continue }; @{ Title = $(if ($e.Title) { $e.Title } else { 'Busy' }); At = $l; End = $l + $e.Long; All = $e.Start.All } }
    }); return @($found | Sort-Object { $_.At }, { $_.Title })
}

# ---------------- THE PICTURES ----------------
function Write-Title([string]$t, $x, $y, $room, [int]$most, $c) { $p = Get-Plain $t; if (-not (Test-Drawable $p)) { Write-System $t $x ($y - $(if ($most -eq 1) { 2 } else { 1 })) $room $(if ($most -eq 1) { 10 } else { 12 }) $c; return }; foreach ($l in (Split-Lines $p $Small $room $most)) { Write-Text $l $x $y $Small $c; $y += 7 } }
function Get-Label($e, [datetime]$now) {
    if ($e.All) { if ($e.At -le $now) { return 'TODAY' } } elseif ($e.At -le $now) { return 'NOW' }; $d = ($e.At.Date - $now.Date).TotalDays; $t = if ($e.All) { '' } else { Format-Time $e.At $false }
    $day = if ($d -eq 0) { '' } elseif ($d -eq 1) { 'TMRW' } elseif ($d -lt 7) { $e.At.ToString('ddd', $Inv).ToUpperInvariant() } else { Format-Day $e.At }; return "$day $t".Trim()
}
function Show-List($list, [datetime]$now) {
    Clear-Face (8, 10, 20); Show-Bar $now.ToString('ddd', $Inv).ToUpperInvariant() $(if ($DayFirst) { $now.ToString('d MMM', $Inv) } else { $now.ToString('MMM d', $Inv) }).ToUpperInvariant() $Blue
    if (-not $list.Count) { Draw-Art ('....w....', '...ww....', '..www....', '..www....', '..wwww..w', '...wwwwww', '....wwww.') 23 15 @{ w = (150, 180, 255) } 2; Write-Middle 'NOTHING' 36 $Mid $White; Write-Middle 'PLANNED' 47 $Mid $Gray; return }
    $e = $list[0]; $c = $Bars[0]; Fill-Box 0 9 64 25 (20, 30, 62); Fill-Box 0 9 2 25 $c; $left = $e.At - $now; $word = Get-Label $e $now
    Write-Text $word 4 11 $Small $Yellow; if (-not $e.All -and $left.TotalSeconds -gt 0 -and $left.TotalHours -lt 24) { $t = Format-Left $left; Write-Right $(if ((Get-Width "$word IN $t" $Small) -le 54) { "IN $t" } else { $t }) 62 11 $Small $Lime }
    Write-Title $e.Title 4 19 58 2 $White; $y = 36; $n = 1; foreach ($e in @($list | Select-Object -Skip 1 -First 2)) { Fill-Box 0 $y 2 13 $Bars[$n]; Write-Text (Get-Label $e $now) 4 $y $Small (Mix-Color $Bars[$n] (255, 255, 255) 0.2); Write-Title $e.Title 4 ($y + 7) 59 1 $White; $y += 15; $n++ }
}
# next: one event, large, with the time until it starts
function Show-Next($list, [datetime]$now) {
    if (-not $list.Count) { Show-List $list $now; return }; $e = $list[0]; $left = $e.At - $now; $soon = -not $e.All -and $left.TotalMinutes -le 15; Clear-Face $null; if ($soon) { Fill-Down 0 0 64 64 (200, 70, 50) (80, 14, 40) } else { Fill-Down 0 0 64 64 (44, 70, 170) (16, 14, 56) }
    $many = if ($e.All) { 'TODAY' } elseif ($left.TotalSeconds -le 0) { 'NOW' } elseif ($left.TotalMinutes -lt 60) { "$([Math]::Ceiling($left.TotalMinutes))" } elseif ($left.TotalHours -lt 24) { "$([Math]::Floor($left.TotalHours)):$($left.Minutes.ToString('00'))" } else { "$([int]($e.At.Date - $now.Date).TotalDays)" }; if ($e.All -and $e.At -gt $now) { $many = "$([int]($e.At.Date - $now.Date).TotalDays)" }
    $unit = if ($many -match '^\d+$') { if (-not $e.All -and $left.TotalMinutes -lt 60) { 'MINUTES' } elseif ($many -eq '1') { 'DAY' } else { 'DAYS' } } elseif ($many -match ':') { 'HOURS' } else { '' }
    $scale = if ((Get-Width $many $Big) * 2 -le 58) { 2 } else { 1 }; $x = 3; Write-Clear $many $x 4 $Big $White $scale; if ($unit) { $x += ((Get-Width $many $Big) + 1) * $scale + 1; if ($x + (Get-Width $unit $Small) -le 63) { Write-Clear $unit $x (4 + 7 * $scale - 5) $Small $Yellow } }
    Fill-Box 3 22 58 1 (255, 255, 255); $p = Get-Plain $e.Title; if (-not (Test-Drawable $p)) { Write-System $e.Title 3 25 59 24 $White } else { $f = if ((Split-Lines $p $Mid 59 4).Count -le 3) { $Mid } else { $Small }; $y = 26; foreach ($l in (Split-Lines $p $f 59 $(if ($f -eq $Mid) { 3 } else { 4 }))) { Write-Text $l 3 $y $f $White; $y += $(if ($f -eq $Mid) { 9 } else { 7 }) } }
    Write-Text (Get-Label $e $now) 3 56 $Small $Yellow
}
# day: today from morning to night, with a line for now
function Show-Day($list, [datetime]$now) {
    Clear-Face (8, 10, 20); Show-Bar $now.ToString('ddd', $Inv).ToUpperInvariant() $(if ($DayFirst) { $now.ToString('d MMM', $Inv) } else { $now.ToString('MMM d', $Inv) }).ToUpperInvariant() $Blue; $start = [Math]::Max(0, [Math]::Min(14, $now.Hour - 2)); $at = { param($t) 9 + ($t - $start) * 5.5 }
    for ($h = 0; $h -lt 10; $h += 2) { $y = [int](& $at ($start + $h)); Fill-Box 13 $y 51 1 (30, 36, 62); $n = if ($Hours24) { [string]($start + $h) } else { $q = ($start + $h) % 12; if (-not $q) { $q = 12 }; "$q$(if ($start + $h -lt 12) { 'A' } else { 'P' })" }; Write-Text $n (12 - (Get-Width $n $Small)) $y $Small (110, 120, 156) }
    $y = [int](& $at $now.TimeOfDay.TotalHours); if ($y -lt 64) { Fill-Box 12 $y 52 1 (255, 80, 70); Fill-Box 11 ($y - 1) 2 3 (255, 80, 70) }
    $n = 0; $last = -99; foreach ($e in $list) { if ($e.All -or $e.At.Date -ne $now.Date) { continue }; $a = [Math]::Max(9.0, (& $at $e.At.TimeOfDay.TotalHours)); $b = [Math]::Min(64.0, (& $at ($e.End - $now.Date).TotalHours)); if ($b -le 9 -or $a -ge 62) { continue }; $a = [int]$a; $tall = [Math]::Max(7, [int]$b - $a); $x = if ($a -lt $last) { 34 } else { 14 }; $c = $Bars[$n++ % 3]; Fill-Round $x $a (64 - $x) $tall (Mix-Color $c (8, 10, 20) 0.55); Fill-Box $x $a 1 $tall $c; Write-Title $e.Title ($x + 3) ($a + 1) (60 - $x) ([Math]::Max(1, [Math]::Floor($tall / 7))) $White; $last = $a + $tall }
}
$script:Text = $null; $script:AskAt = [datetime]::MinValue; $script:Told = @{}
Start-Face {
    $now = Get-Now
    if (-not $script:Text -or [datetime]::UtcNow -ge $script:AskAt) {
        try { $script:Text = Get-Page $Link; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every) }
        catch { if ($script:WebCode -in 401, 403, 404, 410) { throw 'HELP|LINK DOES|NOT WORK|The calendar did not open. Copy the private link again. The guide shows where to find it.' }; if (-not $script:Text) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(60) }
    }
    $list = @(Read-Calendar $script:Text $now $now.AddDays(30)); $list = @($list | Where-Object { -not ($_.All -and $_.At -lt $now.Date) } | Sort-Object { if ($_.All -and $_.At -le $now) { 1 } elseif ($_.At -le $now.AddMinutes(-30)) { 1 } else { 0 } }, { $_.At })
    if ($Before -ne 'none') { foreach ($e in $list) { if ($e.All) { continue }; $m = ($e.At - $now).TotalMinutes; $key = "$($e.Title)|$($e.At.ToString('s'))"; if ($m -le [int]$Before -and $m -gt -2 -and -not $script:Told[$key]) { $script:Told[$key] = $true; Clear-Face $null; Fill-Down 0 0 64 64 (60, 110, 230) (24, 30, 90); Draw-Art ('.w.....w.', 'wwwwwwwww', 'wbbbbbbbw', 'wwwwwwwww', 'wrrwwwwww', 'wrrwwwwww', 'wwwwwwwww') 4 5 @{ w = $White; b = (220, 70, 70); r = (255, 160, 60) } 2; Write-Text (Format-Time $e.At $false) 27 6 $Mid $White; Write-Text $(if ($m -lt 1) { 'NOW' } else { "IN $([Math]::Ceiling($m)) MIN" }) 27 16 $Small $Yellow; Write-Title $e.Title 3 28 59 5 $White; Send-Alert } } }
    if ($Style -eq 'next') { Show-Next $list $now } elseif ($Style -eq 'day') { Show-Day $list $now } else { Show-List $list $now }; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 0.5 }; return [Math]::Max(1, 60 - (Get-Now).Second)
} 'CALENDAR' $Blue "Can't open the calendar right now. Trying again by itself."
