param(
  [switch]$Release,
  [switch]$SplitPerAbi
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$Flutter = if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT "bin\flutter.bat" } else { (Get-Command flutter -ErrorAction SilentlyContinue).Source }
if (-not $Flutter) { throw "Flutter SDK not found. Set FLUTTER_ROOT or add Flutter to PATH." }

if ($Release -and -not (Test-Path "android\key.properties")) {
  throw "Release signing requires android/key.properties. Omit -Release to build an installable debug APK."
}

& $Flutter pub get
if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed." }

$Mode = if ($Release) { "release" } else { "debug" }
$Split = if ($SplitPerAbi) { "--split-per-abi" } else { "" }
& $Flutter build apk --$Mode $Split
if ($LASTEXITCODE -ne 0) { throw "APK build failed." }

$Dist = Join-Path $Root "dist\android"
New-Item -ItemType Directory -Force -Path $Dist | Out-Null
$ApkRoot = Join-Path $Root "build\app\outputs\flutter-apk"
if ($SplitPerAbi) {
  Get-ChildItem $ApkRoot -Filter "app-*-$Mode.apk" | Copy-Item -Destination $Dist -Force
} else {
  Copy-Item (Join-Path $ApkRoot "app-$Mode.apk") (Join-Path $Dist "FrameOne-1.0.0-android-$Mode.apk") -Force
}
Get-ChildItem $Dist -Filter "*.apk" | Select-Object FullName, Length
