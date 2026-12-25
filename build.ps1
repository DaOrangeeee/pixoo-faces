# Builds the app with the compiler that is part of Windows. Nothing to install.
# Quit the app first. For a test build beside it: build.ps1 -Folder build\stage
param([string]$Folder = 'Pixoo Faces', [string]$Version = '')
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot; New-Item -ItemType Directory -Force $Folder | Out-Null
$fx = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"; $wpf = "$fx\WPF"
$refs = "$wpf\PresentationCore.dll", "$wpf\PresentationFramework.dll", "$wpf\WindowsBase.dll", "$fx\System.Xaml.dll", "$fx\System.Drawing.dll", "$fx\System.Security.dll", "$fx\System.IO.Compression.dll", "$fx\System.Windows.Forms.dll", "$fx\System.Web.Extensions.dll", "$wpf\UIAutomationTypes.dll", "$wpf\UIAutomationProvider.dll"
if (-not $Version) { $Version = (Get-Content VERSION -Raw).Trim() }
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version should look like 1.2.3, not '$Version'" }
New-Item -ItemType Directory -Force build | Out-Null
Set-Content build\Version.cs "using System.Reflection; [assembly: AssemblyVersion(`"$Version.0`")] [assembly: AssemblyFileVersion(`"$Version.0`")]"
$a = @('/nologo', '/warn:4', '/optimize+', '/target:winexe', "/out:$Folder\Pixoo Faces.exe", '/win32icon:assets\icon.ico', '/win32manifest:assets\app.manifest', '/resource:assets\icon.ico,icon.ico', '/resource:src\App\MainWindow.xaml,MainWindow.xaml')
$a += $refs | ForEach-Object { "/r:$_" }
$sources = @((Get-ChildItem src -Recurse -Filter *.cs).FullName)
if (Test-Path src\App\Maker\Maker.xaml) { $a += '/resource:src\App\Maker\Maker.xaml,Maker.xaml' }
& "$fx\csc.exe" $a $sources build\Version.cs
exit $LASTEXITCODE
