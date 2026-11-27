$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
$Flutter = if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT "bin\flutter.bat" } else { (Get-Command flutter).Source }
& $Flutter pub get
if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }
& $Flutter analyze
if ($LASTEXITCODE -ne 0) { throw "Static analysis failed." }
& $Flutter test
if ($LASTEXITCODE -ne 0) { throw "Tests failed." }
