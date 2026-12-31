# The games the Epic Games Store gives away right now, for the Pixoo Faces app. Public store list, no account or key. With "Run in background" on, a new free game pops up.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'cover'; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'        # cover or ticket
$Feed = 'https://store-site-backend-static.ak.epicgames.com/freeGamesPromotions?locale=en-US&country=US&allowCountries=US'; if ($TestWeb) { $Feed = "$TestWeb/free" }
$Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'free-games.txt'; $script:Known = $null; try { $script:Known = @(Get-Content $Memory -ErrorAction Stop) } catch { }
$script:Now = $null; $script:Soon = @(); $script:AskAt = [datetime]::MinValue; $script:At = -1; $script:Pics = @{}
function Get-Offer($groups) { foreach ($g in @($groups)) { foreach ($o in @($g.promotionalOffers)) { if ($o -and [int]$o.discountSetting.discountPercentage -eq 0) { return @{ From = (Read-Utc ([string]$o.startDate)); To = (Read-Utc ([string]$o.endDate)) } } } }; return $null }
function Get-Art([string]$url) {
    if ($url -notmatch '^https://[\w.-]+\.epicgames\.com/' -and -not ($TestWeb -and $url.StartsWith($TestWeb))) { return $null }; if ($script:Pics.ContainsKey($url)) { return $script:Pics[$url] }; $img = $null
    try { $q = [Net.WebRequest]::Create($url + $(if ($TestWeb) { '' } else { '?w=180&h=240&resize=1' })); $q.Timeout = 15000; $q.UserAgent = 'PixooFaces/1.6'; $q.Accept = 'image/png,image/jpeg'; $r = $q.GetResponse(); $ms = New-Object IO.MemoryStream; $r.GetResponseStream().CopyTo($ms); $r.Close(); $img = [Drawing.Image]::FromStream($ms) } catch { }
    $script:Pics[$url] = $img; return $img
}
function Update-Games {
    $now = Get-UtcNow; $a = @(); $b = @()
    foreach ($e in (Get-Feed $Feed).data.Catalog.searchStore.elements) {
        if (-not $e.promotions) { continue }; $pic = $null; foreach ($kind in 'OfferImageTall', 'Thumbnail', 'OfferImageWide', 'DieselStoreFrontTall') { if (-not $pic) { $pic = @($e.keyImages | Where-Object { $_.type -eq $kind })[0] } }; $g = @{ Name = [string]$e.title; Pic = $(if ($pic) { [string]$pic.url } else { '' }) }
        $o = Get-Offer $e.promotions.promotionalOffers; if ($o -and $o.From -le $now -and $o.To -gt $now) { $g.To = $o.To; $a += $g; continue }; $o = Get-Offer $e.promotions.upcomingPromotionalOffers; if ($o -and $o.From -gt $now) { $g.From = $o.From; $g.To = $o.To; $b += $g }
    }
    $script:Now = @($a | Sort-Object { $_.To }); $script:Soon = @($b | Sort-Object { $_.From })
}
function Format-Until([datetime]$utc) { $l = $utc.ToLocalTime(); $d = ($l.Date - (Get-Now).Date).TotalDays; if ($d -le 0) { return 'TODAY' }; if ($d -eq 1) { return 'TOMORROW' }; if ($d -le 6) { return $l.ToString('dddd', $Inv).ToUpperInvariant() }; return Format-Day $l }
function Show-Game($g, [string]$tag, [string]$foot, $c) {
    if ((Get-Width $foot $Small) -gt $(if ($Style -eq 'ticket') { 54 } else { 60 })) { $foot = $foot -replace '(MON|TUE|WED|THU|FRI|SAT|SUN)\w*DAY$', '$1' -replace 'TOMORROW$', 'TMRW' }
    $art = Get-Art $g.Pic; Clear-Face $null; Fill-Down 0 0 64 64 (40, 30, 90) (12, 10, 34)
    if ($Style -eq 'ticket') {
        Fill-Box 2 3 60 58 (246, 240, 226); foreach ($y in 40) { Fill-Disc 2 $y 3 (20, 16, 50); Fill-Disc 61 $y 3 (20, 16, 50); for ($x = 7; $x -lt 58; $x += 4) { Fill-Box $x $y 2 1 (150, 140, 160) } }; if ($art) { Draw-Cropped $art 5 6 23 30 } else { Fill-Box 5 6 23 30 (90, 70, 170); Draw-Art ('.pppppppp.', 'pppppppppp', 'ppwppppypp', 'pwwwppypyp', 'ppwppppypp', 'pppp..pppp', 'ppp....ppp') 6 15 @{ p = (40, 34, 90); w = $White; y = $Yellow } 2 }
        $ink = 40, 30, 70; $y = 7; foreach ($l in (Split-Lines (Get-Plain $g.Name) $Small 31 4)) { Write-Text $l 31 $y $Small $ink; $y += 7 }; Write-Middle $tag 44 $Mid (200, 40, 60); Write-Middle $foot 54 $Small $ink; return
    }
    if ($art) { Draw-Cropped $art 0 0 64 64 } else { Draw-Art ('.pppppppp.', 'pppppppppp', 'ppwppppypp', 'pwwwppypyp', 'ppwppppypp', 'pppp..pppp', 'ppp....ppp') 12 13 @{ p = (90, 80, 200); w = $White; y = $Yellow } 4 }
    $lines = Split-Lines (Get-Plain $g.Name) $Small 60 2; $top = 55 - 7 * $lines.Count; for ($y = $top - 9; $y -lt 64; $y++) { Fill-Shade 0 $y 64 1 (0, 0, 0) ([Math]::Min(0.82, ($y - $top + 10) / 11)) }; $y = $top; foreach ($l in $lines) { Write-Clear $l 2 $y $Small $White; $y += 7 }; Write-Clear $foot 2 57 $Small $Yellow
    $w = (Get-Width $tag $Small) + 4; Fill-Box 0 0 $w 9 $c; Write-Text $tag 2 2 $Small $White
}
Start-Face {
    if (-not $script:Now -and -not $script:Soon -or [datetime]::UtcNow -ge $script:AskAt) {
        try { Update-Games; $script:AskAt = [datetime]::UtcNow.AddSeconds($(if ($TestWeb) { 1 } else { 1800 })) } catch { if ($null -eq $script:Now) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(300) }
        $names = @($script:Now | ForEach-Object { $_.Name }); if ($null -ne $script:Known) { foreach ($g in $script:Now) { if ($g.Name -notin $script:Known -and $PopUps) { Show-Game $g 'NEW FREE GAME' "UNTIL $(Format-Until $g.To)" (20, 150, 80); Send-Alert } } }; $script:Known = $names; try { Set-Content $Memory $names -Encoding UTF8 } catch { }
    }
    $all = @($script:Now | ForEach-Object { @{ G = $_; Tag = 'FREE NOW'; Foot = "UNTIL $(Format-Until $_.To)"; C = (20, 150, 80) } }) + @($script:Soon | ForEach-Object { @{ G = $_; Tag = 'FREE SOON'; Foot = "FROM $(Format-Until $_.From)"; C = (50, 90, 200) } })
    if (-not $all.Count) { Show-Notice 'FREE GAMES' (50, 90, 200) ('NONE', 'RIGHT NOW'); if ($TestWeb) { return 1 }; return 600 }
    $script:At = ($script:At + 1) % $all.Count; $x = $all[$script:At]; Show-Game $x.G $x.Tag $x.Foot $x.C; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 60 }; if ($all.Count -gt 1) { return 12 }; return 300
} 'FREE GAMES' (50, 90, 200) "Can't open the store's list right now. Trying again by itself."
