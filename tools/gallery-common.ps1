# Shared by the gallery tools. It loads the app's own rules from src, so the tools and the app always agree.
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot
if (-not ('PixooFaces.GalleryRules' -as [type])) {
    Add-Type -IgnoreWarnings -Path "$Root\src\Gallery.cs", "$Root\src\FaceImage.cs", "$Root\src\Log.cs", "$Root\src\SafeFile.cs", "$Root\src\FaceSetting.cs", "$Root\src\KeyStore.cs" -ReferencedAssemblies System.Security, System.Drawing, System.Web.Extensions, System.IO.Compression, System.Core
}
$Rules = [PixooFaces.GalleryRules]

# PowerShell wraps errors from the rules. This gives the plain sentence.
function Get-Reason($err) { $e = $err.Exception; while ($e.InnerException -and $e -isnot [PixooFaces.GalleryException]) { $e = $e.InnerException }; $e.Message }

function Read-SharedFace([string]$Zip, [string]$Folder) {
    if ([bool]$Zip -eq [bool]$Folder) { throw 'Give either -Zip or -Folder.' }
    # the comma keeps PowerShell from taking the table apart
    if ($Zip) { return , $Rules::ReadZip((Resolve-Path -LiteralPath $Zip).ProviderPath) }
    return , $Rules::ReadFolder((Resolve-Path -LiteralPath $Folder).ProviderPath)
}

$LookFor = $Rules::LookFor

function Get-CodeLines($files, $name) { , ($Rules::TextOf($files[$name]) -split "\r\n|\r|\n") }

# Everything in a script that the person checking it should read closely. Finding nothing proves nothing.
function Get-ReviewList($files) {
    foreach ($name in ($files.Keys | Sort-Object)) {
        if (-not $Rules::IsScript($name)) { continue }
        $lines = Get-CodeLines $files $name; $text = $lines -join "`n"
        for ($i = 0; $i -lt $lines.Count; $i++) {
            $l = $lines[$i]
            foreach ($kind in $LookFor.Keys) {
                $m = [regex]::Match($l, $LookFor[$kind]); if (-not $m.Success) { continue }
                $from = [Math]::Max(0, $m.Index - 40); $piece = $Rules::Plain($l.Substring($from, [Math]::Min(150, $l.Length - $from)).Trim())
                $extra = if ($kind -like 'Saves*' -and $l -match 'FACE_(OUTPUT|ALERTS)') { '  (names the app''s own picture folder)' } else { '' }
                [pscustomobject]@{ Kind = $kind; Text = "$name line $($i + 1): $piece$extra" }
            }
            if ($l.Length -gt 400) { [pscustomobject]@{ Kind = 'Encoded or hidden'; Text = "$name line $($i + 1): a very long line ($($l.Length) characters). Scroll all the way right" } }
            if ($l -match '[^\x09\x20-\x7E]') { [pscustomobject]@{ Kind = 'Encoded or hidden'; Text = "$name line $($i + 1): characters outside plain English: $($Rules::Plain((($l -replace '[\x09\x20-\x7E]', '').ToCharArray() | Select-Object -Unique -First 10 | ForEach-Object { 'U+{0:X4}' -f [int]$_ }) -join ' '))" } }
        }
        if ($name -like '*.ps1') {
            # These words make PowerShell load modules while it only reads the text, so such a script is not read that way.
            if ($text -match '(?i)\busing\b[\s`]*(module|assembly)|\bconfiguration\b') { [pscustomobject]@{ Kind = 'Starts other programs or code'; Text = "${name}: it says 'using module', 'using assembly' or 'configuration', so its commands could not be listed. Read all of it" }; continue }
            $errs = $null; $tokens = $null
            $ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$errs)       # reads it, runs nothing
            if ($errs.Count) { [pscustomobject]@{ Kind = 'Encoded or hidden'; Text = "${name}: PowerShell can't read it: line $($errs[0].Extent.StartLineNumber): $($Rules::Plain($errs[0].Message))" } }
            $own = @($ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
            $calls = $ast.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] }, $true)
            $used = @($calls | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -and $own -notcontains $_ } | Sort-Object -Unique)
            if ($used) { [pscustomobject]@{ Kind = 'All commands it uses'; Text = "${name}: $((($used | ForEach-Object { $Rules::Plain($_) }) -join ', '))" } }
            foreach ($c in $calls) { if (-not $c.GetCommandName()) { [pscustomobject]@{ Kind = 'Encoded or hidden'; Text = "$name line $($c.Extent.StartLineNumber): runs something whose name is worked out while it runs: $($Rules::Plain($c.Extent.Text))" } } }
            $types = @($ast.FindAll({ $args[0] -is [Management.Automation.Language.TypeExpressionAst] }, $true) | ForEach-Object { $_.TypeName.FullName } | Sort-Object -Unique)
            if ($types) { [pscustomobject]@{ Kind = 'All commands it uses'; Text = "$name, parts of Windows: $((($types | ForEach-Object { $Rules::Plain($_) }) -join ', '))" } }
        }
        if ($name -like '*.py') {
            $imports = @([regex]::Matches($text, '(?m)^[ \t]*(?:from|import)[ \t]+([^\r\n#]+)') | ForEach-Object { $_.Groups[1].Value.Trim() } | Sort-Object -Unique)
            if ($imports) { [pscustomobject]@{ Kind = 'All commands it uses'; Text = "$name imports: $((($imports | ForEach-Object { $Rules::Plain($_) }) -join '; '))" } }
        }
    }
}

# Prints what was found. Gives $true when no rule is broken.
function Show-FaceCheck($files) {
    $bad = @($Rules::Problems($files)); $secrets = @($Rules::Secrets($files))
    foreach ($n in ($files.Keys | Sort-Object)) { Write-Host ("  {0,9:N0}  {1}" -f $files[$n].Length, $Rules::Plain($n)) }
    if (-not $bad) {
        $f = $Rules::Describe('face', $files)
        Write-Host "`nName:        $($f.Name)`nAbout:       $($f.Description)`nCategory:    $($f.Category)`nAuthor:      $($f.Author)`nKind:        $($f.Kind)"
        if ($f.Needs.Count) { Write-Host "Needs:       $($f.Needs -join ', ')" }
        foreach ($n in ($files.Keys | Sort-Object)) { if ($Rules::IsPicture($n) -and -not [object]::ReferenceEquals($Rules::CleanPicture($files[$n]), $files[$n])) { Write-Host "NOTE $n has hidden notes in it, such as a comment or where a photo was taken. gallery-add removes them." } }
        $look = @(Get-ReviewList $files)
        if ($look) {
            Write-Host "`nREAD CLOSELY. This list helps you find things. It does not prove a script is safe, so read all of it."
            foreach ($g in ($look | Group-Object Kind)) { Write-Host "`n$($g.Name)"; $g.Group | ForEach-Object { Write-Host "  LOOK $($_.Text)" } }
        }
    }
    Write-Host ''
    foreach ($b in $bad + $secrets) { Write-Host "PROBLEM $b" }
    return -not ($bad -or $secrets)
}
