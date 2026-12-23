param([switch]$RemoveBackendCache, [switch]$PruneUnusedPackages)
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Split-Path $PSScriptRoot -Parent)).TrimEnd('\')
function Assert-WorkspacePath([string]$Path) {
    $resolved = [IO.Path]::GetFullPath($Path)
    if (-not $resolved.StartsWith($projectRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing a path outside the project: $resolved"
    }
    return $resolved
}
$buildRoot = Assert-WorkspacePath (Join-Path $projectRoot 'build')
# Retain local data backups before removing generated build output.
if (Test-Path -LiteralPath $buildRoot) {
    Get-ChildItem -LiteralPath $buildRoot -Recurse -File -Filter '*.local.json' | ForEach-Object {
        $relative = $_.FullName.Substring($buildRoot.Length).TrimStart('\')
        $destination = Assert-WorkspacePath (Join-Path (Join-Path $projectRoot 'backups') $relative)
        New-Item -ItemType Directory -Force -Path (Split-Path $destination -Parent) | Out-Null
        if ((Test-Path -LiteralPath $destination) -and
            (Get-FileHash -LiteralPath $destination).Hash -ne (Get-FileHash -LiteralPath $_.FullName).Hash) {
            throw "A different backup already exists: $destination"
        }
        Copy-Item -LiteralPath $_.FullName -Destination $destination -Force
    }
}
$targets = @('build', '.dart_tool/flutter_build', '.dart_tool/hooks_runner', 'android/.gradle', 'firestore-debug.log', 'firebase-debug.log', 'functions/firestore-debug.log', 'functions/firebase-debug.log')
if ($RemoveBackendCache) { $targets += 'functions/node_modules' }
if ($PruneUnusedPackages) {
    $configFile = Join-Path $projectRoot '.dart_tool/package_config.json'
    $configUri = [Uri]::new($configFile)
    $used = @{}
    foreach ($package in (Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json).packages) {
        $packagePath = [Uri]::new($configUri, [string]$package.rootUri).LocalPath.TrimEnd('\')
        $used[$packagePath] = $true
    }
    $hosted = [IO.Path]::GetFullPath((Join-Path $projectRoot '.pub-cache/hosted/pub.dev'))
    if (@($used.Keys | Where-Object { $_.StartsWith($hosted, [StringComparison]::OrdinalIgnoreCase) }).Count -lt 10) {
        throw 'Could not verify the active package list. Run flutter pub get first.'
    }
    Get-ChildItem -LiteralPath $hosted -Directory | Where-Object { -not $_.Name.StartsWith('.') } | ForEach-Object {
        if (-not $used.ContainsKey($_.FullName)) {
            $targets += $_.FullName.Substring($projectRoot.Length + 1)
        }
    }
}
$removedBytes = [long]0
foreach ($relative in $targets) {
    $target = Assert-WorkspacePath (Join-Path $projectRoot $relative)
    if (-not (Test-Path -LiteralPath $target)) { continue }
    $rootItem = Get-Item -LiteralPath $target -Force
    $links = @()
    if ($rootItem.PSIsContainer) {
        $links = @(Get-ChildItem -LiteralPath $target -Force -Recurse -Attributes ReparsePoint)
    }
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $links.Count) {
        throw "Refusing recursive cleanup containing filesystem links: $target"
    }
    $size = (Get-ChildItem -LiteralPath $target -Force -Recurse -File | Measure-Object Length -Sum).Sum
    # Android transform filenames exceed legacy Windows MAX_PATH limits.
    # The target is already checked against the absolute project boundary.
    $deletePath = if ($env:OS -eq 'Windows_NT') { '\\?\' + $target } else { $target }
    try {
        Remove-Item -LiteralPath $deletePath -Recurse -Force
    } catch {
        $cacheBoundary = (Join-Path $projectRoot '.pub-cache') + [IO.Path]::DirectorySeparatorChar
        if ($PruneUnusedPackages -and $target.StartsWith($cacheBoundary, [StringComparison]::OrdinalIgnoreCase)) {
            Write-Output "Kept a busy unused package cache: $relative"
            continue
        }
        throw
    }
    $removedBytes += $size
    Write-Output ("Removed {0}: {1:N1} MB" -f $relative, ($size / 1MB))
}
Write-Output ("Freed {0:N1} MB. Source, configuration, required Dart packages, account data, artifacts and backups are preserved." -f ($removedBytes / 1MB))
