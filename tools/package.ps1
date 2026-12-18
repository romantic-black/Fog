param(
    [string]$Godot = "D:\Godot\Godot_v4.7-stable_win64_console.exe",
    [string]$Template = "$env:APPDATA\Godot\export_templates\4.7.stable\windows_release_x86_64.exe"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$dest = Join-Path $root "dist\Fogwatch-B2-Win64"
$pack = Join-Path $dest "FogwatchB2.pck"
$log = Join-Path $root "tmp\export.log"
if (-not (Test-Path -LiteralPath $Template -PathType Leaf)) {
    throw "Supply the Godot 4.7 stable Windows x64 export template with -Template."
}
New-Item -ItemType Directory -Force -Path "$dest\Licenses","$root\tmp" | Out-Null
& $Godot --headless --path "$root\game" --log-file $log --export-pack Windows $pack
if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern 'ERROR:' -Quiet)) {
    throw "Export failed. Check tmp/export.log."
}
Copy-Item -LiteralPath $Template -Destination "$dest\FogwatchB2.exe" -Force
Copy-Item -LiteralPath "$root\docs\PLAY.txt" -Destination $dest -Force
Copy-Item -LiteralPath "$root\licenses\GODOT-LICENSE.txt","$root\licenses\GODOT-COPYRIGHT.txt" -Destination "$dest\Licenses" -Force
$files = @("$dest\FogwatchB2.exe","$dest\FogwatchB2.pck","$dest\PLAY.txt","$dest\Licenses")
Compress-Archive -LiteralPath $files -DestinationPath "$root\dist\Fogwatch-0.2.0-Win64.zip" -Force -CompressionLevel Optimal
Get-FileHash -Algorithm SHA256 -LiteralPath "$root\dist\Fogwatch-0.2.0-Win64.zip"
