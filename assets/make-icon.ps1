# Draws the app icon: a smiling face of glowing LEDs in a black Pixoo frame. Writes icon.ico and icon-256.png.
param([string]$Out = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing
$map = '.........', '.##...##.', '.##...##.', '.##...##.', '.........', '#.......#', '##.....##', '.#######.', '..#####..'
$tiny = '........', '..#..#..', '..#..#..', '........', '.#....#.', '.##..##.', '..####..', '........'
$mid = '..........', '..##..##..', '..##..##..', '..##..##..', '..........', '.#......#.', '.##....##.', '..######..', '...####...', '..........'
function Mix($t) { # amber at the top to coral at the bottom
    $a = 255, 200, 61; $b = 255, 84, 92
    0..2 | ForEach-Object { [int]($a[$_] + ($b[$_] - $a[$_]) * $t) }
}
function Round($x, $y, $w, $h, $r) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath; $d = [Math]::Max(0.1, $r * 2)
    $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90); $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure(); return $p
}
function Draw($n) {
    $bmp = New-Object Drawing.Bitmap $n, $n; $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
    $m = if ($n -le 40) { if ($n % 20 -eq 0) { $mid } else { $tiny } } else { $map }
    $c = $m.Length; $edge = if ($n -le 40) { 0 } else { $n * 0.03 }
    $body = Round $edge $edge ($n - 2 * $edge) ($n - 2 * $edge) ($n * 0.21)
    $fill = New-Object Drawing.Drawing2D.LinearGradientBrush ([Drawing.RectangleF]::new(0, 0, $n, $n)), ([Drawing.Color]::FromArgb(255, 44, 46, 54)), ([Drawing.Color]::FromArgb(255, 16, 17, 21)), 90
    $g.FillPath($fill, $body)
    if ($n -le 40) { $g.DrawPath((New-Object Drawing.Pen ([Drawing.Color]::FromArgb(255, 90, 96, 112)), 1), (Round 0.5 0.5 ($n - 1) ($n - 1) ($n * 0.2))) }
    if ($n -ge 48) {
        $b = $n * 0.085; $g.FillPath((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 7, 8, 10))), (Round $b $b ($n - 2 * $b) ($n - 2 * $b) ($n * 0.15)))
    }
    $pad = if ($n -le 40) { [Math]::Floor(($n - $c * [Math]::Floor($n / $c)) / 2) } else { $n * 0.165 }
    $cell = if ($n -le 40) { [Math]::Floor($n / $c) } else { ($n - 2 * $pad) / $c }
    if ($n -ge 48) { # light spilling from each lit LED
        for ($y = 0; $y -lt $c; $y++) { for ($x = 0; $x -lt $c; $x++) { if ($m[$y][$x] -eq '#') {
            $rgb = Mix ($y / ($c - 1)); $cx = $pad + ($x + .5) * $cell; $cy = $pad + ($y + .5) * $cell; $r = $cell * 1.7
            $p = New-Object Drawing.Drawing2D.GraphicsPath; $p.AddEllipse([single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
            $pb = New-Object Drawing.Drawing2D.PathGradientBrush $p; $pb.CenterColor = [Drawing.Color]::FromArgb(60, $rgb[0], $rgb[1], $rgb[2]); $pb.SurroundColors = @([Drawing.Color]::FromArgb(0, $rgb[0], $rgb[1], $rgb[2])); $g.FillPath($pb, $p) } } }
    }
    for ($y = 0; $y -lt $c; $y++) { for ($x = 0; $x -lt $c; $x++) {
        $lit = $m[$y][$x] -eq '#'; if (-not $lit -and $n -lt 64) { continue }
        $rgb = if ($lit) { Mix ($y / ($c - 1)) } else { 24, 25, 30 }
        $gap = if ($n -le 40) { 0 } else { $cell * 0.09 }; $s = $cell - 2 * $gap
        $br = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, $rgb[0], $rgb[1], $rgb[2]))
        if ($n -le 40) { $g.SmoothingMode = 'None'; $g.FillRectangle($br, [int]($pad + $x * $cell), [int]($pad + $y * $cell), [int]$cell, [int]$cell) }
        else { $g.FillPath($br, (Round ($pad + $x * $cell + $gap) ($pad + $y * $cell + $gap) $s $s ($s * 0.28))) }
    } }
    $g.Dispose(); return $bmp
}
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256; $blobs = @()
foreach ($n in $sizes) { $b = Draw $n; $ms = New-Object IO.MemoryStream; $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $blobs += , $ms.ToArray(); if ($n -eq 256) { $b.Save("$Out\icon-256.png") } }
$o = New-Object IO.MemoryStream; $w = New-Object IO.BinaryWriter $o
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count); $at = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) { $w.Write([byte]($sizes[$i] % 256)); $w.Write([byte]($sizes[$i] % 256)); $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$blobs[$i].Length); $w.Write([uint32]$at); $at += $blobs[$i].Length }
foreach ($b in $blobs) { $w.Write($b) }
[IO.File]::WriteAllBytes("$Out\icon.ico", $o.ToArray())
# contact sheet for checking the small sizes
$sheet = New-Object Drawing.Bitmap 620, 280; $g = [Drawing.Graphics]::FromImage($sheet); $g.Clear([Drawing.Color]::FromArgb(230, 232, 236)); $g.FillRectangle([Drawing.Brushes]::Black, 270, 140, 350, 140); $g.DrawImage((Draw 256), 5, 10); $x = 280
foreach ($n in 16, 20, 24, 32, 48, 64) { $i = Draw $n; $g.DrawImage($i, $x, 30, $n, $n); $g.DrawImage($i, $x, 170, $n, $n); $x += $n + 16 }
$sheet.Save("$Out\..\build\icon-sheet.png")
