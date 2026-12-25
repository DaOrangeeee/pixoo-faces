# Puts complete face folders together: each script gets the shared code it asks for, so a face still works when copied alone.
#   powershell -ExecutionPolicy Bypass -File tools\build-faces.ps1 -To build\faces-out
#   powershell -ExecutionPolicy Bypass -File tools\build-faces.ps1 -UpdateTeams      (gets the newest team lists into faces\, then stops)
param([string]$To = '', [switch]$UpdateTeams)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$Faces = Join-Path (Split-Path $PSScriptRoot) 'faces'; $Plain = New-Object Text.UTF8Encoding $false
$All = 'discord', 'twitch', 'youtube', 'nfl', 'college-football', 'college-basketball', 'womens-college-basketball', 'nba', 'mlb', 'nhl', 'clock', 'weather', 'minecraft-server'

if ($UpdateTeams) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Add-Type -AssemblyName System.Web.Extensions; $json = New-Object Web.Script.Serialization.JavaScriptSerializer; $json.MaxJsonLength = [int]::MaxValue
    foreach ($f in $All) {
        $script = Get-Content -Raw (Join-Path $Faces "$f\$f.ps1"); if ($script -notmatch "(?m)^\`$Sport = '([^']+)'") { continue }
        $web = New-Object Net.WebClient; $web.Encoding = [Text.Encoding]::UTF8
        $teams = @($json.DeserializeObject($web.DownloadString("https://site.api.espn.com/apis/site/v2/sports/$($Matches[1])/teams?limit=1000")).sports[0].leagues[0].teams | ForEach-Object { $_.team } | Where-Object { $_.id -and $_.displayName } | Sort-Object { $_.displayName })
        if ($teams.Count -lt 25) { throw "Only $($teams.Count) teams came back for $f. Nothing was changed for it." }
        # one team a line, so changes are easy to read
        $rows = @('  { "value": "all", "label": "All games" }') + @($teams | ForEach-Object { "  { ""value"": $($json.Serialize([string]$_.id)), ""label"": $($json.Serialize([string]$_.displayName).Replace('\u0027', "'").Replace('\u0026', '&')) }" })
        [IO.File]::WriteAllText((Join-Path $Faces "$f\teams.json"), "[`n" + ($rows -join ",`n") + "`n]`n", $Plain)
        $rows = @($teams | Where-Object { $_.color } | ForEach-Object { "  ""$($_.id)"": ""$(("$($_.color) $($_.alternateColor)").Trim())""" })
        [IO.File]::WriteAllText((Join-Path $Faces "$f\colors.json"), "{`n" + ($rows -join ",`n") + "`n}`n", $Plain)
        Write-Output "$f`: $($teams.Count) teams"
    }
    return
}

if (-not $To) { throw 'Say where the finished faces go, like -To build\faces-out' }
$To = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($To)
foreach ($f in $All) {
    $from = Join-Path $Faces $f; $out = Join-Path $To $f
    New-Item -ItemType Directory -Force $out | Out-Null
    foreach ($file in Get-ChildItem $from -File) {
        if ($file.Extension -ne '.ps1') { Copy-Item $file.FullName $out -Force; continue }
        $text = [regex]::Replace([IO.File]::ReadAllText($file.FullName), '(?m)^\. "\$PSScriptRoot\\\.\.\\_shared\\(\w+\.ps1)"\r?$', { param($m) [IO.File]::ReadAllText((Join-Path $Faces "_shared\$($m.Groups[1].Value)")).TrimEnd() })
        if ($text -match '_shared\\') { throw "$($file.Name) still needs a shared file after building." }
        $wrong = $null; [void][Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$wrong); if ($wrong) { throw "$($file.Name): $($wrong[0].Message) (line $($wrong[0].Extent.StartLineNumber))" }
        [IO.File]::WriteAllText((Join-Path $out $file.Name), $text, $Plain)
    }
    if (Test-Path "$from\styles") { New-Item -ItemType Directory -Force "$out\styles" | Out-Null; Copy-Item "$from\styles\*.png" "$out\styles" -Force }
    # everything face.json names must be there
    $j = Get-Content -Raw (Join-Path $out 'face.json') | ConvertFrom-Json
    foreach ($n in @($j.script, $j.preview, $j.guide) + @($j.settings | ForEach-Object { $_.options } | Where-Object { $_ -is [string] }) + @($j.settings | ForEach-Object { $_.options } | ForEach-Object { $_.picture })) { if ($n -and -not (Test-Path (Join-Path $out $n))) { Write-Warning "$f has no $n" } }
}
Write-Output "$($All.Count) faces in $To"
