# The subscribers of a YouTube channel, for the Pixoo Faces app. It uses Google's official service with your own free key. YouTube itself rounds large numbers.
# With "Run in background" on, it pops up when the channel reaches a milestone.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'goal'; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'; $Key = "$env:YOUTUBE_KEY".Trim(); $Typed = Get-Setting 'CHANNEL' ''       # goal, award or counter
$YouRed = 230, 30, 40; $Feed = 'https://www.googleapis.com/youtube/v3/channels'; $Every = 300; if ($TestWeb) { $Feed = "$TestWeb/channels"; $Every = 1 }
if (-not $Key) { Show-SetUp 'SUBSCRIBERS' $YouRed 'YOUR FREE KEY'; Wait-ForHelp 'Paste your free Google key under Set up. The guide shows how to get one.' }
if (-not $Typed) { Show-SetUp 'SUBSCRIBERS' $YouRed 'A CHANNEL'; Wait-ForHelp 'Type a YouTube channel under Set up, like @name.' }
$Ask = if ($Typed -match '(UC[\w-]{22})') { "id=$($Matches[1])" } elseif ($Typed -match '@([\w.\-\u00C0-\uFFFF]+)') { 'forHandle=' + [Uri]::EscapeDataString("@$($Matches[1])") } else { 'forHandle=' + [Uri]::EscapeDataString('@' + ($Typed -replace '\s', '')) }
function Get-Goal([long]$n) { $p = 10L; while ($true) { foreach ($m in 1, 2, 5) { if ($p * $m -gt $n) { return $p * $m } }; $p *= 10 } }
function Get-Before([long]$goal) { $s = [string]$goal; if ($s[0] -eq '1') { return $goal / 2 }; if ($s[0] -eq '2') { return $goal / 2 }; return $goal / 5 * 2 }
function Format-Short([long]$n) { if ($n -ge 1000000) { return ([Math]::Floor($n / 10000) / 100).ToString('0.##', $Inv) + 'M' }; if ($n -ge 10000) { return ([Math]::Floor($n / 100) / 10).ToString('0.#', $Inv) + 'K' }; return $n.ToString('#,0', $Inv) }
function Draw-Play($x, $y, [int]$s, $c) { Fill-Round $x $y (15 * $s) (10 * $s) $c; Draw-Art ('w....', 'www..', 'wwwww', 'www..', 'w....') ($x + 6 * $s) ($y + [int](2.5 * $s)) @{ w = $White } $s }
function Write-Count([string]$t, $y, $c) { $f, $s = if ((Test-Letters $t $Big) -and ((Get-Width $t $Big) + 1) * 2 -2 -le 62) { $Big, 2 } elseif (((Get-Width $t $Mid) + 1) * 2 - 2 -le 62) { $Mid, 2 } elseif ((Test-Letters $t $Big) -and (Get-Width $t $Big) -le 62) { $Big, 1 } else { $Mid, 1 }; Write-Clear $t (Get-Middle $t $f $s) $(if ($s -eq 2) { $y } else { $y + 4 }) $f $c $s }
$Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'subscribers.txt'; $script:Goal = 0L; try { $k = (Get-Content $Memory -ErrorAction Stop) -split '\|'; if ($k[0] -eq $Ask) { $script:Goal = [long]$k[1] } } catch { }
$script:N = $null; $script:Name = ''; $script:Views = 0L; $script:AskAt = [datetime]::MinValue; $script:Beat = 0
function Show-Award([string]$name, [long]$n, [bool]$new) {
    # a framed award: silver, gold or diamond, like the real ones
    $c, $d = if ($n -ge 10000000) { @(190, 240, 255), @(70, 130, 190) } elseif ($n -ge 1000000) { @(255, 220, 110), @(170, 110, 20) } elseif ($n -ge 100000) { @(226, 232, 244), @(110, 120, 146) } else { @(236, 170, 120), @(130, 70, 40) }
    Clear-Face $null; Fill-Down 0 0 64 64 (44, 30, 34) (18, 12, 18); Fill-Box 5 2 54 45 (24, 20, 26); Fill-Box 7 4 50 41 (62, 56, 66); Fill-Down 17 10 30 20 $c $d; Fill-Round 17 10 30 1 $c; foreach ($p in (17, 10), (46, 10), (17, 29), (46, 29)) { Fill-Box $p[0] $p[1] 1 1 (62, 56, 66) }; for ($k = 0; $k -lt 11; $k++) { $w = 11 - [Math]::Abs(5 - $k) * 2; Fill-Box 28 (15 + $k) $w 1 (Mix-Color $d (0, 0, 0) 0.35) }; Draw-Line 20 28 32 11 1.2 (Mix-Color $c (255, 255, 255) 0.7); Fill-Box 12 34 40 8 $d; $t = Limit-Text (Get-Plain $name) $Small 38; Write-Text $t (Get-Middle $t $Small) 36 $Small $(if ((Get-Light $d) -gt 120) { 20, 20, 30 } else { $White }); $t = Format-Short $n; if ($new) { $t = "$t!" }; Write-Clear $t (Get-Middle $t $Mid) 49 $Mid $c; Write-Middle $(if ($new) { 'CONGRATULATIONS' } else { 'SUBSCRIBERS' }) 58 $Small $Gray
}
Start-Face {
    if ($null -eq $script:N -or [datetime]::UtcNow -ge $script:AskAt) {
        try { $j = $Json.DeserializeObject((Get-Page "${Feed}?part=snippet,statistics&$Ask" @{ 'X-Goog-Api-Key' = $Key })) } catch { if ($script:WebCode -in 400, 401, 403 -and $null -eq $script:N) { throw 'HELP|KEY NOT|ACCEPTED|Google did not accept the key, or its free amount for today is used up. The guide shows how to make one.' }; if ($null -eq $script:N) { throw }; $j = $null }
        if ($j) { $i = @($j.items | Where-Object { $_ })[0]; if (-not $i) { throw "HELP|CHANNEL|NOT FOUND|No YouTube channel '$Typed' was found. Type it like @name." }; if ($i.statistics.hiddenSubscriberCount -eq $true) { throw 'HELP|NUMBER|IS HIDDEN|This channel hides its number of subscribers.' }; $script:N = [long]$i.statistics.subscriberCount; $script:Name = [string]$i.snippet.title; $script:Views = [long]$i.statistics.viewCount
            if ($script:Goal -and $script:N -ge $script:Goal -and $PopUps) { Show-Award $script:Name $script:N $true; Send-Alert }; $goal = Get-Goal $script:N; if ($goal -ne $script:Goal) { $script:Goal = $goal; try { Set-Content $Memory "$Ask|$goal" } catch { } } }
        $script:AskAt = [datetime]::UtcNow.AddSeconds($Every)
    }
    $n = $script:N; $script:Beat++; $goal = $script:Goal
    if ($Style -eq 'award') { Show-Award $script:Name $n $false }
    elseif ($Style -eq 'counter') {
        # a counter like in an old car, one drum for each digit
        Clear-Face (26, 20, 24); Draw-Play 3 4 1 $YouRed; $t = Limit-Name (Get-Plain $script:Name) $Small 41; Write-Text $t 21 7 $Small $White; $d = [string]$n; $w = [Math]::Min(12, [Math]::Floor(62 / $d.Length)); $x = [int][Math]::Floor((64 - $w * $d.Length) / 2); Fill-Box ($x - 1) 19 ($w * $d.Length + 1) 24 (10, 8, 10)
        foreach ($q in $d.ToCharArray()) { Fill-Down $x 20 ($w - 1) 11 (70, 70, 80) (244, 244, 248); Fill-Down $x 31 ($w - 1) 11 (244, 244, 248) (70, 70, 80); $s = if ($w -ge 11) { 2 } else { 1 }; $f = if ($w -ge 11) { $Mid } elseif ($w -ge 7) { $Big } elseif ($w -ge 5) { $Mid } else { $Small }; $q = [string]$q; Write-Text $q ($x + [Math]::Floor(($w - 1 - ((Get-Width $q $f) + 1) * $s + $s) / 2)) (31 - [Math]::Floor($(if ($f -eq $Small) { 5 } else { 7 }) * $s / 2)) $f (24, 22, 30) $s; $x += $w }
        Write-Middle 'SUBSCRIBERS' 47 $Small $White; Write-Middle "$(Format-Short $script:Views) VIEWS" 56 $Small $Gray
    } else {
        Clear-Face $null; Fill-Down 0 0 64 64 (60, 10, 24) (16, 8, 18); Draw-Play 2 3 1 $YouRed; Write-Text (Limit-Name (Get-Plain $script:Name) $Small 43) 20 6 $Small $White; Write-Count (Format-Short $n) 18 $White; Write-Middle 'SUBSCRIBERS' 36 $Small $Gray
        $low = Get-Before $goal; $f = [Math]::Max(0.0, [Math]::Min(1.0, ($n - $low) / ($goal - $low))); Fill-Round 3 47 58 6 (50, 26, 36); $w = [int][Math]::Round(56 * $f); if ($w) { Fill-Down 4 48 $w 4 (255, 110, 100) $YouRed }; Write-Text 'NEXT' 3 56 $Small $Gray; Write-Right (Format-Short $goal) 60 56 $Small $Yellow
    }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 60
} 'SUBSCRIBERS' $YouRed "Can't ask YouTube right now. Trying again by itself."
