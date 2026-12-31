# Official weather warnings for your city, for the Pixoo Faces app. United States only: free from the National Weather Service (weather.gov), no account or key.
# With "Run in background" on, every new warning pops up over any face.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$City = Get-Setting 'CITY' ''; $PopUp = Get-Setting 'POPUPS' 'warnings'       # warnings, all or none
$Ask = 'https://api.weather.gov/alerts/active'; $Every = 180; if ($TestWeb) { $Ask = "$TestWeb/alerts/active"; $Every = 1 }
$Icons = [ordered]@{
    'tornado|hurricane|tropical'              = @('.wwwwwwwww.', '..wwwwwwww.', '...wwwwww..', '....wwwww..', '....wwww...', '.....www...', '.....ww....', '....ww.....', '....w......', '...........')
    'snow|winter|blizzard|ice|freez|frost|cold|chill' = @('.....w.....', '.w...w...w.', '..w..w..w..', '...w.w.w...', '....www....', 'wwwwwwwwwww', '....www....', '...w.w.w...', '..w..w..w..', '.w...w...w.', '.....w.....')
    'flood|surf|tsunami|coast|marine|rip'     = @('...........', '....www....', '..wwwwwww..', '.wwwwwwwww.', '...w...w...', '...wwwww...', '...........', 'ww..www..ww', '..ww...ww..', 'ww..www..ww', '..ww...ww..')
    'wind|gale|dust'                          = @('......ww...', '........w..', 'wwwwwwww...', '...........', 'wwwwwwwwww.', '..........w', '........ww.', 'wwwwww.....', '......w....', '....ww.....')
    'heat|fire|red flag|air quality|smoke'    = @('.....w.....', '....ww.....', '....www....', '..w.wwww...', '..wwwwwww..', '.wwwwwwwww.', '.wwww.wwww.', '.www...www.', '..ww...ww..', '...wwwww...')
    'thunder|storm'                           = @('......www..', '.....www...', '....www....', '...www.....', '..wwwwwww..', '.....www...', '....www....', '...www.....', '..ww.......', '.w.........')
    '.'                                       = @('.....w.....', '....www....', '....w.w....', '...ww.ww...', '...ww.ww...', '..www.www..', '..wwwwwww..', '.wwww.wwww.', '.wwwwwwwww.', 'wwwwwwwwwww')
}
function Get-Level([string]$name) { if ($name -match 'Warning|Emergency') { return 3 }; if ($name -match 'Watch') { return 2 }; return 1 }
$Colors = @{ 3 = @((230, 40, 50), (90, 8, 24)); 2 = @((240, 130, 20), (110, 40, 8)); 1 = @((206, 160, 20), (84, 56, 6)) }
function Show-Warning($a, [int]$page, [int]$pages) {
    $c = $Colors[$a.Level]; Clear-Face $null; Fill-Down 0 0 64 64 $c[0] $c[1]; $icon = $Icons[@($Icons.Keys | Where-Object { $a.Name -match $_ })[0]]; Fill-Disc 32 13 12.5 (0, 0, 0) 0.22; Draw-Art $icon (32 - [Math]::Floor($icon[0].Length)) (13 - $icon.Count) @{ w = $White } 2
    $t = Get-Plain $a.Name; $f = if ((Split-Lines $t $Mid 62 9).Count -le 2) { $Mid } else { $Small }; $step = if ($f -eq $Mid) { 9 } else { 7 }; $lines = Split-Lines $t $f 62 3; $y = 41 - [Math]::Floor($lines.Count * $step / 2); foreach ($l in $lines) { Write-Clear $l (Get-Middle $l $f) $y $f $White 1 $c[1]; $y += $step }
    if ($a.Until) { $l = $a.Until.ToLocalTime(); $now = Get-Now; $w = if ($l.Date -eq $now.Date) { "UNTIL $(Format-Time $l $true)" } else { "UNTIL $($l.ToString('ddd', $Inv).ToUpperInvariant()) $(Format-Time $l $false)" }; Write-Clear $w (Get-Middle $w $Small) 55 $Small $Yellow 1 $c[1] }
    if ($pages -gt 1 -and $pages -le 10) { $x = 32 - $pages * 2 + 1; for ($i = 0; $i -lt $pages; $i++) { Fill-Box ($x + $i * 4) 62 2 1 $(if ($i -eq $page) { $White } else { $c[0] }) } }
}
function Show-Clear([string]$name) {
    Clear-Face $null; Fill-Down 0 0 64 64 (14, 84, 74) (6, 24, 40); Write-Best $name 3 $White; $s = (70, 220, 130); Draw-Art ('.sssssssss.', 'sssssssssss', 'ssssssssgss', 'sssssssgwgs', 'ssgsssgwgss', 'sgwgsgwgsss', 'ssgwgwgssss', '.ssgwgsss..', '..ssgsss...', '...sssss...', '....sss....', '.....s.....') 21 15 @{ s = (40, 160, 100); g = (40, 160, 100); w = $White } 2; Write-Middle 'NO WEATHER' 45 $Small $s; Write-Middle 'WARNINGS' 53 $Small $s
}
if (-not $City) { Show-SetUp 'WARNINGS' (200, 50, 50) 'YOUR CITY'; Wait-ForHelp 'Type your city in the United States under Set up.' }
$script:Place = $null; $script:List = $null; $script:AskAt = [datetime]::MinValue; $script:Page = -1; $script:Told = @{}
Start-Face {
    if (-not $script:Place) { $script:Place = Find-Place $City; if (-not $script:Place) { throw "HELP|CITY|NOT FOUND|No city named '$City' was found. Add the state, like Portland, Maine." }; if ([string]$script:Place.country_code -notin 'US', 'PR', 'GU', 'VI', 'AS', 'MP') { throw "HELP|ONLY IN|THE U.S.|These warnings exist only for the United States, and '$($script:Place.name)' is not there. Add the state, like Portland, Maine." } }
    if ([datetime]::UtcNow -ge $script:AskAt) {
        $spot = '{0},{1}' -f ([Math]::Round([double]$script:Place.latitude, 3)).ToString($Inv), ([Math]::Round([double]$script:Place.longitude, 3)).ToString($Inv); $j = Get-Feed "${Ask}?point=$spot"; $seen = @{}
        $script:List = @(foreach ($f in $j.features) { $p = $f.properties; if (-not $p -or $p.status -ne 'Actual' -or $p.messageType -eq 'Cancel') { continue }; $u = if ($p.ends) { $p.ends } else { $p.expires }; $u = if ($u) { Read-Utc ([string]$u) } else { $null }; if ($u -and $u -lt (Get-UtcNow)) { continue }; $k = [string]$p.event; if ($seen[$k]) { continue }; $seen[$k] = $true; @{ Name = $k; Until = $u; Level = (Get-Level $k); Key = "$k|$($p.sent)|$($p.onset)" } }) | Sort-Object { - $_.Level }
        $script:List = @($script:List | Where-Object { $_ }); $script:AskAt = [datetime]::UtcNow.AddSeconds($Every)
        foreach ($a in $script:List) { $k = "$($a.Name)|$($a.Until)"; if (-not $script:Told[$k]) { $script:Told[$k] = $true; if ($PopUp -eq 'all' -or ($PopUp -eq 'warnings' -and $a.Level -eq 3)) { Show-Warning $a 0 1; Send-Alert } } }
    }
    $n = $script:List.Count; if (-not $n) { Show-Clear ([string]$script:Place.name) } else { $script:Page = ($script:Page + 1) % $n; Show-Warning $script:List[$script:Page] $script:Page $n }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; if ($n -gt 1) { return 6 }; return 60
} 'WARNINGS' (200, 50, 50) "Can't reach the National Weather Service right now. Trying again by itself."
