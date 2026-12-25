# Puts this project's own faces into the gallery folder: the live ones from faces\ and the art from faces\art.
# Safe to run again. A face whose files changed gets the next revision, so people are offered the update.
param([string]$Gallery = "$(Split-Path $PSScriptRoot)\gallery")
$ErrorActionPreference = 'Stop'; $root = Split-Path $PSScriptRoot; $work = "$root\build\gallery-seed"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }; New-Item -ItemType Directory "$work\all" | Out-Null
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\build-faces.ps1" -To "$work\all" | Out-Null
if ($LASTEXITCODE) { throw 'The faces did not build.' }
$utf8 = New-Object Text.UTF8Encoding $false
$art = Get-Content "$root\faces\art\art.json" -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($a in $art.PSObject.Properties) {
    $d = "$work\all\$($a.Name)"; New-Item -ItemType Directory $d | Out-Null; Copy-Item "$root\faces\art\$($a.Name).gif" $d
    [IO.File]::WriteAllText("$d\face.json", ([ordered]@{ name = $a.Value.name; description = $a.Value.description; category = 'Art'; picture = "$($a.Name).gif" } | ConvertTo-Json), $utf8)
}
function Get-Print($dir) { ((Get-ChildItem $dir -Recurse -File | Where-Object { $_.Name -ne 'face.json' } | Sort-Object FullName | ForEach-Object { $_.FullName.Substring($dir.Length) + (Get-FileHash $_.FullName).Hash }) -join '|') }
foreach ($d in Get-ChildItem "$work\all" -Directory) {
    $j = Get-Content "$($d.FullName)\face.json" -Raw -Encoding UTF8 | ConvertFrom-Json; $j | Add-Member author 'Pixoo Faces' -Force
    $plain = $j | ConvertTo-Json -Depth 10; $to = "$Gallery\faces\$($d.Name)"; $added = (Get-Date).ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture); $rev = 1
    if (Test-Path "$to\face.json") {
        $o = Get-Content "$to\face.json" -Raw -Encoding UTF8 | ConvertFrom-Json; $added = $o.gallery.added; $rev = [int]$o.gallery.revision; $was = $o | Select-Object * -ExcludeProperty gallery | ConvertTo-Json -Depth 10
        if ($was -eq $plain -and (Get-Print $to) -eq (Get-Print $d.FullName)) { "same     $($d.Name)"; continue }
        $rev++; Remove-Item $to -Recurse -Force
    }
    $j | Add-Member gallery ([ordered]@{ added = $added; revision = $rev }) -Force
    New-Item -ItemType Directory -Force "$Gallery\faces" | Out-Null; Copy-Item $d.FullName $to -Recurse
    [IO.File]::WriteAllText("$to\face.json", ($j | ConvertTo-Json -Depth 10), $utf8); "revision $rev $($d.Name)"
}
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\gallery-index.ps1" -Gallery $Gallery
exit $LASTEXITCODE
