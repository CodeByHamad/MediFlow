param([string]$DeviceId = '102752538O022416', [switch]$Release)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$configPath = Join-Path (Get-Location) 'firebase.local.json'
if (-not (Test-Path -LiteralPath $configPath)) { throw 'Run tools/configure_firebase.ps1 first.' }
$settings = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
if ($settings.APP_ENV -ne 'firebase' -or $settings.FIREBASE_PROJECT_ID -ne 'mediflow-care-20261220') {
    throw 'Select the MediFlow cloud configuration before launching.'
}
$env:PUB_CACHE = Join-Path (Get-Location) '.pub-cache'
& flutter.bat pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$runArguments = @('run', '-d', $DeviceId, '--no-pub', '--dart-define-from-file=firebase.local.json', '--target=lib/main.dart')
if ($Release) { $runArguments += '--release' }
& flutter.bat @runArguments
exit $LASTEXITCODE
