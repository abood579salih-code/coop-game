# Self-updater: downloads the new CAPERS.pck when the latest-playtest release has a different version.
$ProgressPreference = 'SilentlyContinue'
$base = 'https://github.com/abood579salih-code/coop-game/releases/download/latest-playtest'
Set-Location $PSScriptRoot
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    # version.txt is served as octet-stream, so .Content is a byte[] on Windows PowerShell: save to a file and read it as text.
    Invoke-WebRequest "$base/version.txt" -OutFile version.remote -UseBasicParsing
    $remote = (Get-Content version.remote -Raw).Trim()
    Remove-Item version.remote
    $local = ''
    if (Test-Path version.txt) { $local = (Get-Content version.txt -Raw).Trim() }
    if ($remote -ne $local) {
        Write-Host 'Downloading the new CAPERS version, please wait...'
        Invoke-WebRequest "$base/CAPERS.pck" -OutFile CAPERS.pck.new -UseBasicParsing
        Move-Item -Force CAPERS.pck.new CAPERS.pck
        Set-Content -Path version.txt -Value $remote
        Write-Host 'Updated.'
    } else { Write-Host 'CAPERS is up to date.' }
} catch {
    Write-Host "Could not check for updates, starting the installed version. Reason: $($_.Exception.Message)"
    if (Test-Path version.remote) { Remove-Item version.remote }
    if (Test-Path CAPERS.pck.new) { Remove-Item CAPERS.pck.new }
}
