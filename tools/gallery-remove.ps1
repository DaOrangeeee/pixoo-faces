# Takes a face out of the gallery folder on this PC and rebuilds the list. It asks first, and it never commits or pushes.
#   tools\gallery-remove.ps1 -Id night-clock
# People who already added the face keep their copy; it is just no longer offered.
param([Parameter(Mandatory)][string]$Id, [string]$Gallery)
. "$PSScriptRoot\gallery-common.ps1"
if (-not $Gallery) { $Gallery = "$Root\gallery" }
$at = Join-Path "$Gallery\faces" $Id
if (-not $Rules::GoodId($Id) -or -not (Test-Path -LiteralPath $at)) { Write-Host "PROBLEM the gallery has no face '$Id'."; exit 1 }
$f = $Rules::Describe($Id, $Rules::ReadFolder($at))
if ((([string](Read-Host "Remove '$($f.Name)' by '$($f.Author)' from the gallery? Type yes")) -replace '[^A-Za-z]') -ne 'yes') { Write-Host 'Nothing removed.'; exit 1 }
Remove-Item -LiteralPath $at -Recurse -Force
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\gallery-index.ps1" -Gallery $Gallery
if ($LASTEXITCODE) { exit 1 }
Write-Host "REMOVED $Id. Commit and push the gallery folder to take it down for everyone."
