$ErrorActionPreference = 'Stop'
$origin = 'http://127.0.0.1:8000'
$stateDir = Join-Path $env:LOCALAPPDATA 'Questify'
$cluster = Join-Path $stateDir 'pgdata'
$pgCtl = 'C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe'
$python = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'

function Test-Questify {
    try {
        $health = Invoke-RestMethod "$origin/api/v1/health" -TimeoutSec 2
        if ($health.status -ne 'ok') { return $false }
        $schema = Invoke-RestMethod "$origin/openapi.json" -TimeoutSec 2
        return $null -ne $schema.paths.'/api/v1/users/login'
    } catch { return $false }
}

$mutex = New-Object System.Threading.Mutex($false, 'Local\QuestifyStartLocal')
try {
    try { $locked = $mutex.WaitOne(60000) }
    catch [System.Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw 'Another Questify startup is still in progress.' }
    if (-not (Test-Path (Join-Path $cluster 'PG_VERSION'))) { throw "Database missing at $cluster" }
    & (Join-Path (Split-Path $pgCtl) 'pg_isready.exe') -q -h 127.0.0.1 -p 55432 -d questify -U questify
    if ($LASTEXITCODE -ne 0) {
        & $pgCtl start -w -D $cluster -l (Join-Path $stateDir 'postgres.log')
        if ($LASTEXITCODE -ne 0) { throw "Database startup failed. See $stateDir\postgres.log" }
    }
    if (Test-Questify) { return }
    $server = Start-Process -FilePath $python -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru `
        -ArgumentList '-m','uvicorn','app.main:app','--host','127.0.0.1','--port','8000' `
        -RedirectStandardOutput (Join-Path $stateDir 'api.log') -RedirectStandardError (Join-Path $stateDir 'api-error.log')
    for ($attempt = 0; $attempt -lt 45; $attempt++) {
        if (Test-Questify) { return }
        if ($server.HasExited) { break }
        Start-Sleep -Milliseconds 500
    }
    throw "Questify startup failed. See $stateDir\api-error.log"
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
