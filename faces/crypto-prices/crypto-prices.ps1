# Prices of crypto coins with the last 24 hours, for the Pixoo Faces app. Free from Coinbase's public feed, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\prices.ps1"
$Style = Get-Setting 'STYLE' 'list'        # list, big or tiles
$Money = Get-Setting 'MONEY' 'USD'; $Coins = @(1..4 | ForEach-Object { Get-Setting "COIN$_" $(if ($_ -eq 1) { 'BTC' } elseif ($_ -eq 2) { 'ETH' } elseif ($_ -eq 3) { 'SOL' } else { 'none' }) } | Where-Object { $_ -ne 'none' } | Select-Object -Unique)
$Feed = 'https://api.exchange.coinbase.com/products'; $Every = 60; if ($TestWeb) { $Feed = "$TestWeb/products"; $Every = 2 }
$script:Items = $null; $script:AskAt = [datetime]::MinValue; if (-not $Coins.Count) { $Coins = @('BTC') }
Start-Face {
    if (-not $script:Items -or [datetime]::UtcNow -ge $script:AskAt) {
        $new = @(foreach ($c in $Coins) {
            try { $s = Get-Feed "$Feed/$c-$Money/stats"; $line = @(Get-Feed "$Feed/$c-$Money/candles?granularity=3600" | Select-Object -First 25 | ForEach-Object { [double]$_[4] }); [array]::Reverse($line); $last = [double]::Parse([string]$s.last, $Inv); $open = [double]::Parse([string]$s.open, $Inv); @{ Name = $c; Price = $last; Change = $(if ($open) { ($last - $open) / $open * 100 }); Line = @($line) + $last } }
            catch { if ($script:WebCode -ne 404) { throw } }
        }); if (-not $new.Count) { throw "HELP|NO PRICE|IN $Money|Coinbase has no price for these coins in $Money. Choose another currency under Set up." }
        $script:Items = $new; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every)
    }
    Show-Prices $script:Items
} 'CRYPTO' (230, 140, 20) "Can't get the prices right now. Trying again by itself."
