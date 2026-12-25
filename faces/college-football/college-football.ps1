# College football scores for the Pixoo Faces app: one team, or every game today. Uses ESPN's free public feeds, no account or key.
. "$PSScriptRoot\..\_shared\base.ps1"
$Sport = 'football/college-football'; $Title = 'CFB'; $Kind = 'football'; $Everyone = '&groups=80'; $College = $true
. "$PSScriptRoot\..\_shared\sports.ps1"
