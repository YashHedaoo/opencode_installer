# ==============================================================================
# OpenCode Setup Script for Windows (PowerShell) - Clean Log Output
# ==============================================================================
# Execution Order:
# 1. Environment & Privilege Check
# 2. Python 3 & Pip Verification
# 3. Rust Toolchain (winget install Rustlang.Rustup) & PATH Reloading
# 4. headroom-ai[all] Installation via pip
# 5. rtk Tool Installation via cargo
# 6. Verification of Installed Tools
# ==============================================================================

# Ensure TLS 1.2 / 1.3 are enabled for WebRequests in PowerShell
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
} catch {}

$ErrorActionPreference = "Stop"

function Write-Header {
    param ([string]$Message)
    Write-Host ""
    Write-Host "====================================================" -ForegroundColor Cyan
    Write-Host "  $Message" -ForegroundColor Cyan
    Write-Host "====================================================" -ForegroundColor Cyan
}

function Write-Info {
    param ([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor DarkCyan
}

function Write-Success {
    param ([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-Warning {
    param ([string]$Message)
    Write-Host "[WARNING] $Message" -ForegroundColor Yellow
}

function Write-Err {
    param ([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

# --- Step 1: OS & Environment Verification ---
Write-Header "Step 1: Verifying Windows Environment"
Write-Info "Running on OS: Windows ($([System.Environment]::OSVersion.VersionString))"

# --- Step 2: Check Python & Pip ---
Write-Header "Step 2: Checking Python & Pip"

$PythonCmd = $null
if (Get-Command python -ErrorAction SilentlyContinue) {
    $PythonCmd = "python"
} elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
    $PythonCmd = "python3"
}

if (-not $PythonCmd) {
    Write-Err "Python is not installed or not in PATH."
    Write-Info "Please install Python from https://www.python.org or run 'winget install Python.Python.3.11'"
    exit 1
}

$PyVer = & $PythonCmd --version
Write-Success "Found Python: $PyVer"

$PipAvailable = $false
try {
    & $PythonCmd -m pip --version | Out-Null
    $PipAvailable = $true
} catch {
    $PipAvailable = $false
}

if (-not $PipAvailable) {
    Write-Err "pip is not installed."
    Write-Info "Run '$PythonCmd -m ensurepip --upgrade' to install pip."
    exit 1
}

Write-Success "Pip is ready."

# --- Step 3: Install Rust Toolchain via Winget ---
Write-Header "Step 3: Installing Rust Toolchain (Rustlang.Rustup)"

$CargoAvailable = Get-Command cargo -ErrorAction SilentlyContinue

if ($CargoAvailable) {
    Write-Success "Rust toolchain is already installed: $(& rustc --version)"
} else {
    Write-Info "Installing Rust toolchain via winget (quiet mode)..."
    
    $WingetCmd = Get-Command winget -ErrorAction SilentlyContinue
    if ($WingetCmd) {
        try {
            cmd /c "winget install Rustlang.Rustup --accept-source-agreements --accept-package-agreements --silent >nul 2>&1"
            Write-Success "Winget Rustup installation completed."
        } catch {
            Write-Warning "Winget silent installation failed. Retrying..."
            winget install Rustlang.Rustup --accept-source-agreements --accept-package-agreements
        }
    } else {
        Write-Warning "Winget is not available on this machine. Falling back to rustup-init executable..."
        $RustupInitUrl = "https://win.rustup.rs/x86_64"
        $RustupInitPath = "$env:TEMP\rustup-init.exe"
        Invoke-WebRequest -Uri $RustupInitUrl -OutFile $RustupInitPath
        Start-Process -FilePath $RustupInitPath -ArgumentList "-y" -Wait -WindowStyle Hidden
    }

    # Refresh Environment PATH in current PowerShell session
    $UserPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
    $MachinePath = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $env:Path = "$UserPath;$MachinePath"

    $CargoBin = "$env:USERPROFILE\.cargo\bin"
    if ((Test-Path $CargoBin) -and ($env:Path -notlike "*$CargoBin*")) {
        $env:Path = "$CargoBin;$env:Path"
    }
}

# Verify cargo availability
if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
    $CargoBin = "$env:USERPROFILE\.cargo\bin"
    if (Test-Path "$CargoBin\cargo.exe") {
        $env:Path = "$CargoBin;$env:Path"
    } else {
        Write-Err "Cargo binary not found after Rust installation. Please restart your PowerShell terminal."
        exit 1
    }
}

Write-Success "Cargo environment loaded: $(cargo --version)"

# --- Step 4: Install headroom-ai[all] via pip ---
Write-Header "Step 4: Installing 'headroom-ai[all]' via pip"
Write-Info "Installing headroom-ai[all] package (quiet mode)..."

cmd /c "$PythonCmd -m pip install `"headroom-ai[all]`" -q >nul 2>&1"
if ($LASTEXITCODE -eq 0) {
    Write-Success "'headroom-ai[all]' installed successfully."
} else {
    Write-Err "Failed to install 'headroom-ai[all]' via pip."
    exit $LASTEXITCODE
}

# --- Step 5: Install rtk via cargo ---
Write-Header "Step 5: Installing 'rtk' via cargo"

# --- Pre-flight: Auto-detect proxy ---
Write-Info "Pre-flight: detecting proxy configuration..."

$HttpProxy = $env:HTTP_PROXY
$HttpsProxy = $env:HTTPS_PROXY

if (-not $HttpProxy -and -not $HttpsProxy) {
    try {
        $proxyReg = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
        if ($proxyReg.ProxyEnable -eq 1 -and $proxyReg.ProxyServer) {
            $winProxy = [string]$proxyReg.ProxyServer
            Write-Info "Detected Windows system proxy: $winProxy"
            if ($winProxy -match 'http=(?<h>[^;]+)') { $HttpProxy = "http://$($Matches.h)" }
            if ($winProxy -match 'https=(?<h>[^;]+)') { $HttpsProxy = "http://$($Matches.h)" }
            if (-not $HttpProxy -and -not $HttpsProxy -and $winProxy -notmatch '=') {
                $HttpProxy = "http://$winProxy"
                $HttpsProxy = "http://$winProxy"
            }
        }
    } catch {
        # Registry not readable; skip proxy auto-detect
    }
}

if ($HttpProxy -or $HttpsProxy) {
    Write-Info "Configuring cargo to use proxy..."
    $cargoDir = "$env:USERPROFILE\.cargo"
    if (-not (Test-Path $cargoDir)) { New-Item -Path $cargoDir -ItemType Directory -Force | Out-Null }
    $configPath = Join-Path $cargoDir "config.toml"
    $cfg = "[net]`ngit-fetch-with-cli = true`n"
    if ($HttpProxy)  { $cfg += "[http]`nproxy = `"$HttpProxy`"`n" }
    if ($HttpsProxy) { $cfg += "[https]`nproxy = `"$HttpsProxy`"`n" }
    Set-Content -Path $configPath -Value $cfg -Force
    Write-Success "Cargo proxy configuration written to $configPath"
} else {
    Write-Info "No proxy detected. If you are behind a corporate proxy, set:"
    Write-Info "  `$env:HTTPS_PROXY = 'http://your-proxy:8080'"
}

# --- Pre-flight: Test connectivity to crates.io ---
Write-Info "Pre-flight: testing crates.io reachability..."
$Reachable = $false
try {
    $resp = Invoke-WebRequest -Uri "https://crates.io" -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
    if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 500) { $Reachable = $true }
} catch { $Reachable = $false }

if ($Reachable) {
    Write-Success "crates.io is reachable."
} else {
    Write-Warning "Cannot reach crates.io directly. cargo install may fail."
    Write-Info "Will proceed anyway and surface detailed errors if cargo fails."
}

Write-Info "Installing rtk CLI via cargo (this may take a few minutes on first run)..."

$LogPath = Join-Path $env:TEMP "rtk-install.log"
cmd /c "cargo install rtk > `"$LogPath`" 2>&1"
if ($LASTEXITCODE -eq 0) {
    Write-Success "'rtk' installed successfully."
    Remove-Item $LogPath -ErrorAction SilentlyContinue
} else {
    Write-Err "Cargo install rtk failed (exit code $LASTEXITCODE)."
    if (Test-Path $LogPath) {
        Write-Host ""
        Write-Host "----- cargo output -----" -ForegroundColor DarkGray
        Get-Content $LogPath | ForEach-Object { Write-Host $_ -ForegroundColor DarkGray }
        Write-Host "-----------------------" -ForegroundColor DarkGray

        # --- Triage the error ---
        $logContent = Get-Content $LogPath -Raw -ErrorAction SilentlyContinue
        if ($logContent -match '(?i)failed to fetch|could not resolve|timeout|timed out') {
            Write-Warning "Detected: Network/DNS connectivity issue"
            Write-Info "Try: Test-Connection crates.io ; switch DNS to 8.8.8.8 / 1.1.1.1"
        } elseif ($logContent -match '(?i)ssl|schannel|certificate|tls|handshake') {
            Write-Warning "Detected: SSL/TLS or certificate issue"
            Write-Info "Try: verify system date/time is correct (Get-Date); ask IT to whitelist *.crates.io or import corp root CA"
        } elseif ($logContent -match '(?i)proxy|407|Proxy Authentication Required') {
            Write-Warning "Detected: Proxy authentication required"
            Write-Info "Try: `$env:HTTPS_PROXY = 'http://user:pass@proxy.corp:8080' then re-run"
        } else {
            Write-Info "Common causes:"
            Write-Info "  - No internet access or firewall blocking crates.io"
            Write-Info "  - Corporate proxy required (set HTTP_PROXY / HTTPS_PROXY env vars)"
            Write-Info "  - DNS resolution failure"
        }
    }
    Write-Info "Retry manually with: cargo install rtk"
    exit $LASTEXITCODE
}

# --- Step 6: Install opencode CLI ---
Write-Header "Step 6: Installing 'opencode' CLI"

if (Get-Command opencode -ErrorAction SilentlyContinue) {
    Write-Success "opencode already installed: $((Get-Command opencode).Source)"
} else {
    Write-Info "Installing opencode via official installer (https://opencode.ai/install)..."
    try {
        $installScript = Invoke-WebRequest -Uri "https://opencode.ai/install.ps1" -UseBasicParsing -ErrorAction Stop
        Invoke-Expression $installScript.Content
        Write-Success "opencode installation completed."

        # Refresh PATH to pick up newly installed binary
        $UserPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
        $MachinePath = [System.Environment]::GetEnvironmentVariable("Path", "Machine")
        $env:Path = "$UserPath;$MachinePath"
    } catch {
        Write-Err "Failed to install opencode: $_"
        Write-Info "Install manually: https://opencode.ai or 'npm install -g opencode-ai'"
        exit 1
    }
}

# Verify opencode is reachable after install
if (-not (Get-Command opencode -ErrorAction SilentlyContinue)) {
    $Candidate = "$env:USERPROFILE\.opencode\bin\opencode.exe"
    if (Test-Path $Candidate) {
        $env:Path = "$env:USERPROFILE\.opencode\bin;$env:Path"
    } else {
        Write-Warning "opencode binary not detected on PATH. You may need to restart PowerShell."
    }
}

# --- Step 7: Verification & Summary ---
Write-Header "Step 7: Verification & Summary"

Write-Host "Installation Summary:" -ForegroundColor White
Write-Host " - Python:   $(& $PythonCmd --version)"
Write-Host " - Rustc:    $(& rustc --version)"
Write-Host " - Cargo:    $(& cargo --version)"

if (Get-Command headroom -ErrorAction SilentlyContinue) {
    Write-Host " - Headroom: $(& headroom --version)"
} else {
    Write-Host " - Headroom: Installed via pip"
}

if (Get-Command rtk -ErrorAction SilentlyContinue) {
    Write-Host " - RTK CLI:  $(& rtk --version)"
} elseif (Test-Path "$env:USERPROFILE\.cargo\bin\rtk.exe") {
    Write-Host " - RTK CLI:  Installed at $env:USERPROFILE\.cargo\bin\rtk.exe"
} else {
    Write-Host " - RTK CLI:  Not found"
}

if (Get-Command opencode -ErrorAction SilentlyContinue) {
    Write-Host " - OpenCode: $(& opencode --version)"
} else {
    Write-Host " - OpenCode: Installed (may require new terminal session)"
}

Write-Header "Setup Completed Successfully!"
