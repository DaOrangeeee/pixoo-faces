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
