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
