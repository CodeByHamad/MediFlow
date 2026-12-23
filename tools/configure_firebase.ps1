param([string]$SdkConfig = 'firebase.android.local.json')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$sdk = Get-Content -LiteralPath $SdkConfig -Raw | ConvertFrom-Json
if ($sdk.project_info.project_id -ne 'mediflow-care-20261220') {
    throw 'The configuration must belong to the separate MediFlow Firebase project.'
}
$androidClient = $sdk.client | Where-Object { $_.client_info.android_client_info.package_name -eq 'com.mediflow.mediflow' } | Select-Object -First 1
if (-not $androidClient -or -not $androidClient.api_key[0].current_key) {
    throw 'No MediFlow Android app/API key was found in the Firebase SDK configuration.'
}
$defines = [ordered]@{
    APP_ENV = 'firebase'
    PATIENT_BACKEND = 'firestore'
    SAMPLE_CATALOG = 'false'
    FIREBASE_PROJECT_ID = $sdk.project_info.project_id
    FIREBASE_API_KEY = $androidClient.api_key[0].current_key
    FIREBASE_APP_ID = $androidClient.client_info.mobilesdk_app_id
    FIREBASE_SENDER_ID = [string]$sdk.project_info.project_number
    FIREBASE_STORAGE_BUCKET = [string]$sdk.project_info.storage_bucket
    FIREBASE_AUTH_DOMAIN = "$($sdk.project_info.project_id).firebaseapp.com"
}
$outputPath = Join-Path (Get-Location) 'firebase.local.json'
[IO.File]::WriteAllText($outputPath, ($defines | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Write-Output 'Created firebase.local.json for the MediFlow cloud patient backend. API keys were not printed.'
