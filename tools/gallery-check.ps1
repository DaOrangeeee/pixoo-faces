# Checks a face somebody shared, without running any of it. Changes nothing.
#   tools\gallery-check.ps1 -Zip C:\Downloads\clock.zip      or      -Folder C:\somewhere\clock
param([string]$Zip, [string]$Folder)
. "$PSScriptRoot\gallery-common.ps1"
try { $files = Read-SharedFace $Zip $Folder; $ok = Show-FaceCheck $files } catch { Write-Host "PROBLEM $(Get-Reason $_)"; exit 1 }
if (-not $ok) { Write-Host 'NOT READY. Fix the problems above first.'; exit 1 }
Write-Host 'OK. No rule is broken. Look at the pictures yourself, and read every script before you add it.'
exit 0
