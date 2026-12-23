$ErrorActionPreference = "Stop"

$ScriptDir = $PSScriptRoot
$VenvPy = Join-Path $ScriptDir ".venv\Scripts\python.exe"
$FrontendDir = Join-Path $ScriptDir "frontend"
$NodeModulesDir = Join-Path $FrontendDir "node_modules"

if (-not (Test-Path $VenvPy) -or -not (Test-Path $NodeModulesDir)) {
    Write-Host "Project is not set up yet. Run 'powershell -ExecutionPolicy Bypass -File .\setup.ps1' first." -ForegroundColor Red
    exit 1
}

$NpmCmdObj = Get-Command npm.cmd -ErrorAction SilentlyContinue
if (-not $NpmCmdObj) {
    $NpmCmdObj = Get-Command npm -ErrorAction SilentlyContinue
}
if (-not $NpmCmdObj) {
    Write-Host "Error: npm was not found on PATH." -ForegroundColor Red
    exit 1
}
$NpmCmd = $NpmCmdObj.Source

function Stop-ProcessTree {
    param($Proc)
    if ($null -eq $Proc) { return }
    try {
        if (-not $Proc.HasExited) {
            & taskkill /PID $Proc.Id /T /F *> $null
        }
    } catch {
        try {
            if (-not $Proc.HasExited) {
                Stop-Process -Id $Proc.Id -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}

Write-Host "==> Starting Krypton..."
Write-Host "    Frontend:     http://localhost:5173"
Write-Host "    API docs:     http://localhost:8000/docs"
Write-Host "    Health check: http://localhost:8000/api/health"
Write-Host "    Press Ctrl+C to stop both servers."
Write-Host ""

$BackendProc = $null
$FrontendProc = $null

try {
    $BackendProc = Start-Process -FilePath $VenvPy `
        -ArgumentList @("-m", "uvicorn", "app.main:app", "--reload", "--host", "0.0.0.0", "--port", "8000") `
        -WorkingDirectory $ScriptDir `
        -NoNewWindow `
        -PassThru

    $FrontendProc = Start-Process -FilePath $NpmCmd `
        -ArgumentList @("run", "dev") `
        -WorkingDirectory $FrontendDir `
        -NoNewWindow `
        -PassThru

    while (-not $BackendProc.HasExited -and -not $FrontendProc.HasExited) {
        Start-Sleep -Milliseconds 300
    }
} finally {
    Write-Host ""
    Write-Host "==> Stopping Krypton..."
    Stop-ProcessTree $BackendProc
    Stop-ProcessTree $FrontendProc
}
