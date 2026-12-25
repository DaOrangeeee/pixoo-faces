# Shared by the gallery tools. It loads the app's own rules from src, so the tools and the app always agree.
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot
if (-not ('PixooFaces.GalleryRules' -as [type])) {
    Add-Type -IgnoreWarnings -Path "$Root\src\Gallery.cs", "$Root\src\FaceImage.cs", "$Root\src\Log.cs" -ReferencedAssemblies System.Drawing, System.Web.Extensions, System.IO.Compression, System.Core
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

$LookFor = [ordered]@{
    'Web addresses and connections'      = '(?i)\b[a-z][a-z0-9+.-]{1,12}://\S+|\b\d{1,3}(\.\d{1,3}){3}\b|\\\\[\w.-]+\\|Net\.Sockets|TcpClient|UdpClient|\bsocket\b|WebClient|HttpClient|Invoke-(WebRequest|RestMethod)|\b(iwr|irm|curl|wget)\b|\burllib|\brequests\b|Start-BitsTransfer|bitsadmin|Send-MailMessage|smtplib|ftplib'
    'Starts other programs or code'      = '(?i)Start-(Process|Job)|\b(saps|iex|ii)\b|Invoke-(Expression|Item|Command|WmiMethod|CimMethod)|\b(cmd|powershell|pwsh|mshta|rundll32|regsvr32|wscript|cscript|schtasks|certutil|msiexec|wmic|bash|wsl)(\.exe)?\b|\.exe\b|Diagnostics\.Process|Process\]|subprocess|os\.(system|popen|exec\w*|spawn\w*|startfile)|\b(eval|exec|compile|__import__|getattr)\s*\(|importlib|ctypes|DllImport|Add-Type|ScriptBlock|Win32_|New-Object\s+-Com|ActiveX|^\s*@?(start|call)\s|&\s*[$("'']|^\s*\.\s+\S|Register-\w+|New-Service'
    'Registry and Windows settings'      = '(?i)\bHK(CU|LM|CR|U)\b|HKEY_|Registry|\breg(\.exe)?\s+\w|winreg|(New|Set|Remove)-ItemProperty|Set-ExecutionPolicy|MpPreference|\bnetsh\b|\\Startup\b|ScheduledTask|\bsetx\b|SetEnvironmentVariable|\battrib\b|\bicacls\b'
    'Saves, moves or deletes files'      = '(?i)(Set|Add|Clear)-Content|Out-File|Tee-Object|Export-\w+|(Remove|Move|Copy|New|Rename)-Item\b|\b(rm|del|erase|rd|rmdir|mkdir|md|move|copy|xcopy|robocopy|ren|ni|sc|cp|mv)\b\s|\.Save\w*\(|(Write|Append)All\w*|File\]|FileStream|StreamWriter|Directory\]|\bopen\s*\([^)]*[''"][rbt]*[wax+]|write_(text|bytes)|shutil|os\.(remove|unlink|rename|replace|makedirs|mkdir|rmdir)|\.unlink\(|\.touch\(|>>|(?<![-=<>])>(?!=)\s*["''$%\w]|Expand-Archive|extractall|OutFile'
    'Encoded or hidden'                  = '(?i)\s-e(nc?|ncodedcommand)?\s|EncodedCommand|Base64|b64|\[char\]|\bchr\s*\(|-bxor|Gzip|Deflate|zlib|marshal|pickle|codecs|WindowStyle|CREATE_NO_WINDOW|Reflection|GetMethod|-join|-f\s*[''"]|\.Replace\(|\[::-1\]|(\\x[0-9a-f]{2}){3}|\\u[0-9a-f]{4}|[a-z]`[a-z]|\^[a-z]|[A-Za-z0-9+/]{80,}|\S\s{25,}\S'
    'Looks at private things'            = '(?i)USERPROFILE|APPDATA|HOMEPATH|\$HOME\b|\$env:(USERNAME|COMPUTERNAME|TEMP|PUBLIC|OneDrive)|\b(env|environ):?\s*(\||$|\))|expanduser|Path\.home|GetFolderPath|Documents|Desktop|Downloads|Cookies|Login Data|\.ssh\b|clip(board|\b)|CopyFromScreen|ImageGrab|GetAsyncKeyState|SendKeys|keyboard|pynput|Get-Credential|SecureString|PasswordVault|ProtectedData|webcam|microphone|Get-(Process|ComputerInfo|WmiObject|CimInstance|ChildItem)|\b(gci|gwmi|gcim)\b|\bnetstat\b|\bipconfig\b|\bwhoami\b'
}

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
