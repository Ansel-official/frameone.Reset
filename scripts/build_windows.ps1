param()

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$Flutter = if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT "bin\flutter.bat" } else { (Get-Command flutter -ErrorAction SilentlyContinue).Source }
if (-not $Flutter) { throw "Flutter SDK not found. Set FLUTTER_ROOT or add Flutter to PATH." }
& $Flutter config --enable-windows-desktop
if ($LASTEXITCODE -ne 0) { throw "Unable to enable Windows desktop support." }
& $Flutter pub get
& $Flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw "Windows build failed. Install Visual Studio with the Desktop development with C++ workload." }

$Source = Join-Path $Root "build\windows\x64\runner\Release"
$Package = Join-Path $Root "dist\windows\FrameOne-1.0.0-windows"
if (Test-Path $Package) { Remove-Item $Package -Recurse -Force }
New-Item -ItemType Directory -Force -Path $Package | Out-Null
Copy-Item "$Source\*" $Package -Recurse -Force
Copy-Item (Join-Path $Root "LICENSE") $Package -Force
$Zip = Join-Path $Root "dist\windows\FrameOne-1.0.0-windows.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path "$Package\*" -DestinationPath $Zip -CompressionLevel Optimal
Get-Item "$Package\frameone.exe", $Zip | Select-Object FullName, Length
