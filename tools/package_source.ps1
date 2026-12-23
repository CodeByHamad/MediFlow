$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Split-Path $PSScriptRoot -Parent)).TrimEnd('\')
Set-Location $projectRoot
New-Item -ItemType Directory -Force -Path artifacts | Out-Null
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$destination = Join-Path $projectRoot 'artifacts/MediFlow-source.zip'
$rootFiles = @('pubspec.yaml','pubspec.lock','README.md','.gitignore','.metadata','.firebaserc',
    'analysis_options.yaml','firebase.json','firebase.spark.json','firebase.auth-test.json','firebase.hosting.json','firebase.example.json',
    'firestore.rules','firestore.spark.rules','firestore.indexes.json','storage.rules')
$files = @(Get-ChildItem -LiteralPath $projectRoot -File -Force | Where-Object { $rootFiles -contains $_.Name })
foreach ($folder in @('lib','assets','test','tools','docs','android','ios','web','functions','.vscode')) {
    $folderPath = Join-Path $projectRoot $folder
    if (Test-Path -LiteralPath $folderPath) {
        $files += Get-ChildItem -LiteralPath $folderPath -Recurse -File -Force
    }
}
$output = [IO.File]::Open($destination, [IO.FileMode]::Create)
$zip = [IO.Compression.ZipArchive]::new($output, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($projectRoot.Length + 1).Replace('\','/')
        if ($relative -match '(^|/)(node_modules|build|\.gradle|\.dart_tool|\.symlinks|Pods|\.pub-cache)/' -or
            $file.Name -match '\.local\.json$|\.log$|^local\.properties$|^key\.properties$|\.keystore$|\.jks$|^google-services\.json$|^GoogleService-Info\.plist$' -or
            ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative, [IO.Compression.CompressionLevel]::Optimal)
    }
} finally {
    $zip.Dispose()
    $output.Dispose()
}
Write-Output ("Source archive: {0} ({1:N2} MB); generated output, caches, backups and local Firebase configuration are excluded." -f $destination, ((Get-Item -LiteralPath $destination).Length / 1MB))
