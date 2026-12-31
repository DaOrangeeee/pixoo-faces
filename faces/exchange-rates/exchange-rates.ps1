# Exchange rates with the last month as a chart, for the Pixoo Faces app. Free from frankfurter.dev, with the rates of the European Central Bank. No account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
. "$PSScriptRoot\..\_shared\more.ps1"
. "$PSScriptRoot\..\_shared\prices.ps1"
$Style = Get-Setting 'STYLE' 'list'; $Base = Get-Setting 'MONEY' 'USD'; $Others = @(1..4 | ForEach-Object { Get-Setting "TO$_" $(('EUR', 'GBP', 'JPY', 'none')[$_ - 1]) } | Where-Object { $_ -ne 'none' -and $_ -ne $Base } | Select-Object -Unique); if (-not $Others.Count) { $Others = @($(if ($Base -eq 'EUR') { 'USD' } else { 'EUR' })) }
$Feed = 'https://api.frankfurter.dev/v1'; if ($TestWeb) { $Feed = "$TestWeb/v1" }; $script:Items = $null; $script:AskAt = [datetime]::MinValue
Start-Face {
    if (-not $script:Items -or [datetime]::UtcNow -ge $script:AskAt) {
        try { $j = Get-Feed "$Feed/$((Get-UtcNow).AddDays(-31).ToString('yyyy-MM-dd', $Inv))..$((Get-UtcNow).ToString('yyyy-MM-dd', $Inv))?base=$Base&symbols=$($Others -join ',')"; $days = @($j.rates.Keys | Sort-Object); $script:Items = @(foreach ($o in $Others) { $l = @($days | ForEach-Object { [double]$j.rates[$_][$o] } | Where-Object { $_ }); if (-not $l.Count) { continue }; @{ Name = $o; Price = $l[-1]; Change = $(if ($l.Count -gt 1) { ($l[-1] / $l[-2] - 1) * 100 }); Line = $l } }); if (-not $script:Items.Count) { throw 'no rates' }; $script:AskAt = [datetime]::UtcNow.AddSeconds($(if ($TestWeb) { 2 } else { 3600 })) }
        catch { if (-not $script:Items) { throw }; $script:AskAt = [datetime]::UtcNow.AddSeconds(300) }
    }
    Show-Prices $script:Items
} 'MONEY' (30, 120, 90) "Can't get the exchange rates right now. Trying again by itself."
