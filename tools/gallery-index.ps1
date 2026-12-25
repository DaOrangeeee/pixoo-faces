# Rebuilds gallery\index.json from the folders in gallery\faces. Writes nothing if any face breaks a rule.
param([string]$Gallery)
. "$PSScriptRoot\gallery-common.ps1"
if (-not $Gallery) { $Gallery = "$Root\gallery" }
$bad = @(); $list = New-Object 'Collections.Generic.List[PixooFaces.GalleryFace]'
try {
    $Gallery = (Resolve-Path -LiteralPath $Gallery).ProviderPath; $index = "$Gallery\index.json"
    $before = @{}
    if (Test-Path -LiteralPath $index) { foreach ($f in $Rules::ReadIndex([IO.File]::ReadAllBytes($index), $true)) { $before[$f.Id] = $f } }
    if (Test-Path -LiteralPath "$Gallery\faces") {
        foreach ($d in (Get-ChildItem -LiteralPath "$Gallery\faces" -Force | Sort-Object Name)) {
            if (-not $d.PSIsContainer) { $bad += "$($d.Name): only folders belong in gallery\faces."; continue }
            if (-not $Rules::GoodId($d.Name)) { $bad += "$($d.Name): the folder name needs small letters, numbers and dashes."; continue }
            try {
                $files = $Rules::ReadFolder($d.FullName); $p = @($Rules::Problems($files)) + @($Rules::Secrets($files))
                if ($p) { $bad += $p | ForEach-Object { "$($d.Name): $_" }; continue }
                $f = $Rules::Describe($d.Name, $files); $Rules::Validate($f); $list.Add($f)
                $o = $before[$d.Name]
                if ($o) {
                    $same = (($o.Files | ForEach-Object { "$($_.Path) $($_.Sha256)" } | Sort-Object) -join '|') -eq (($f.Files | ForEach-Object { "$($_.Path) $($_.Sha256)" } | Sort-Object) -join '|')
                    if ($f.Revision -lt $o.Revision -or (-not $same -and $f.Revision -eq $o.Revision)) { $bad += "$($d.Name): its files changed but not its revision ($($o.Revision)), so nobody would get the change. Raise `"revision`" at the end of its face.json." }
                }
            } catch { $bad += "$($d.Name): $(Get-Reason $_)" }
        }
    }
    if (-not $bad) {
        $bytes = (New-Object Text.UTF8Encoding $false).GetBytes($Rules::WriteIndex($list))
        $null = $Rules::ReadIndex($bytes, $true)        # the app must be able to read it
        [IO.File]::WriteAllBytes("$index.new", $bytes)
        if (Test-Path -LiteralPath $index) { [IO.File]::Replace("$index.new", $index, [NullString]::Value) } else { [IO.File]::Move("$index.new", $index) }
        # Git must not change line endings here, or the checksums in the list would be wrong.
        [IO.File]::WriteAllText("$Gallery\.gitattributes", "* -text`n")
        # The project ignores folders named Data. In here that would leave out part of a face.
        [IO.File]::WriteAllText("$Gallery\.gitignore", "!*`n/.adding/`n")
    }
} catch { $bad += Get-Reason $_ }
if ($bad) { $bad | ForEach-Object { Write-Host "PROBLEM $_" }; Write-Host 'index.json was not changed.'; exit 1 }
Write-Host "OK. $($list.Count) faces are in $index"
exit 0
