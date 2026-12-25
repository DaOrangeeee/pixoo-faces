# Puts together what people download: the program, READ ME and the starter faces. Usage: tools\package.ps1 -Out build\release
param([string]$Out = 'build\release', [string]$Version = '')
$ErrorActionPreference = 'Stop'; Set-Location (Split-Path $PSScriptRoot)
$to = Join-Path $Out 'Pixoo Faces'
if (Test-Path $to) { Remove-Item $to -Recurse -Force }
New-Item -ItemType Directory -Force "$to\Faces" | Out-Null
$more = if ($Version) { @('-Version', $Version) } else { @() }
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File build.ps1 -Folder $to @more
if ($LASTEXITCODE) { throw 'The program did not build.' }
Copy-Item 'package\READ ME.txt' $to
# A few faces that suit anyone; the rest are one click away under Get faces. The marker file is what the app writes
# when it adds a face from the gallery, so these are recognized there and get updates.
$index = Get-Content 'gallery\index.json' -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($id in 'clock', 'weather', 'nfl', 'twitch', 'aquarium', 'deep-space', 'fireplace', 'rainy-city') {
    $f = $index.faces | Where-Object { $_.id -eq $id }; if (-not $f) { throw "$id is not in the gallery" }
    Copy-Item "gallery\faces\$id" "$to\Faces\$id" -Recurse
    $files = [ordered]@{}; foreach ($x in $f.files) { $files[$x.path] = $x.sha256 }
    [IO.File]::WriteAllText((Join-Path (Resolve-Path "$to\Faces\$id") '.from-gallery.json'), ([ordered]@{ id = $id; revision = $f.revision; files = $files } | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding $false))
}
"Ready in $to"
