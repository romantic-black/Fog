param([string]$Godot = "D:\Godot\Godot_v4.7-stable_win64_console.exe", [switch]$Full)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $root "tmp"
New-Item -ItemType Directory -Path $logs -Force | Out-Null
function Start-LanTestPeer([string]$mode) {
    $log = Join-Path $logs "$mode.log"
    $arguments = @("--headless","--path","game","--log-file","`"$log`"","--script","res://tests/lan_test.gd","--","--$mode")
    if ($Full) { $arguments += "--full" }
    Start-Process -FilePath $Godot -ArgumentList $arguments -WorkingDirectory $root -PassThru -WindowStyle Hidden
}
$server = Start-LanTestPeer "server"
Start-Sleep -Milliseconds 900
$clients = @()
$files = @(Join-Path $logs 'server.log')
$count = if ($Full) { 4 } else { 1 }
foreach ($number in 1..$count) {
    $clients += Start-LanTestPeer "client$number"
    $files += Join-Path $logs "client$number.log"
}
$server.WaitForExit()
$bad = $server.ExitCode -ne 0
foreach ($client in $clients) {
    $client.WaitForExit()
    if ($client.ExitCode -ne 0) { $bad = $true }
}
$results = Get-Content -LiteralPath $files
$results | Select-Object -First 45
$expected = if ($Full) { 'HOST 5 seats' } else { 'takeover OK' }
if ($bad -or $results -match 'ERROR' -or -not ($results -match $expected) -or ($results -match 'GUEST state OK').Count -ne $count) {
    throw 'Local multiplayer test failed'
}
