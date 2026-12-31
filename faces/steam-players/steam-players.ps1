# How many people play a Steam game right now, for the Pixoo Faces app. Steam's public numbers, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\prices.ps1"
. "$PSScriptRoot\..\_shared\pictures.ps1"
$Style = Get-Setting 'STYLE' 'cover'; $Typed = Get-Setting 'GAME' ''; $Dark = 30, 60, 100       # cover or chart
if (-not $Typed) { Show-SetUp 'STEAM' $Dark 'A GAME'; Wait-ForHelp 'Type the name of a Steam game under Set up.' }
$Store = 'https://store.steampowered.com/api/storesearch/'; $Count = 'https://api.steampowered.com/ISteamUserStats/GetNumberOfCurrentPlayers/v1/'; if ($TestWeb) { $Store = "$TestWeb/search"; $Count = "$TestWeb/count" }
$script:Game = $null; $script:Seen = @(); $Memory = Join-Path (Split-Path $env:FACE_OUTPUT) 'steam.txt'
function Format-Players([long]$n) { if ($n -ge 1000000) { return ([Math]::Floor($n / 10000) / 100).ToString('0.00', $Inv) + 'M' }; return $n.ToString('#,0', $Inv) }
Start-Face {
    if (-not $script:Game) {
        $id = if ($Typed -match '(?:app/)?(\d{2,8})$' -and $Typed -notmatch '\s') { $Matches[1] } else { '' }; $s = Get-Feed "${Store}?term=$([Uri]::EscapeDataString($(if ($id) { $id } else { $Typed })))&l=english&cc=US"; $g = @($s.items | Where-Object { $_ })[0]; if (-not $g -and -not $id) { throw "HELP|GAME|NOT FOUND|Steam has no game named '$Typed'. Try its full name, or paste the link from the store." }
        if ($id) { $script:Game = @{ Id = $id; Name = $(if ($g -and [string]$g.id -eq $id) { [string]$g.name } else { "Game $id" }); Pic = $(if ($g -and [string]$g.id -eq $id) { [string]$g.tiny_image } else { '' }) } } else { $script:Game = @{ Id = [string]$g.id; Name = [string]$g.name; Pic = [string]$g.tiny_image } }
        try { $l = @(Get-Content $Memory -ErrorAction Stop); if ($l[0] -eq $script:Game.Id) { $script:Seen = @($l[1].Split(' ') | ForEach-Object { [double]$_ }) } } catch { }
    }
    $n = [long](Get-Feed "${Count}?appid=$($script:Game.Id)").response.player_count; $script:Seen = @($script:Seen + [double]$n | Select-Object -Last 120); try { Set-Content $Memory @($script:Game.Id, ($script:Seen -join ' ')) } catch { }
    $name = Get-Plain $script:Game.Name; $t = Format-Players $n; $art = Get-Shot $script:Game.Pic '[\w.-]+\.(steamstatic\.com|akamaihd\.net)'; $peak = 0.0; foreach ($v in $script:Seen) { $peak = [Math]::Max($peak, $v) }; Clear-Face $null
    if ($Style -eq 'chart') { Fill-Down 0 0 64 64 (24, 46, 76) (10, 16, 30); $q = Limit-Name $name $Small 60; Write-Clear $q (Get-Middle $q $Small) 2 $Small (150, 205, 255); $s = if (((Get-Width $t $Mid) + 1) * 2 - 2 -le 60) { 2 } else { 1 }; Write-Clear $t (Get-Middle $t $Mid $s) $(if ($s -eq 2) { 10 } else { 13 }) $Mid $White $s; Write-Middle 'PLAYING NOW' 27 $Small $Lime; if ($script:Seen.Count -gt 1) { Draw-Chart $script:Seen 0 36 64 20 (100, 200, 255) 0.5 } else { Fill-Box 0 50 64 1 (60, 100, 140) }; Write-Middle "PEAK $(Format-Players ([long]$peak))" 58 $Small $Gray }
    else { Fill-Down 0 0 64 64 (24, 46, 76) (10, 16, 30); if ($art) { Draw-Picture $art 0 0 64 24; Fill-Box 0 24 64 1 (100, 170, 230) } else { $y = 5; foreach ($w in (Split-Lines $name $Mid 60 2)) { Write-Clear $w (Get-Middle $w $Mid) $y $Mid $White; $y += 9 } }; $s = if (((Get-Width $t $Mid) + 1) * 2 - 2 -le 60) { 2 } else { 1 }; Write-Clear $t (Get-Middle $t $Mid $s) $(if ($s -eq 2) { 30 } else { 33 }) $Mid $White $s; Write-Middle 'PLAYING NOW' 48 $Small $Lime; $q = if ($art) { Limit-Name $name $Small 62 } else { "PEAK $(Format-Players ([long]$peak))" }; Write-Middle $q 57 $Small (150, 205, 255) }
    Save-Face $env:FACE_OUTPUT; if ($TestWeb) { return 1 }; return 300
} 'STEAM' $Dark "Can't ask Steam right now. Trying again by itself."
