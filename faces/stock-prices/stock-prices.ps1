# Prices of stocks and funds, for the Pixoo Faces app. They come from finnhub.io with your own free key, which the app keeps encrypted on this PC.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\prices.ps1"
$Style = Get-Setting 'STYLE' 'list'; $Key = "$env:FINNHUB_KEY".Trim()
$Names = @((Get-Setting 'SYMBOLS' '') -split '[,;\s]+' | Where-Object { $_ } | ForEach-Object { $_.TrimStart('$').ToUpperInvariant() } | Select-Object -Unique -First 8)
$Feed = 'https://finnhub.io/api/v1/quote'; $Every = 60; if ($TestWeb) { $Feed = "$TestWeb/quote"; $Every = 1 }
if (-not $Key) { Show-SetUp 'STOCKS' (30, 120, 90) 'YOUR FREE KEY'; Wait-ForHelp 'Paste your free Finnhub key under Set up. The guide shows how to get one.' }
if (-not $Names.Count) { Show-SetUp 'STOCKS' (30, 120, 90) 'SYMBOLS'; Wait-ForHelp 'Type stock symbols under Set up, like AAPL, MSFT, SPY.' }
$script:Items = $null; $script:AskAt = [datetime]::MinValue; $script:Lines = @{}
Start-Face {
    if (-not $script:Items -or [datetime]::UtcNow -ge $script:AskAt) {
        $new = @(foreach ($n in $Names) {
            try { $q = $Json.DeserializeObject((Get-Page "${Feed}?symbol=$([Uri]::EscapeDataString($n))" @{ 'X-Finnhub-Token' = $Key })) } catch { if ($script:WebCode -in 401, 403) { throw 'HELP|KEY NOT|ACCEPTED|Finnhub did not accept the key. Copy it again from your finnhub.io page.' }; throw }
            if (-not [double]$q.c) { continue }; if (-not $script:Lines[$n]) { $script:Lines[$n] = @([double]$q.pc, [double]$q.o | Where-Object { $_ }) }; if ($script:Lines[$n][-1] -ne [double]$q.c) { $script:Lines[$n] = @(@($script:Lines[$n]) + [double]$q.c | Select-Object -Last 120) }      # the chart grows while the face runs
            @{ Name = $n; Price = [double]$q.c; Change = $q.dp; Line = $script:Lines[$n] }
        }); if (-not $new.Count) { throw 'HELP|SYMBOLS|NOT FOUND|None of these symbols was found. Try AAPL or SPY.' }
        $script:Items = $new; $script:AskAt = [datetime]::UtcNow.AddSeconds($Every)
    }
    Show-Prices $script:Items
} 'STOCKS' (30, 120, 90) "Can't get the prices right now. Trying again by itself."
