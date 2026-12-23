[CmdletBinding()]
param(
    [switch]$Start
)

$ErrorActionPreference = "Stop"

$ScriptDir = $PSScriptRoot
$VenvDir = Join-Path $ScriptDir ".venv"
$VenvPy = Join-Path $VenvDir "Scripts\python.exe"
$RequirementsPath = Join-Path $ScriptDir "requirements.txt"
$EnvExample = Join-Path $ScriptDir ".env.example"
$EnvFile = Join-Path $ScriptDir ".env"
$FrontendDir = Join-Path $ScriptDir "frontend"

Write-Host "==> Krypton setup (Windows)"

function Test-PythonCandidate {
    param(
        [string]$Exe,
        [string[]]$PyArgs
    )
    if (-not (Get-Command $Exe -ErrorAction SilentlyContinue)) {
        return $null
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $Exe @PyArgs -c "import sys; print(f'{sys.version_info[0]}.{sys.version_info[1]}'); sys.exit(0 if sys.version_info >= (3, 11) else 1)" 2>$null
        $code = $LASTEXITCODE
    } catch {
        $code = 1
        $output = $null
    } finally {
        $ErrorActionPreference = $prev
    }
    if ($code -eq 0 -and $output) {
        $versionText = ($output | Select-Object -Last 1).ToString().Trim()
        return [pscustomobject]@{
            Exe     = $Exe
            Args    = $PyArgs
            Version = $versionText
        }
    }
    return $null
}

# 1. Find Python 3.11+ (prefer 3.11/3.12 for best wheel compatibility)
$candidates = @(
    @{ Exe = "py";      Args = @("-3.11") },
    @{ Exe = "py";      Args = @("-3.12") },
    @{ Exe = "py";      Args = @("-3.13") },
    @{ Exe = "py";      Args = @("-3")    },
    @{ Exe = "python";  Args = @()        },
    @{ Exe = "python3"; Args = @()        }
)

$Python = $null
foreach ($c in $candidates) {
    $found = Test-PythonCandidate -Exe $c.Exe -PyArgs $c.Args
    if ($found) {
        $Python = $found
        break
    }
}

if (-not $Python) {
    Write-Host "Error: Python 3.11+ is required but was not found on PATH." -ForegroundColor Red
    Write-Host "Install Python 3.12 with winget or from https://www.python.org/downloads/:" -ForegroundColor Yellow
    Write-Host "  winget install Python.Python.3.12"
    exit 1
}

$pyArgs = $Python.Args
$pyMinor = [int]($Python.Version.Split(".")[1])
Write-Host "    Using Python $($Python.Version) ($($Python.Exe) $($pyArgs -join ' '))"
if ($pyMinor -ge 14) {
    Write-Host "    Note: Python 3.11 or 3.12 is recommended for best package compatibility." -ForegroundColor Yellow
}

# Verify venv support
& $Python.Exe @pyArgs -c "import venv, ensurepip" *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error: Python venv support (ensurepip) is missing." -ForegroundColor Red
    Write-Host "Reinstall Python with pip/venv enabled (e.g., winget install Python.Python.3.12)."
    exit 1
}

# 2. Check Node.js and npm
$NodeCmd = Get-Command node -ErrorAction SilentlyContinue
$NpmCmdObj = Get-Command npm.cmd -ErrorAction SilentlyContinue
if (-not $NpmCmdObj) {
    $NpmCmdObj = Get-Command npm -ErrorAction SilentlyContinue
}
if (-not $NodeCmd -or -not $NpmCmdObj) {
    Write-Host "Error: Node.js (20+) and npm are required but were not found on PATH." -ForegroundColor Red
    Write-Host "Install Node.js LTS with winget or from https://nodejs.org/:" -ForegroundColor Yellow
    Write-Host "  winget install OpenJS.NodeJS.LTS"
    exit 1
}

$NpmCmd = $NpmCmdObj.Source
$NodeVersion = (& $NodeCmd.Source --version).Trim()
$NodeMajor = [int]((& $NodeCmd.Source -p "process.versions.node.split('.')[0]").Trim())
$NpmVersion = (& $NpmCmd --version).Trim()
Write-Host "    Using Node.js $NodeVersion and npm $NpmVersion"
if ($NodeMajor -lt 20) {
    Write-Host "    Warning: Node.js 20+ is recommended (found $NodeVersion)." -ForegroundColor Yellow
}

# 3. Create or repair root .venv
if (Test-Path $VenvDir) {
    $venvOk = $false
    if (Test-Path $VenvPy) {
        & $VenvPy -c "import sys" *> $null
        if ($LASTEXITCODE -eq 0) {
            $venvOk = $true
        }
    }
    if (-not $venvOk) {
        Write-Host "==> Existing .venv looks broken; recreating..."
        Remove-Item -Recurse -Force $VenvDir
    }
}

if (-not (Test-Path $VenvDir)) {
    Write-Host "==> Creating virtual environment at .venv..."
    & $Python.Exe @pyArgs -m venv $VenvDir
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to create virtual environment at .venv."
    }
} else {
    Write-Host "==> Reusing existing .venv"
}

# 4. Install backend dependencies
Write-Host "==> Installing backend dependencies..."
& $VenvPy -m pip install --disable-pip-version-check --upgrade pip
if ($LASTEXITCODE -ne 0) {
    throw "Failed to upgrade pip."
}

& $VenvPy -m pip install --disable-pip-version-check -r $RequirementsPath
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "Error: Failed to install Python dependencies from requirements.txt." -ForegroundColor Red
    if ($pyMinor -ge 14) {
        Write-Host "Tip: Python $($Python.Version) may lack prebuilt wheels for pinned packages (e.g., bcrypt==4.0.1)." -ForegroundColor Yellow
        Write-Host "     Install Python 3.12 (winget install Python.Python.3.12) and re-run setup." -ForegroundColor Yellow
    }
    exit 1
}

# 5. Create .env from .env.example (never overwrite existing .env)
if (-not (Test-Path $EnvFile)) {
    Write-Host "==> Creating .env from .env.example with a generated SECRET_KEY..."
    Copy-Item -LiteralPath $EnvExample -Destination $EnvFile
    $pySnippet = @'
from pathlib import Path
import secrets
import sys

env_path = Path(sys.argv[1])
text = env_path.read_text(encoding="utf-8")
placeholder = "SECRET_KEY=replace-with-a-random-secret"
new_line = f"SECRET_KEY={secrets.token_hex(32)}"
if placeholder in text:
    text = text.replace(placeholder, new_line, 1)
env_path.write_text(text, encoding="utf-8")
'@
    & $VenvPy -c $pySnippet $EnvFile
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to generate SECRET_KEY in .env."
    }
} else {
    Write-Host "==> Keeping existing .env"
}

# 6. Install frontend dependencies
Write-Host "==> Installing frontend dependencies..."
Push-Location $FrontendDir
try {
    & $NpmCmd install --no-audit --no-fund
    if ($LASTEXITCODE -ne 0) {
        throw "npm install failed in frontend/."
    }
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "Setup complete!" -ForegroundColor Green
Write-Host "  Frontend:     http://localhost:5173"
Write-Host "  API docs:     http://localhost:8000/docs"
Write-Host "  Health check: http://localhost:8000/api/health"
Write-Host ""
Write-Host "Optional: add GEMINI_API_KEY in .env to enable AI summaries, insights, gaps, and topics."

if ($Start) {
    Write-Host ""
    & (Join-Path $ScriptDir "start.ps1")
    exit $LASTEXITCODE
}

Write-Host "Start the app anytime with: powershell -ExecutionPolicy Bypass -File .\start.ps1"
