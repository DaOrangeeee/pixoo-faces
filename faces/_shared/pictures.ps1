# Pictures from the web, only from the servers a face names. Needs base.ps1.
$script:WebPics = @{}
function Get-Shot([string]$url, [string]$servers) {
    if ($url -notmatch "^https://($servers)/" -and -not ($TestWeb -and $url.StartsWith($TestWeb))) { return $null }; if ($script:WebPics.ContainsKey($url)) { return $script:WebPics[$url] }; $img = $null
    try { $q = [Net.WebRequest]::Create($url); $q.Timeout = 12000; $q.UserAgent = 'PixooFaces/1.8'; $q.Accept = 'image/png,image/jpeg'; $r = $q.GetResponse(); $ms = New-Object IO.MemoryStream; $r.GetResponseStream().CopyTo($ms); $r.Close(); $img = [Drawing.Image]::FromStream($ms) } catch { }
    if ($script:WebPics.Count -gt 30) { $script:WebPics.Clear() }; $script:WebPics[$url] = $img; return $img
}
