param([switch]$CleanAfterBuild)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
Set-Location $projectRoot
$env:PUB_CACHE = Join-Path $projectRoot '.pub-cache'
& flutter.bat pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& flutter.bat build apk --release --split-per-abi --target-platform android-arm64 --dart-define-from-file=firebase.local.json --target=lib/main.dart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
New-Item -ItemType Directory -Force -Path artifacts | Out-Null
Copy-Item -LiteralPath build/app/outputs/flutter-apk/app-arm64-v8a-release.apk -Destination artifacts/mediflow-arm64-release.apk -Force
Write-Output 'Release APK: artifacts/mediflow-arm64-release.apk'
if ($CleanAfterBuild) { & (Join-Path $PSScriptRoot 'clean_project.ps1') }
