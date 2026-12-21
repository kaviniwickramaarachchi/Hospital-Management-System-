# Waits for the hospital server, then opens http://localhost:8080 in the normal (default-profile) Chrome window.
# No debug flags, no developer mode: it is the same Chrome you use every day.
$url = 'http://localhost:8080'
for ($i = 0; $i -lt 120; $i++) {
    try {
        if ((Invoke-WebRequest "$url/api/health" -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200) { break }
    } catch { }
    Start-Sleep -Seconds 2
}
$chrome = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($chrome) { Start-Process $chrome $url } else { Start-Process $url }