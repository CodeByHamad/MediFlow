# Keep plugin sources on the same Windows drive as the Android project.
$env:PUB_CACHE = Join-Path (Split-Path $PSScriptRoot -Parent) '.pub-cache'
& flutter.bat @args
exit $LASTEXITCODE
