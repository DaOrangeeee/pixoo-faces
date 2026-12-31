# How busy this PC is, for the Pixoo Faces app: processor, memory, graphics and network. Nothing leaves this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
$Style = Get-Setting 'STYLE' 'graphs'       # graphs, dials or bars
Add-Type -AssemblyName Microsoft.VisualBasic
$Rows = @(@('CPU', @(80, 200, 255)), @('RAM', @(190, 120, 255)), @('GPU', @(110, 235, 120)), @('NET', @(255, 180, 70)))
$script:Old = @{}; $script:Seen = @(@(), @(), @(), @()); $Info = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $script:HasGpu = $true

function Get-Busy {
    # percent for the first three, bytes a second for the network. Null when Windows doesn't say
    if ($TestWeb) { $j = Get-Feed "$TestWeb/pc"; return @($j.cpu, $j.ram, $j.gpu, $j.net) }
    $cpu = $null; $gpu = $null; $net = 0.0
    $d = (New-Object Diagnostics.PerformanceCounterCategory 'Processor').ReadCategory()['% Processor Time']['_Total']; $s = $d.Sample; if ($script:Old.Cpu) { $cpu = [Math]::Max(0, [Math]::Min(100, [Diagnostics.CounterSample]::Calculate($script:Old.Cpu, $s))) }; $script:Old.Cpu = $s
    if ($script:HasGpu) { try {
        $all = (New-Object Diagnostics.PerformanceCounterCategory 'GPU Engine').ReadCategory()['Utilization Percentage']; $now = @{}; $sum = @{}
        foreach ($i in $all.Values) { if ($i.InstanceName -match 'engtype_(.+)$') { $kind = $Matches[1]; $now[$i.InstanceName] = $i.Sample; $o = $null; if ($script:Old.Gpu) { $o = $script:Old.Gpu[$i.InstanceName] }; if ($o) { $sum[$kind] += [Diagnostics.CounterSample]::Calculate($o, $i.Sample) } } }
        if ($script:Old.Gpu) { $gpu = 0.0; foreach ($v in $sum.Values) { $gpu = [Math]::Max($gpu, [Math]::Min(100.0, $v)) } }; $script:Old.Gpu = $now } catch { $script:HasGpu = $false } }
    $bytes = 0L; foreach ($n in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) { if ("$($n.OperationalStatus)" -eq 'Up' -and "$($n.NetworkInterfaceType)" -notin 'Loopback', 'Tunnel' -and $n.GetIPProperties().GatewayAddresses.Count) { $q = $n.GetIPStatistics(); $bytes += $q.BytesReceived + $q.BytesSent } }
    $t = [datetime]::UtcNow; if ($script:Old.Net) { $net = [Math]::Max(0.0, ($bytes - $script:Old.Net) / [Math]::Max(0.5, ($t - $script:Old.At).TotalSeconds)) }; $script:Old.Net = $bytes; $script:Old.At = $t
    return @($cpu, (100.0 * (1 - $Info.AvailablePhysicalMemory / $Info.TotalPhysicalMemory)), $gpu, $net)
}
function Format-Speed([double]$b) { $m = $b * 8 / 1000000; if ($m -ge 1000) { return ($m / 1000).ToString('0.0', $Inv) + 'G' }; if ($m -ge 10) { return ([int]$m).ToString($Inv) + 'M' }; if ($m -ge 0.1) { return $m.ToString('0.0', $Inv) + 'M' }; return ([int]($m * 1000)).ToString($Inv) + 'K' }
function Get-Alarm($c, [double]$v) { if ($v -ge 90) { return , @(255, 70, 70) }; return , $c }
function Show-Graphs($now) {
    Clear-Face (6, 8, 16)
    for ($i = 0; $i -lt 4; $i++) {
        $top = $i * 16; $c = $Rows[$i][1]; $v = $now[$i]; $list = @($script:Seen[$i]); $most = 100.0; if ($i -eq 3) { $most = 125000.0; foreach ($n in $list) { $most = [Math]::Max($most, $n) } } elseif ($null -ne $v) { $c = Get-Alarm $c $v }
        $x = 64 - $list.Count; foreach ($n in $list) { $h = [int][Math]::Round(14 * $n / $most); if ($h) { Fill-Box $x ($top + 15 - $h) 1 $h (Mix-Color $c (6, 8, 16) 0.66); Fill-Box $x ($top + 15 - $h) 1 1 $c }; $x++ }
        Fill-Box 0 ($top + 15) 64 1 (30, 36, 58); Write-Clear $Rows[$i][0] 1 ($top + 1) $Small $c; $text = if ($null -eq $v) { '-' } elseif ($i -eq 3) { Format-Speed $v } else { "$([int]$v)%" }; Write-Clear $text (63 - (Get-Width $text $Mid)) ($top + 1) $Mid $White
    }
}
function Show-Dials($now) {
    Clear-Face (6, 8, 16)
    for ($i = 0; $i -lt 4; $i++) {
        $cx = 15.5 + 32 * ($i % 2); $cy = 15.5 + 32 * [Math]::Floor($i / 2); $c = $Rows[$i][1]; $v = $now[$i]; $f = 0.0; if ($i -eq 3) { $most = 125000.0; foreach ($n in $script:Seen[3]) { $most = [Math]::Max($most, $n) }; $f = $v / $most } elseif ($null -ne $v) { $f = $v / 100; $c = Get-Alarm $c $v }
        for ($j = 0; $j -lt 32; $j++) { for ($k = 0; $k -lt 32; $k++) { $dx = $k - 15.5; $dy = $j - 15.5; $r = [Math]::Sqrt($dx * $dx + $dy * $dy); $a = 2.3 - [Math]::Abs($r - 12.4); if ($a -le 0) { continue }; $turn = ([Math]::Atan2($dx, - $dy) / [Math]::PI + 1) / 2; if ($turn -lt 0.12 -or $turn -gt 0.88) { continue }; $on = ($turn - 0.12) / 0.76 -le $f; Set-Dot ([int]($cx - 15.5 + $k)) ([int]($cy - 15.5 + $j)) $(if ($on) { $c } else { 34, 40, 62 }) $a } }
        $text = if ($null -eq $v) { '-' } elseif ($i -eq 3) { Format-Speed $v } else { [string][int]$v }; $font = if ((Get-Width $text $Mid) -le 17) { $Mid } else { $Small }; Write-Text $text ([int]($cx + 0.5 - (Get-Width $text $font) / 2)) ([int]($cy - $(if ($font -eq $Mid) { 4 } else { 3 }))) $font $White; $n = $Rows[$i][0]; Write-Text $n ([int]($cx + 0.5 - (Get-Width $n $Small) / 2)) ([int]($cy + 9)) $Small $c
    }
}
function Show-Bars($now) {
    # four towers of lights, like an old equalizer
    Clear-Face (8, 9, 14); for ($i = 0; $i -lt 4; $i++) {
        $x = 2 + $i * 16; $c = $Rows[$i][1]; $v = $now[$i]; $f = 0.0; if ($i -eq 3) { $most = 125000.0; foreach ($n in $script:Seen[3]) { $most = [Math]::Max($most, $n) }; $f = $v / $most } elseif ($null -ne $v) { $f = $v / 100 }; $on = [int][Math]::Round(14 * $f); $peak = 0.0; foreach ($n in $script:Seen[$i]) { $peak = [Math]::Max($peak, $n) }; $top = [int][Math]::Round(14 * $peak / $(if ($i -eq 3) { $most } else { 100 }))
        for ($k = 0; $k -lt 14; $k++) { $y = 45 - $k * 3; $q = if ($k -ge 12) { 255, 70, 70 } elseif ($k -ge 9) { 255, 200, 70 } else { $c }; Fill-Box $x $y 13 2 $(if ($k -lt $on -or ($top -gt 0 -and $k -eq $top - 1)) { $q } else { 24, 27, 40 }) }
        $n = $Rows[$i][0]; Write-Text $n ($x + [Math]::Floor((14 - (Get-Width $n $Small)) / 2)) 50 $Small $c; $t = if ($null -eq $v) { '-' } elseif ($i -eq 3) { (Format-Speed $v) -replace '\.\d', '' } else { [string][int]$v }; Write-Text $t ($x + [Math]::Floor((14 - (Get-Width $t $Small)) / 2)) 57 $Small $White
    }
}
if (-not $TestWeb) { [void](Get-Busy); Start-Sleep -Milliseconds 700 }
Start-Face {
    $now = Get-Busy; for ($i = 0; $i -lt 4; $i++) { $script:Seen[$i] = @(@($script:Seen[$i]) + $(if ($null -eq $now[$i]) { 0.0 } else { [double]$now[$i] }) | Select-Object -Last 64) }
    if ($Style -eq 'dials') { Show-Dials $now } elseif ($Style -eq 'bars') { Show-Bars $now } else { Show-Graphs $now }; Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 0.2 }; return 2
} 'PC MONITOR' (40, 90, 190) "Windows doesn't say how busy this PC is." 10
