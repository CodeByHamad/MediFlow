param([string]$DeviceId = '102752538O022416')
Set-Location (Split-Path $PSScriptRoot -Parent)
$env:PUB_CACHE = Join-Path (Get-Location) '.pub-cache'
& flutter.bat pub get
if($LASTEXITCODE -ne 0){exit $LASTEXITCODE}
$adbPath = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
foreach($port in @(9099,8080,5001,9199)) { & $adbPath -s $DeviceId reverse "tcp:$port" "tcp:$port"; if($LASTEXITCODE -ne 0){exit $LASTEXITCODE} }
& flutter.bat run -d $DeviceId --no-pub --dart-define=APP_ENV=emulator
exit $LASTEXITCODE
