# Is the internet working, and how fast does it answer? For the Pixoo Faces app. It pings 1.1.1.1 and 8.8.8.8, two well-known servers. With "Run in background" on, it pops up when the internet is gone and when it is back.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'graph'; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'       # graph or gauge
$script:Seen = @(); $script:Lost = $null; $script:Fails = 0; $script:Down = $false; $script:Total = 0; $script:Good = 0
function Test-Net {
    # milliseconds, or -1 when nobody answers
    if ($TestWeb) { return [int](Get-Feed "$TestWeb/ping").ms }
    foreach ($ip in '1.1.1.1', '8.8.8.8') { $p = New-Object Net.NetworkInformation.Ping; try { $r = $p.Send($ip, 1500); if ("$($r.Status)" -eq 'Success') { return [int]$r.RoundtripTime } } catch { } finally { $p.Dispose() } }
    foreach ($ip in '1.1.1.1', '8.8.8.8') { $c = New-Object Net.Sockets.TcpClient; $t = [Diagnostics.Stopwatch]::StartNew(); try { if ($c.ConnectAsync($ip, 443).Wait(2000)) { return [int]$t.ElapsedMilliseconds } } catch { } finally { $c.Close() } }; return -1      # some networks block pings
}
function Get-Grade([int]$ms) { if ($ms -lt 0) { return 'OFFLINE', @(255, 70, 70) }; if ($ms -le 30) { return 'GREAT', @(90, 235, 130) }; if ($ms -le 70) { return 'GOOD', @(170, 230, 90) }; if ($ms -le 150) { return 'OKAY', @(255, 200, 70) }; return 'SLOW', @(255, 130, 60) }
function Draw-Wifi($cx, $cy, $c, [int]$bars) { for ($j = -15; $j -le 1; $j++) { for ($k = -16; $k -le 16; $k++) { $r = [Math]::Sqrt($k * $k + $j * $j); if ([Math]::Abs($k) -gt - $j * 1.05 + 1.2) { continue }; $n = 0; foreach ($q in 5.5, 10, 14.5) { $n++; $a = 1.9 - [Math]::Abs($r - $q); if ($a -gt 0) { Set-Dot ($cx + $k) ($cy + $j) $(if ($n -le $bars) { $c } else { 50, 54, 78 }) $a } } } }; Fill-Disc $cx $cy 1.9 $(if ($bars -ge 0) { $c } else { 50, 54, 78 }) }
function Show-Net([int]$ms) {
    $w, $c = Get-Grade $ms; Clear-Face $null; Fill-Down 0 0 64 64 (Mix-Color $c (6, 8, 20) 0.84) (6, 8, 20); $bars = if ($ms -lt 0) { -1 } elseif ($ms -le 50) { 3 } elseif ($ms -le 150) { 2 } else { 1 }
    if ($Style -eq 'gauge') {
        for ($y = 0; $y -lt 42; $y++) { for ($x = 2; $x -lt 62; $x++) { $dx = $x - 31.5; $dy = $y - 34; if ($dy -gt 5) { continue }; $r = [Math]::Sqrt($dx * $dx + $dy * $dy); $a = 3.4 - [Math]::Abs($r - 25); if ($a -le 0) { continue }; $t = [Math]::Max(0.0, [Math]::Min(1.0, ([Math]::Atan2($dx, - $dy) / 1.8 + 1) / 2)); $k = if ($t -lt 0.33) { 90, 235, 130 } elseif ($t -lt 0.66) { 255, 200, 70 } else { 255, 90, 60 }; Set-Dot $x $y $k $a } }
        $f = if ($ms -lt 0) { 1.0 } else { [Math]::Min(1.0, [Math]::Log10(1 + $ms / 4.0) / 2) }; $q = ($f * 2 - 1) * 1.8; Draw-Line 31.5 34 (31.5 + [Math]::Sin($q) * 20) (34 - [Math]::Cos($q) * 20) 2 $White; Fill-Disc 31.5 34 3 $White; $t = if ($ms -lt 0) { '--' } else { "$ms MS" }; Write-Middle $t 44 $Mid $White; Write-Middle $w 55 $Small $c; return
    }
    Draw-Wifi 17 19 $c $bars; if ($ms -lt 0) { Draw-Line 8 6 26 22 2 (255, 70, 70); Draw-Line 26 6 8 22 2 (255, 70, 70); Write-Text 'NO' 37 5 $Mid $White; Write-Text 'NET' 37 14 $Mid $White } else { $t = [string][Math]::Min(999, $ms); $f = if ((Get-Width $t $Big) * 2 -le 26) { 2 } else { 1 }; Write-Text $t 37 $(if ($f -eq 2) { 3 } else { 7 }) $Big $White $f; Write-Text 'MS' 37 19 $Small $Gray }
    Fill-Box 0 27 64 1 (40, 46, 74); Write-Text $w 2 30 $Small $c; $u = if ($script:Total) { [Math]::Floor(1000 * $script:Good / $script:Total) / 10 } else { 100 }; Write-Right "UP $($u.ToString($(if ($u -eq 100) { '0' } else { '0.0' }), $Inv))%" 62 30 $Small $Gray; $most = 60; foreach ($v in $script:Seen) { $most = [Math]::Max($most, $v) }; $x = 64 - $script:Seen.Count; foreach ($v in $script:Seen) { if ($v -lt 0) { Fill-Box $x 38 1 26 (110, 20, 30) } else { $h = [Math]::Max(1, [int][Math]::Round(24 * $v / $most)); $q = (Get-Grade $v)[1]; Fill-Box $x (64 - $h) 1 $h (Mix-Color $q (6, 8, 20) 0.62); Fill-Box $x (64 - $h) 1 1 $q }; $x++ }
}
Start-Face {
    $ms = Test-Net; $script:Total++; if ($ms -ge 0) { $script:Good++ }; $script:Seen = @($script:Seen + $ms | Select-Object -Last 64); $now = Get-Now
    if ($ms -lt 0) { $script:Fails++; if (-not $script:Lost) { $script:Lost = $now }; if ($script:Fails -eq 3) { $script:Down = $true; if ($PopUps) { Clear-Face $null; Fill-Down 0 0 64 64 (190, 30, 40) (60, 6, 20); Draw-Wifi 32 24 $White -1; Draw-Line 20 8 44 28 2.4 $White; Write-Best 'INTERNET' 36 $White; Write-Best 'IS GONE' 47 $Yellow; Send-Alert } } }
    else { if ($script:Down -and $PopUps) { $m = [Math]::Max(1, [int]($now - $script:Lost).TotalMinutes); Clear-Face $null; Fill-Down 0 0 64 64 (20, 150, 90) (4, 44, 40); Draw-Wifi 32 24 $White 3; Write-Best 'INTERNET' 34 $White; Write-Best 'IS BACK' 44 $Yellow; $t = "AFTER $m MIN"; Write-Clear $t (Get-Middle $t $Small) 56 $Small $White; Send-Alert }; $script:Fails = 0; $script:Lost = $null; $script:Down = $false }
    Show-Net $ms; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 0.3 }; if ($script:Lost) { return 5 }; return 10
} 'INTERNET' (30, 130, 90) "Can't check the internet right now."
