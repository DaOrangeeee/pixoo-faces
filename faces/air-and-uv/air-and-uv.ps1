# Air quality and the strength of the sun in your city, for the Pixoo Faces app. Free from open-meteo.com, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$City = Get-Setting 'CITY' ''; $Style = Get-Setting 'STYLE' 'dials'; $AirUrl = 'https://air-quality-api.open-meteo.com/v1/air-quality'; if ($TestWeb) { $AirUrl = "$TestWeb/v1/air" }       # dials, day or face
if (-not $City) { Show-SetUp 'AIR AND SUN' (30, 140, 130) 'YOUR CITY'; Wait-ForHelp 'Type your city under Set up.' }
function Get-Air([double]$v) { foreach ($s in @(50, 'GOOD', @(80, 220, 110)), @(100, 'FAIR', @(250, 220, 70)), @(150, 'SENSITIVE', @(255, 150, 50)), @(200, 'BAD', @(255, 70, 70)), @(300, 'VERY BAD', @(190, 80, 220)), @(9999, 'DANGER', @(160, 30, 60))) { if ($v -le $s[0]) { return $s[1], $s[2] } } }
function Get-Sun([double]$v) { foreach ($s in @(2.5, 'LOW', @(80, 220, 110)), @(5.5, 'MEDIUM', @(250, 220, 70)), @(7.5, 'HIGH', @(255, 150, 50)), @(10.5, 'VERY HIGH', @(255, 70, 70)), @(99, 'EXTREME', @(190, 80, 220))) { if ($v -le $s[0]) { return $s[1], $s[2] } } }
function Draw-Half([double]$cx, [double]$cy, [double]$r, [double]$f, $c) { for ($j = [int](- $r - 2); $j -le 1; $j++) { for ($k = [int](- $r - 2); $k -le $r + 2; $k++) { $d = [Math]::Sqrt($k * $k + $j * $j); $a = 2.6 - [Math]::Abs($d - $r); if ($a -gt 0) { $t = [Math]::Atan2(- $j, - $k) / [Math]::PI; if ($t -lt 0) { $t = 0 }; Set-Dot ([int]($cx + $k)) ([int]($cy + $j)) $(if ($t -le $f) { $c } else { 40, 46, 70 }) $a } } } }
$script:Place = $null; $script:Air = $null; $script:AskAt = [datetime]::MinValue
Start-Face {
    if (-not $script:Place) { $script:Place = Find-Place $City; if (-not $script:Place) { throw "HELP|CITY|NOT FOUND|No city named '$City' was found. Try only the city, or add the state or country, like Portland, Maine." } }
    if (-not $script:Air -or [datetime]::UtcNow -ge $script:AskAt) { try { $script:Air = Get-Feed "${AirUrl}?$(Get-Spot $script:Place)&current=us_aqi,uv_index&hourly=us_aqi,uv_index&forecast_days=1&timezone=auto"; $script:AskAt = [datetime]::UtcNow.AddSeconds($(if ($TestWeb) { 1 } else { 1200 })) } catch { if (-not $script:Air) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(120) } }
    $q = [double]$script:Air.current.us_aqi; $u = [double]$script:Air.current.uv_index; $aw, $ac = Get-Air $q; $uw, $uc = Get-Sun $u; $name = Get-Plain ([string]$script:Place.name); $uv = @($script:Air.hourly.uv_index | ForEach-Object { [double]$_ }); $top = 0.0; $at = 12; for ($i = 0; $i -lt $uv.Count; $i++) { if ($uv[$i] -gt $top) { $top = $uv[$i]; $at = $i } }; Clear-Face $null
    if ($Style -eq 'face') {
        # a face that shows how the air feels
        Fill-Down 0 0 64 64 (Mix-Color $ac (0, 0, 0) 0.55) (Mix-Color $ac (0, 0, 0) 0.85); Fill-Disc 32 24 17.5 (Mix-Color $ac (0, 0, 0) 0.35); Fill-Disc 32 24 16 $ac; $ink = 30, 30, 44; Fill-Disc 26 20 2 $ink; Fill-Disc 38 20 2 $ink; $bend = if ($q -le 50) { 4 } elseif ($q -le 100) { 1.5 } elseif ($q -le 150) { -1.5 } else { -4 }; for ($x = -8; $x -le 8; $x++) { Fill-Disc (32 + $x) (30 + $bend * (1 - $x * $x / 64.0) - $bend / 2) 0.9 $ink }; if ($q -gt 150) { Fill-Round 24 26 16 9 (236, 240, 248); Fill-Box 26 29 12 1 (180, 190, 210); Fill-Box 26 31 12 1 (180, 190, 210) }
        Write-Clear "AIR $([int]$q)" (Get-Middle "AIR $([int]$q)" $Mid) 45 $Mid $White; $t = "$aw   UV $([int][Math]::Round($u))"; Write-Clear $t (Get-Middle $t $Small) 56 $Small $Yellow; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 600
    }
    Fill-Down 0 0 64 64 (14, 24, 48) (8, 10, 24); Write-Middle (Limit-Name $name $Small 62) 2 $Small (170, 200, 235)
    if ($Style -eq 'day') {
        Write-Text 'AIR' 2 11 $Small $Gray; Write-Text ([string][int]$q) 17 10 $Mid $ac; Write-Right (Limit-Text $aw $Small 30) 62 11 $Small $ac; Write-Text 'UV' 2 21 $Small $Gray; Write-Text ([string][int][Math]::Round($u)) 17 20 $Mid $uc; Write-Right (Limit-Text $uw $Small 36) 62 21 $Small $uc
        $most = [Math]::Max(3.0, $top); for ($i = 0; $i -lt [Math]::Min(24, $uv.Count); $i++) { $h = [int][Math]::Round(24 * $uv[$i] / $most); if ($h) { $c = (Get-Sun $uv[$i])[1]; Fill-Down (2 + [int]($i * 2.5)) (56 - $h) 2 $h $c (Mix-Color $c (0, 0, 0) 0.5) } }; Fill-Box 0 56 64 1 (60, 70, 104); $x = 2 + [int]((Get-Now).TimeOfDay.TotalHours * 2.5); Fill-Box $x 30 1 26 (255, 255, 255); foreach ($k in 6, 12, 18) { $t = if ($Hours24) { [string]$k } else { "$(if ($k -gt 12) { $k - 12 } else { $k })$(if ($k -lt 12) { 'A' } else { 'P' })" }; Write-Text $t (2 + [int]($k * 2.5) - 3) 58 $Small $Gray }
    } else {
        Draw-Half 32 27 14 ([Math]::Min(1.0, $q / 300)) $ac; $t = [string][int]$q; Write-Text $t (Get-Middle $t $Big) 20 $Big $White; Write-Text 'AIR' 1 21 $Small $Gray; Write-Middle $aw 30 $Small $ac; Draw-Half 32 53 14 ([Math]::Min(1.0, $u / 12)) $uc; $t = [string][int][Math]::Round($u); Write-Text $t (Get-Middle $t $Big) 46 $Big $White; Write-Text 'UV' 1 47 $Small $Gray; $t = $uw; if ($top -ge 2.5 -and $u -lt $top - 0.5) { $t = "MAX $([int][Math]::Round($top)) AT $(if ($Hours24) { $at } else { "$(if ($at -gt 12) { $at - 12 } else { $at })$(if ($at -lt 12) { 'AM' } else { 'PM' })" })" }; Write-Middle $t 57 $Small $uc
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 600
} 'AIR AND SUN' (30, 140, 130) "Can't look up the air right now. Trying again by itself."
