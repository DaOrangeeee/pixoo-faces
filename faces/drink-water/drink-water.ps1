# Reminds you to drink water through the day, for the Pixoo Faces app. Nothing leaves this PC. With "Run in background" on, it pops up at every glass.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\buttons.ps1"
$Style = Get-Setting 'STYLE' 'glass'; $Many = Get-Number 'GLASSES' 8 2 16; $From = Get-Number 'FROM' 8 0 22; $To = Get-Number 'TO' 21 1 24; if ($To -le $From) { $To = [Math]::Min(24, $From + 12) }; $PopUps = (Get-Setting 'POPUPS' '1') -eq '1'      # glass or drops
$Water = 70, 170, 255
$Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'water.txt'; $script:Drank = -1; $script:Day = ''; try { $l = ([string](Get-Content $Memory -ErrorAction Stop)).Split(' '); $script:Day = $l[0]; $script:Drank = [int]$l[1] } catch { }
function Get-Count([datetime]$n) { if ($script:Drank -lt 0) { return Get-Glass $n }; if ($script:Day -ne $n.ToString('yyyy-MM-dd', $Inv)) { return 0 }; return $script:Drank }      # the real number once somebody used the buttons, else the plan
function Get-Glass([datetime]$n) { $h = $n.TimeOfDay.TotalHours; if ($h -lt $From) { return 0 }; return [Math]::Min($Many, [int][Math]::Floor(($h - $From) / (($To - $From) / $Many)) + 1) }
function Get-NextTime([datetime]$n) { $g = [Math]::Max((Get-Glass $n), (Get-Count $n)); if ($g -ge $Many) { return $null }; return $n.Date.AddHours($From + $g * ($To - $From) / $Many) }
function Draw-Glass([double]$f, [int]$beat, $ox) {
    Draw-Line ($ox - 14.5) 12 ($ox - 11.5) 54 1.3 (210, 230, 255); Draw-Line ($ox + 14.5) 12 ($ox + 11.5) 54 1.3 (210, 230, 255); Fill-Box ([int]($ox - 11)) 54 23 2 (210, 230, 255); $top = 53 - 38 * $f
    if ($f -gt 0) { for ($y = [int][Math]::Ceiling($top); $y -lt 54; $y++) { $w = 13.4 - ($y - 12) * 0.08; Fill-Box ([int][Math]::Round($ox - $w)) $y ([int](2 * $w)) 1 (Mix-Color (120, 210, 255) (24, 96, 220) ([Math]::Max(0.0, [Math]::Min(1.0, ($y - $top) / 38)))) }; for ($x = [int]($ox - 12); $x -le $ox + 12; $x++) { $h = [int][Math]::Round($top - 1 + 1.1 * [Math]::Sin(($x + $beat * 2.2) * 2 * [Math]::PI / 13.2)); Fill-Box $x $h 1 ([Math]::Max(1, [int]$top - $h + 1)) (120, 210, 255); Fill-Box $x $h 1 1 (220, 245, 255) }; foreach ($b in @(-6, 0), @(3, 5), @(8, 9)) { $y = 52 - (($beat * 38 / 12 + $b[1] * 4) % 38); if ($y -gt $top + 2) { Set-Dot ([int]($ox + $b[0])) ([int]$y) (230, 248, 255) 0.9 } } }; Draw-Line ($ox - 10) 18 ($ox - 8.4) 40 1 (255, 255, 255)
}
function Show-Water([datetime]$n, [int]$beat, [bool]$due) {
    $g = if ($due) { Get-Glass $n } else { Get-Count $n }; $next = Get-NextTime $n; $ended = $g -ge $Many; Clear-Face $null; if ($due) { Fill-Down 0 0 64 64 (30, 110, 220) (8, 30, 90) } else { Fill-Down 0 0 64 64 (12, 26, 60) (6, 12, 32) }
    if ($due) { Draw-Glass 0.92 $beat 18; Write-Clear 'TIME' 37 12 $Mid $White; Write-Clear 'TO' 37 22 $Mid $White; Write-Clear 'DRINK' 36 32 $Mid $White; Write-Clear "$g OF $Many" 36 45 $Small $Yellow; return }
    if ($Style -eq 'drops') {
        Write-Middle 'WATER' 3 $Small (150, 210, 255); $cols = if ($Many -le 8) { 4 } else { [int][Math]::Ceiling($Many / 2) }; $wide = [Math]::Floor(62 / $cols); for ($i = 0; $i -lt $Many; $i++) { $x = 1 + ($i % $cols) * $wide + [Math]::Floor(($wide - 7) / 2); $y = 12 + [Math]::Floor($i / $cols) * 16; $c = if ($i -lt $g) { $Water } else { 34, 44, 78 }; Draw-Art ('...c...', '...c...', '..ccc..', '..ccc..', '.ccccc.', '.ccccc.', 'ccccccc', 'cwccccc', 'cwccccc', '.cwccc.', '..ccc..') $x $y @{ c = $c; w = (Mix-Color $c (255, 255, 255) 0.6) } }; Write-Middle "$g OF $Many" 46 $Small $White
    } else { Draw-Glass ([Math]::Min(1.0, $g / $Many)) $beat 18; Write-Text ([string]$g) 38 12 $Big $White 2; $x = 38 + ((Get-Width ([string]$g) $Big) + 1) * 2; if ($x -lt 52) { Write-Text "/$Many" $x 20 $Small $Gray } else { Write-Text "OF $Many" 38 29 $Small $Gray }; Write-Text 'NEXT' 38 38 $Small (150, 210, 255); if ($next) { Write-Text (Format-Time $next $false) 38 46 $Small $White } elseif ($ended) { Write-Text 'DONE' 38 46 $Small $Lime } else { Write-Text 'NOW' 38 46 $Small $Yellow } }
    if ($Style -eq 'drops') { $t = if ($next) { "NEXT $(Format-Time $next $false)" } elseif ($ended) { 'ALL DONE' } else { 'DRINK UP' }; Write-Middle $t 55 $Small $(if ($next) { 150, 210, 255 } elseif ($ended) { $Lime } else { $Yellow }) }
}
$script:Last = Get-Now; $script:Quick = $true
Start-Live {
    $n = Get-Now; $g = Get-Glass $n; if ($PopUps -and $n.Date -eq $script:Last.Date -and $g -gt (Get-Glass $script:Last) -and $n.Hour -lt $To -and ($script:Drank -lt 0 -or (Get-Count $n) -lt $g)) { Show-Water $n 3 $true; Send-Alert }; $script:Last = $n
    Show-Water $n 0 $false; if ($Style -eq 'drops') { Save-Face $env:FACE_OUTPUT } else { $all = @(); foreach ($k in 0..11) { Show-Water $n $k $false; if ($k -eq 0 -and $script:Quick) { $script:Quick = $false; Save-Face $env:FACE_OUTPUT }; $all += , $script:Px.Clone() }; Save-Loop $all 130 }
    $next = Get-NextTime $n; if (-not $next) { $next = $n.Date.AddDays(1) }; if ($TestWeb) { return 1 }; return [Math]::Max(2, [Math]::Min(1800, ($next - $n).TotalSeconds + 0.5))
} {
    param($b) $script:Quick = $true; $n = Get-Now; $was = Get-Count $n; $now = [Math]::Max(0, [Math]::Min(40, $was + $(if ($b -eq 'DRANK') { 1 } else { -1 }))); $script:Drank = $now; $script:Day = $n.ToString('yyyy-MM-dd', $Inv); try { Set-Content $Memory "$($script:Day) $now" } catch { }
} 'WATER' (30, 100, 210) "Can't draw the glass right now."
