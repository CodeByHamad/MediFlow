$env:JAVA_HOME = 'E:\Android Studio\jbr'
$env:FUNCTIONS_DISCOVERY_TIMEOUT = '60'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
Set-Location (Split-Path $PSScriptRoot -Parent)
if (-not (Test-Path -LiteralPath 'functions/node_modules/firebase-admin')) {
    & npm.cmd ci --prefix functions
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
& firebase.cmd emulators:start --project demo-mediflow --only auth,firestore,functions,storage --import=emulator-data --export-on-exit=emulator-data
