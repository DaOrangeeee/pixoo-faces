# The weather for the Pixoo Faces app: now, today and the next three days.
# Free data from open-meteo.com, no account or key. Checks every 15 minutes.
. "$PSScriptRoot\..\_shared\base.ps1"

# ---------------- SETTINGS, chosen in the app ----------------
$City = Get-Setting 'CITY' ''
$Units = if ((Get-Setting 'UNITS' 'f') -eq 'c') { 'celsius' } else { 'fahrenheit' }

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
    return Get-Feed "${WeatherUrl}?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&temperature_unit=$Units&timezone=auto&forecast_days=4"
}

# ---------------- THE PICTURE ----------------
$Warm = 255, 170, 80; $Cool = 120, 190, 255
function Format-Degrees($v) { return [string][int][Math]::Round([double]$v, [MidpointRounding]::AwayFromZero) }
function Show-Weather([string]$name, $w) {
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
