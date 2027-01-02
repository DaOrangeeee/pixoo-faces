# What happened on this day in history, for the Pixoo Faces app. Texts from Wikipedia (CC BY-SA), no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'book'; $Feed = 'https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/selected'; if ($TestWeb) { $Feed = "$TestWeb/onthisday" }       # book, film or stone
$script:List = $null; $script:Day = ''; $script:At = -1
function Get-Events([datetime]$d) {
    # the short ones, because long ones don't fit
    $all = @(foreach ($e in (Get-Feed "$Feed/$($d.ToString('MM/dd', $Inv))").selected) { $t = ([string]$e.text) -replace '\s*\((?:[^()]*pictured[^()]*|shown|depicted)\)', '' -replace '\s+', ' ' -replace '\s+([,.;:])', '$1' -replace '\.$', ''; $t = $t -replace '^[^:]{4,40}: (?=[A-Z])', ''; @{ Year = [int]$e.year; Text = (Get-Plain $t.Trim()); Long = (Split-Lines (Get-Plain $t.Trim()) $Small 58 30).Count } })
    $short = @($all | Where-Object { $_.Long -le 6 }); if ($short.Count -lt 3) { $short = @($all | Sort-Object { $_.Long } | Select-Object -First 5) }; if (-not $short.Count) { throw 'nothing found' }; return @($short | Sort-Object { $_.Year })
}
Start-Live {
    $n = Get-Now; $key = $n.ToString('MMdd', $Inv); if ($script:Day -ne $key) { try { $script:List = @(Get-Events $n); $script:Day = $key; $script:At = -1 } catch { if (-not $script:List) { throw } } }
    $script:At = ($script:At + 1) % $script:List.Count; $e = $script:List[$script:At]; $year = if ($e.Year -lt 0) { "$(- $e.Year) BC" } else { [string]$e.Year }; $date = $(if ($DayFirst) { $n.ToString('d MMM', $Inv) } else { $n.ToString('MMM d', $Inv) }).ToUpperInvariant(); $ago = "$($n.Year - $e.Year) YEARS AGO"; Clear-Face $null
    if ($Style -eq 'film') {
        # old film with holes at both sides
        Fill-Down 0 0 64 64 (70, 56, 40) (34, 26, 20); foreach ($x in 0, 58) { Fill-Box $x 0 6 64 (14, 12, 12); for ($y = 2; $y -lt 64; $y += 7) { Fill-Round ($x + 1) $y 4 4 (190, 176, 150) } }; Write-Clear $year (Get-Middle $year $Mid) 3 $Mid (255, 236, 190); $l = Split-Lines $e.Text $Small 48 6; $y = 14 + [int]((42 - $l.Count * 7) / 2); foreach ($w in $l) { Write-Clear $w (Get-Middle $w $Small) $y $Small (244, 230, 200) 1 (40, 28, 20); $y += 7 }; Write-Clear $date (Get-Middle $date $Small) 57 $Small (220, 180, 110)
    } elseif ($Style -eq 'stone') {
        # carved in stone
        Fill-Down 0 0 64 64 (150, 146, 140) (104, 100, 98); for ($k = 0; $k -lt 150; $k++) { Set-Dot (($k * 37 + 5) % 64) (($k * 53 + [Math]::Floor($k / 7)) % 64) $(if ($k % 2) { 176, 172, 164 } else { 88, 84, 84 }) 0.6 }; Fill-Box 0 0 64 1 (190, 186, 178); Fill-Box 0 63 64 1 (70, 66, 66); $cut = { param($t, $x, $y, $f) Write-Text $t ($x + 1) ($y + 1) $f (190, 186, 178); Write-Text $t $x $y $f (44, 40, 42) }; & $cut $year (Get-Middle $year $Big) 3 $Big; Fill-Box 12 12 40 1 (70, 66, 66); $l = Split-Lines $e.Text $Small 60 6; $y = 15 + [int]((41 - $l.Count * 7) / 2); foreach ($w in $l) { & $cut $w (Get-Middle $w $Small) $y $Small; $y += 7 }; & $cut $ago (Get-Middle $ago $Small) 57 $Small
    } else {
        Fill-Box 0 0 64 64 (92, 40, 28); Fill-Box 2 1 60 61 (240, 228, 200); Fill-Box 2 62 60 1 (200, 184, 150); $ink = 60, 40, 30; Write-Text $year 4 3 $Big (170, 40, 36); Write-Right $date 60 5 $Small (150, 120, 90); Fill-Box 4 12 56 1 (200, 180, 146); $l = Split-Lines $e.Text $Small 57 6; $y = 15; foreach ($w in $l) { Write-Text $w 4 $y $Small $ink; $y += 7 }; if ($l.Count -le 5) { Write-Text $ago 4 56 $Small (150, 120, 90) }
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 60 }; return 12
} { } 'ON THIS DAY' (120, 60, 40) "Can't open today's history right now. Trying again by itself."
