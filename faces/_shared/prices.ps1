# The pictures of the two price faces. Needs base.ps1 and more.ps1. One item is @{ Name; Price; Change (percent, or null); Line (prices, old to new) }.
$Up = 60, 220, 120; $Down = 255, 84, 84
function Format-Price([double]$p) {
    $a = [Math]::Abs($p); if ($a -ge 100000) { return $p.ToString('#,0', $Inv) }; if ($a -ge 1000) { return $p.ToString('#,0', $Inv) }; if ($a -ge 1) { return $p.ToString('0.00', $Inv) }; if ($a -ge 0.01) { return $p.ToString('0.0000', $Inv) }; return $p.ToString('0.000000', $Inv)
}
function Get-Way($i) { if ($null -eq $i.Change -or [Math]::Abs($i.Change) -lt 0.005) { return , $Gray }; if ($i.Change -gt 0) { return , $Up }; return , $Down }
function Format-Change($i) { if ($null -eq $i.Change) { return '' }; $v = [Math]::Abs($i.Change); return $(if ($v -ge 100) { '0' } elseif ($v -ge 10) { '0.0' } else { '0.00' }) | ForEach-Object { $v.ToString($_, $Inv) + '%' } }
function Draw-Arrow($x, $y, $i) { $c = Get-Way $i; if ($c[0] -eq $Gray[0]) { Fill-Box $x ($y + 2) 5 1 $c } elseif ($i.Change -gt 0) { Draw-Art ('..c..', '.ccc.', 'ccccc') $x ($y + 1) @{ c = $c } } else { Draw-Art ('ccccc', '.ccc.', '..c..') $x ($y + 1) @{ c = $c } } }
function Draw-Chart($line, $x, $y, $w, $h, $c, [double]$fill = 0.4) {
    $l = @($line); if ($l.Count -lt 2) { return }; $low = $high = $l[0]; foreach ($v in $l) { $low = [Math]::Min($low, $v); $high = [Math]::Max($high, $v) }; $span = [Math]::Max($high - $low, [Math]::Abs($high) * 0.0005 + 1e-12); $before = $null
    for ($k = 0; $k -lt $w; $k++) { $f = $k * ($l.Count - 1) / ($w - 1); $i = [Math]::Min($l.Count - 2, [int][Math]::Floor($f)); $v = $l[$i] + ($l[$i + 1] - $l[$i]) * ($f - $i); $q = $y + ($h - 1) * (1 - ($v - $low) / $span); if ($fill) { for ($j = [int][Math]::Ceiling($q); $j -lt $y + $h; $j++) { Set-Dot ($x + $k) $j $c ($fill * (1 - ($j - $q) / ($h + 2))) } }; if ($null -ne $before) { Draw-Line ($x + $k - 1) $before ($x + $k) $q 1.3 $c }; $before = $q }
}
function Show-PriceList($items, [int]$page) {
    # three below each other, each over its own chart
    Clear-Face (8, 10, 18); $y = 0; foreach ($i in @($items | Select-Object -Skip ($page * 3) -First 3)) {
        $c = Get-Way $i; Draw-Chart $i.Line 0 ($y + 9) 64 11 $c 0.3; $n = Limit-Text $i.Name $Small 30; Write-Clear $n 2 ($y + 2) $Small $White; $t = Format-Change $i; $x = 63 - (Get-Width $t $Small); if ($t) { Write-Clear $t $x ($y + 2) $Small $c; Draw-Arrow ($x - 7) ($y + 1) $i }
        $p = Format-Price $i.Price; $f = if ((Get-Width $p $Big) -le 60 -and (Test-Letters $p $Big)) { $Big } else { $Mid }; Write-Clear $p 2 ($y + 10) $f $White; Fill-Box 0 ($y + 20) 64 1 (36, 42, 64); $y += 21 }
}
function Show-PriceBig($i, [int]$page, [int]$pages) {
    # one at a time, large
    $c = Get-Way $i; Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (4, 6, 14) 0.86) (Mix-Color $c (4, 6, 14) 0.62); if (@($i.Line).Count -ge 2) { Draw-Chart $i.Line 0 36 64 26 $c 0.55 } else { $a = if ($c[0] -eq $Gray[0]) { @('.......', 'ccccccc', '.......') } elseif ($i.Change -gt 0) { @('...c...', '..ccc..', '.ccccc.', 'ccccccc', '..ccc..', '..ccc..') } else { @('..ccc..', '..ccc..', 'ccccccc', '.ccccc.', '..ccc..', '...c...') }; Draw-Art $a 21 38 @{ c = (Mix-Color $c (4, 6, 14) 0.3) } 3 }
    Write-Clear (Limit-Text $i.Name $Mid 34) 2 2 $Mid $White; $t = Format-Change $i; if ($t) { $x = 63 - (Get-Width $t $Small); Write-Clear $t $x 4 $Small $c; if ($x - 7 -gt 3 + (Get-Width $i.Name $Mid)) { Draw-Arrow ($x - 7) 3 $i } }
    $p = Format-Price $i.Price; $s = if (((Get-Width $p $Mid) + 1) * 2 - 2 -le 60) { 2 } else { 1 }; $f = if ($s -eq 2) { $Mid } elseif ((Get-Width $p $Big) -le 60 -and (Test-Letters $p $Big)) { $Big } else { $Mid }; Write-Clear $p (Get-Middle $p $f $s) $(if ($s -eq 2) { 15 } else { 18 }) $f $White $s
    if ($pages -gt 1) { $x = 33 - $pages * 2; for ($k = 0; $k -lt $pages; $k++) { Fill-Box ($x + $k * 4) 62 2 1 $(if ($k -eq $page) { $White } else { $Gray }) } }
}
function Show-PriceTiles($items, [int]$page) {
    # coloured blocks, like the maps of the stock market
    Clear-Face (6, 8, 14); $some = @($items | Select-Object -Skip ($page * 4) -First 4); $n = $some.Count; $k = 0
    foreach ($i in $some) {
        $w = if ($n -eq 1 -or ($n -eq 3 -and $k -eq 0)) { 64 } elseif ($n -eq 2) { 64 } else { 32 }; $x = if ($n -le 2) { 0 } elseif ($n -eq 3) { if ($k -eq 2) { 32 } else { 0 } } else { 32 * ($k % 2) }; $y = if ($n -eq 1) { 0 } elseif ($n -eq 2) { 32 * $k } elseif ($n -eq 3) { if ($k) { 32 } else { 0 } } else { 32 * [Math]::Floor($k / 2) }; $h = if ($n -eq 1) { 64 } else { 32 }
        $c = Get-Way $i; $deep = 0.72 - 0.5 * [Math]::Min(1.0, [Math]::Abs([double]$i.Change) / 5); Fill-Down $x $y ($w - 1) ($h - 1) (Mix-Color $c (0, 0, 0) $deep) (Mix-Color $c (0, 0, 0) ([Math]::Min(0.9, $deep + 0.16)))
        $f = if ((Get-Width $i.Name $Mid) -le $w - 4) { $Mid } else { $Small }; $q = Limit-Text $i.Name $f ($w - 3); $top = $y + [Math]::Floor($h / 2) - 11; Write-Clear $q ($x + [Math]::Floor(($w - (Get-Width $q $f)) / 2)) $top $f $White; $t = (Format-Change $i) -replace '(\.\d)\d%', '$1%'; if ($t) { $t = $(if ($i.Change -lt 0) { '-' } else { '+' }) + $t }; Write-Clear $t ($x + [Math]::Floor(($w - (Get-Width $t $Small)) / 2)) ($top + 9) $Small $White; $p = Format-Price $i.Price; if ((Get-Width $p $Small) -gt $w - 3) { $p = ([double]$i.Price).ToString('0', $Inv) }; Write-Clear $p ($x + [Math]::Floor(($w - (Get-Width $p $Small)) / 2)) ($top + 16) $Small (225, 230, 240); $k++
    }
}
$script:PricePage = -1
function Show-Prices($items) {
    # turns the page and returns the seconds until the next one
    $per = switch ($Style) { 'big' { 1 } 'tiles' { 4 } default { 3 } }; $pages = [Math]::Max(1, [Math]::Ceiling($items.Count / $per)); $script:PricePage = ($script:PricePage + 1) % $pages
    switch ($Style) { 'big' { Show-PriceBig $items[$script:PricePage] $script:PricePage $pages } 'tiles' { Show-PriceTiles $items $script:PricePage } default { Show-PriceList $items $script:PricePage } }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; if ($pages -gt 1) { return 8 }; return 30
}
