# Starts local development services without opening additional terminal windows.
$projectRoot = Split-Path $PSScriptRoot -Parent
Set-Location $projectRoot
New-Item -ItemType Directory -Force (Join-Path $projectRoot 'build') | Out-Null
$processes = @()
function Test-LocalPort([int]$Port) {
    $client = [Net.Sockets.TcpClient]::new()
    try { $task = $client.ConnectAsync('127.0.0.1', $Port); return $task.Wait(700) -and $client.Connected } catch { return $false } finally { $client.Dispose() }
}
if (-not (Test-LocalPort 4400)) {
    $scriptPath = Join-Path $PSScriptRoot 'start_emulators.ps1'
    $process = Start-Process -FilePath powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $scriptPath + '"')) -WorkingDirectory $projectRoot -RedirectStandardOutput (Join-Path $projectRoot 'build/emulators.stdout.log') -RedirectStandardError (Join-Path $projectRoot 'build/emulators.stderr.log') -PassThru
    $processes += @{service='emulators';pid=$process.Id;startedAt=$process.StartTime.ToUniversalTime().ToString('o')}
}
if (-not (Test-LocalPort 4173)) {
    $serverPath = Join-Path $PSScriptRoot 'serve_preview.mjs'
    $process = Start-Process -FilePath node.exe -WindowStyle Hidden -ArgumentList @(('"' + $serverPath + '"')) -WorkingDirectory $projectRoot -RedirectStandardOutput (Join-Path $projectRoot 'build/preview.stdout.log') -RedirectStandardError (Join-Path $projectRoot 'build/preview.stderr.log') -PassThru
    $processes += @{service='preview';pid=$process.Id;startedAt=$process.StartTime.ToUniversalTime().ToString('o')}
}
if($processes.Count -gt 0){$processes | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $projectRoot 'build/dev-services.json') -Encoding UTF8}
Write-Output 'Local services starting. Logs: build/emulators.stdout.log and build/preview.stdout.log'
