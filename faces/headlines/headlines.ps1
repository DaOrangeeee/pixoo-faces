# The newest headlines of a news site, for the Pixoo Faces app. It reads the site's public feed (RSS or Atom), no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'tv'        # tv, paper or plain
$Sources = @{ bbc = @('BBC NEWS', 'https://feeds.bbci.co.uk/news/rss.xml', @(190, 20, 30)); npr = @('NPR', 'https://feeds.npr.org/1001/rss.xml', @(40, 90, 190)); nyt = @('NYT', 'https://rss.nytimes.com/services/xml/rss/nyt/HomePage.xml', @(70, 74, 86)); world = @('BBC WORLD', 'https://feeds.bbci.co.uk/news/world/rss.xml', @(190, 20, 30)); tech = @('BBC TECH', 'https://feeds.bbci.co.uk/news/technology/rss.xml', @(20, 130, 150)); science = @('NPR SCIENCE', 'https://feeds.npr.org/1007/rss.xml', @(30, 140, 90)); espn = @('ESPN', 'https://www.espn.com/espn/rss/news', @(200, 30, 40)) }
$Pick = Get-Setting 'SOURCE' 'bbc'; $Own = (Get-Setting 'LINK' '') -replace '^feed:(//)?', 'https://'; $From = $Sources[$Pick]; if (-not $From) { $From = $Sources.bbc }
if ($Pick -eq 'own') { if (-not $Own) { Show-SetUp 'HEADLINES' (190, 20, 30) 'A FEED LINK'; Wait-ForHelp 'Paste the link of a news feed (RSS) under Set up, or choose one of the news sites.' }; if ($Own -notmatch '^https?://') { $Own = "https://$Own" }; $From = @('NEWS', $Own, @(90, 60, 190)) }
if ($TestWeb) { $From = @($From[0], "$TestWeb/rss", $From[2]) }
$script:List = $null; $script:AskAt = [datetime]::MinValue; $script:At = -1; $script:Name = $From[0]
function Get-TextOf($n) { if ($null -eq $n) { return '' }; $t = if ($n -is [string]) { $n } else { [string]$n.InnerText }; $t = [Net.WebUtility]::HtmlDecode(($t -replace '<[^>]+>', ' ')); return ($t -replace '\s+', ' ').Trim() }
function Get-News {
    $x = New-Object Xml.XmlDocument; $x.XmlResolver = $null; try { $x.LoadXml(((Get-Page $From[1]) -replace '(?s)<!DOCTYPE.*?>', '').Trim([char]0xFEFF, ' ', "`r", "`n")) } catch [Management.Automation.MethodInvocationException] { if ($script:WebCode) { throw }; if ("$_" -match 'LoadXml') { throw 'HELP|NOT A|NEWS FEED|This link does not lead to a news feed. Look for one called RSS on the site.' }; throw }
    $items = @($x.SelectNodes("//*[local-name()='item' or local-name()='entry']") | Select-Object -First 10); if (-not $items.Count) { throw 'HELP|NOT A|NEWS FEED|This link does not lead to a news feed. Look for one called RSS on the site.' }
    if ($Pick -eq 'own') { $t = Get-Plain (Get-TextOf $x.SelectSingleNode("/*/*[local-name()='channel']/*[local-name()='title'] | /*/*[local-name()='title']")); if ($t) { $script:Name = Limit-Name $t $Small 44 } }
    return @(foreach ($i in $items) { $t = Get-TextOf $i.SelectSingleNode("*[local-name()='title']"); if (-not $t) { continue }; $d = Get-TextOf $i.SelectSingleNode("*[local-name()='pubDate' or local-name()='published' or local-name()='updated']"); $when = $null; $o = [DateTimeOffset]::MinValue; if ([DateTimeOffset]::TryParse(($d -replace ' [A-Z]{3,4}$', $(if ($d -match 'E[SD]T$') { if ($d -match 'EST$') { ' -0500' } else { ' -0400' } } else { ' +0000' })), $Inv, 'None', [ref]$o)) { $when = $o.UtcDateTime }; @{ Text = $t; At = $when } })
}
function Get-Age($n) { if (-not $n.At) { return '' }; $m = ((Get-UtcNow) - $n.At).TotalMinutes; if ($m -lt 2) { return 'NOW' }; if ($m -lt 60) { return "$([int]$m)M AGO" }; if ($m -lt 1440) { return "$([int][Math]::Floor($m / 60))H AGO" }; return "$([int][Math]::Floor($m / 1440))D AGO" }
function Write-News([string]$t, $x, $y, $room, $tall, $c) {
    $p = Get-Plain $t; if (-not (Test-Drawable $p)) { Write-System $t $x $y $room $tall $c; return }; $rows = [Math]::Floor(($tall + 2) / 9); if ((Split-Lines $p $Mid $room 20).Count -le $rows) { $f = $Mid; $step = 9 } else { $f = $Small; $step = 7; $rows = [Math]::Floor(($tall + 2) / 7) }
    $lines = Split-Lines $p $f $room $rows; $y += [Math]::Floor(($tall - $lines.Count * $step + 2) / 2); foreach ($l in $lines) { Write-Text $l $x $y $f $c; $y += $step }
}
Start-Face {
    if (-not $script:List -or [datetime]::UtcNow -ge $script:AskAt) { try { $script:List = @(Get-News); $script:AskAt = [datetime]::UtcNow.AddSeconds($(if ($TestWeb) { 2 } else { 600 })) } catch { if ($script:WebCode -in 401, 403, 404, 410 -and $Pick -eq 'own') { throw 'HELP|LINK DOES|NOT WORK|The feed did not open. Check the link under Set up.' }; if (-not $script:List -or "$_" -like 'HELP|*') { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(120) } }
    $script:At = ($script:At + 1) % $script:List.Count; $n = $script:List[$script:At]; $c = $From[2]; $age = Get-Age $n; $w = [int][Math]::Ceiling(64 * ($script:At + 1) / $script:List.Count)
    if ($Style -eq 'paper') {
        Clear-Face (232, 224, 204); for ($k = 0; $k -lt 70; $k++) { Set-Dot (($k * 37) % 64) (($k * 23) % 64) (206, 196, 170) }; $ink = 40, 34, 30; $t = Limit-Text $script:Name $Mid 60; Write-Text $t (Get-Middle $t $Mid) 2 $Mid $ink; Fill-Box 2 10 60 1 $ink; Fill-Box 2 12 60 1 (150, 140, 120); Write-News $n.Text 3 15 59 40 $ink; Fill-Box 2 56 60 1 (150, 140, 120); Write-Text $age 3 58 $Small (150, 40, 36); $q = "$($script:At + 1)/$($script:List.Count)"; Write-Right $q 61 58 $Small (110, 100, 84)
    } elseif ($Style -eq 'plain') {
        Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (0, 0, 0) 0.45) (Mix-Color $c (0, 0, 0) 0.85); Write-News $n.Text 3 3 59 50 $White; Write-Text (Limit-Text $script:Name $Small (58 - (Get-Width $age $Small))) 3 56 $Small (Mix-Color $c (255, 255, 255) 0.55); Write-Right $age 61 56 $Small $Yellow; Fill-Box 0 63 $w 1 $Yellow
    } else {
        # a news room: the globe behind, a red band below
        Clear-Face $null; Fill-Down 0 0 64 64 (14, 30, 84) (6, 10, 34); foreach ($r in 26, 18, 9) { for ($k = 0; $k -lt 70; $k++) { $a = $k * [Math]::PI / 35; Set-Dot ([int](50 + [Math]::Cos($a) * $r)) ([int](22 + [Math]::Sin($a) * 26)) (70, 120, 220) 0.3 } }; foreach ($y in 9, 22, 35) { Fill-Shade 24 $y 40 1 (70, 120, 220) 0.25 }
        Fill-Box 0 0 64 9 $c; Fill-Box 0 9 64 1 (255, 255, 255); Write-Text (Limit-Text $script:Name $Small 46) 2 2 $Small $White; if (($script:At % 2) -eq 0) { Fill-Disc 58 4 2 (255, 255, 255) } else { Fill-Disc 58 4 2 (255, 170, 160) }; Write-News $n.Text 2 12 61 42 $White; Fill-Box 0 56 64 8 (240, 240, 245); Write-Text $age 2 58 $Small (30, 34, 60); $q = "$($script:At + 1)/$($script:List.Count)"; Write-Right $q 62 58 $Small $c
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 60 }; return 10
} 'HEADLINES' (190, 20, 30) "Can't open the news right now. Trying again by itself."
