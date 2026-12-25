# Adds a checked face to the gallery folder on this PC. It asks first, and it never commits or pushes.
#   tools\gallery-add.ps1 -Zip C:\Downloads\clock.zip
# -Id gives it another folder name. -Replace is needed to put a newer version over a face that is already there.
param([string]$Zip, [string]$Folder, [string]$Id, [switch]$Replace, [string]$Gallery)
. "$PSScriptRoot\gallery-common.ps1"
if (-not $Gallery) { $Gallery = "$Root\gallery" }
try {
    $Gallery = (Resolve-Path -LiteralPath $Gallery).ProviderPath
    $files = Read-SharedFace $Zip $Folder
    if (-not (Show-FaceCheck $files)) { Write-Host 'NOT ADDED. Fix the problems above first.'; exit 1 }
    $new = $Rules::Describe('face', $files)
    if (-not $Id) { $Id = ($new.Name.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-'); if ($Id.Length -gt 40) { $Id = $Id.Substring(0, 40).Trim('-') } }
    if (-not $Rules::GoodId($Id)) { throw "Give it a folder name with -Id, in small letters, numbers and dashes, like -Id night-clock." }

    $to = "$Gallery\faces\$Id"; $added = (Get-Date).ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture); $revision = 1
    if (Test-Path -LiteralPath $to) {
        $old = $Rules::Describe($Id, $Rules::ReadFolder($to))
        if (-not $Replace) { throw "The gallery already has '$Id' by '$($old.Author)'. Use -Replace if this is its new version, or -Id for another folder name." }
        $revision = $old.Revision + 1; if ($old.Added) { $added = $old.Added }
        Write-Host "This replaces '$($old.Name)' by '$($old.Author)', revision $($old.Revision). Everyone who has it will be offered the new one."
    }
    if ($new.Kind -eq 'script') { Write-Host 'This face runs a script on other people''s PCs. Only say yes if you read all of it and understand it.' }
    if ((([string](Read-Host "Add '$Id' as revision $revision? Type yes")) -replace '[^A-Za-z]') -ne 'yes') { Write-Host 'Not added.'; exit 1 }

    # what the gallery itself knows goes at the end of face.json
    $Rules::Stamp($files, $added, $revision)
    foreach ($n in @($files.Keys)) { if ($Rules::IsPicture($n)) { $files[$n] = $Rules::CleanPicture($files[$n]) } }
    $bad = @($Rules::Problems($files)); if ($bad) { throw $bad[0] }

    # written beside it first, so a failure never leaves half a face in the gallery
    $work = "$Gallery\.adding"; if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
    foreach ($n in $files.Keys) { $p = "$work\new\$($n.Replace('/', '\'))"; $null = New-Item -ItemType Directory -Force (Split-Path $p); [IO.File]::WriteAllBytes($p, $files[$n]) }
    $null = New-Item -ItemType Directory -Force "$Gallery\faces"
    if (Test-Path -LiteralPath $to) { [IO.Directory]::Move($to, "$work\old") }
    try { [IO.Directory]::Move("$work\new", $to) } catch { if (Test-Path -LiteralPath "$work\old") { [IO.Directory]::Move("$work\old", $to) }; throw }
    Remove-Item -LiteralPath $work -Recurse -Force
} catch { Write-Host "PROBLEM $(Get-Reason $_)"; exit 1 }
Write-Host "ADDED $to as revision $revision.`nNext: run tools\gallery-index.ps1, then commit and push the gallery folder when you are ready."
exit 0
