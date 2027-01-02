# The buttons under the preview in the app. Needs base.ps1 and more.ps1. Older versions of the app have none; the face then works as always.
$script:LiveSets = $null; $script:LiveSeen = 0; $script:LiveStamp = 0L
function Get-Setting([string]$name, [string]$default) {
    # like the one in base.ps1, but it also knows what changed since the script started
    $v = if ($script:LiveSets -and $script:LiveSets.ContainsKey($name)) { [string]$script:LiveSets[$name] } else { [Environment]::GetEnvironmentVariable("FACE_SET_$name") }; if ($null -eq $v -or -not $v.Trim()) { return $default }; return $v.Trim()
}
function Read-Live {
    # null when nothing happened, else the names of the buttons pressed since the last time
    if (-not $env:FACE_LIVE -or -not [IO.File]::Exists($env:FACE_LIVE)) { return $null }
    try { $at = [IO.File]::GetLastWriteTimeUtc($env:FACE_LIVE).Ticks; if ($at -eq $script:LiveStamp) { return $null }; $j = $Json.DeserializeObject([IO.File]::ReadAllText($env:FACE_LIVE)); $script:LiveStamp = $at } catch { return $null }      # being written right now
    $script:LiveSets = $j.settings; $new = @(foreach ($p in $j.presses) { if ($p.n -gt $script:LiveSeen) { $script:LiveSeen = $p.n; [string]$p.name } }); return , $new
}
function Start-Live([scriptblock]$draw, [scriptblock]$onPress, [string]$title, $c, [string]$sorry, [double]$retry = 60) {
    # like Start-Face, and $onPress gets the name of every button. It draws again right after
    if ($TestWeb) { $retry = 1 }; $drawn = $false; $null = Read-Live
    while ($true) {
        $wait = $retry
        try { $wait = [double]@(& $draw)[-1]; $drawn = $true; Write-Output 'ok' }
        catch {
            $m = "$_"; $say = $sorry; if ($m -like 'HELP|*') { $p = $m.Split('|'); Show-Notice $title $c @($p[1], $p[2] | Where-Object { $_ }); $say = $p[3]; $wait = 86400 }
            elseif (-not $drawn) { Show-Notice $title $c ('NO ANSWER', 'TRYING AGAIN') }; $drawn = $true; if ($env:PIXOO_FACE_TEST) { Write-Output "problem: $say ($m, line $($_.InvocationInfo.ScriptLineNumber))" } else { Write-Output "problem: $say" }
        }
        $until = [datetime]::UtcNow.AddSeconds([Math]::Max(0.2, $wait))
        while (($ms = ($until - [datetime]::UtcNow).TotalMilliseconds) -gt 0) { Start-Sleep -Milliseconds ([int][Math]::Min(120, [Math]::Max(1, $ms))); $new = Read-Live; if ($null -ne $new) { foreach ($b in $new) { try { & $onPress $b } catch { Write-Output "problem: $sorry" } }; break } }
    }
}
