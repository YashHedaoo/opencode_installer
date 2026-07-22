#!/usr/bin/env bash

# ==============================================================================
# OpenCode Multi-Platform Setup Script (macOS & Linux)
# ==============================================================================
# Execution Order:
# 1. OS & Shell Detection
# 2. Python 3 & Pip Verification
# 3. Rust Toolchain (rustup & cargo) Installation & Environment PATH Reloading
# 4. headroom-ai[all] Package Installation via pip
# 5. rtk Tool Installation via cargo
# 6. Verification of Installed Tools
# ==============================================================================

set -e
set -u
set -o pipefail

# --- Color Formatting ---
BOLD='\033[1m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

print_header() {
    echo -e "\n${BOLD}${CYAN}====================================================${NC}"
    echo -e "${BOLD}${CYAN}  $1${NC}"
    echo -e "${BOLD}${CYAN}====================================================${NC}"
}

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# --- Step 1: Detect Operating System ---
print_header "Step 1: Detecting Operating System"

OS="$(uname -s)"
case "${OS}" in
    Linux*)     OS_TYPE="Linux";;
    Darwin*)    OS_TYPE="macOS";;
    CYGWIN*|MINGW*|MSYS*) OS_TYPE="Windows";;
    *)          OS_TYPE="UNKNOWN:${OS}"
esac

print_info "Detected OS: ${BOLD}${OS_TYPE}${NC}"

if [ "${OS_TYPE}" = "Windows" ]; then
    print_warning "Windows detected in bash environment. For native Windows setup, please run 'install.ps1' via PowerShell."
fi

# --- Step 2: Check Python & Pip ---
print_header "Step 2: Checking Python 3 and Pip"

PYTHON_CMD=""
if command -v python3 &>/dev/null; then
    PYTHON_CMD="python3"
elif command -v python &>/dev/null; then
    PYTHON_CMD="python"
fi

if [ -z "${PYTHON_CMD}" ]; then
    print_error "Python 3 is not installed or not in PATH."
    if [ "${OS_TYPE}" = "macOS" ]; then
        print_info "Install Python using Homebrew: 'brew install python'"
    else
        print_info "Install Python using package manager (e.g. 'sudo apt install python3 python3-pip')"
    fi
    exit 1
fi

PYTHON_VERSION="$(${PYTHON_CMD} --version)"
print_success "Found Python: ${PYTHON_VERSION}"

PIP_CMD=""
if ${PYTHON_CMD} -m pip --version &>/dev/null; then
    PIP_CMD="${PYTHON_CMD} -m pip"
elif command -v pip3 &>/dev/null; then
    PIP_CMD="pip3"
elif command -v pip &>/dev/null; then
    PIP_CMD="pip"
fi

if [ -z "${PIP_CMD}" ]; then
    print_error "pip is not installed."
    print_info "Please install pip for Python 3 ('python3 -m ensurepip --upgrade' or package manager)"
    exit 1
fi

print_success "Pip is ready: $($PIP_CMD --version)"

# --- Step 3: Install Rust & Cargo Toolchain ---
print_header "Step 3: Checking / Installing Rust Toolchain (rustup & cargo)"

if command -v cargo &>/dev/null && command -v rustc &>/dev/null; then
    print_success "Rust toolchain is already installed: $(rustc --version)"
else
    print_info "Rust is not found. Installing Rust toolchain via rustup..."
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y -q >/dev/null 2>&1
    
    # Reload environment PATH in current shell
    if [ -f "$HOME/.cargo/env" ]; then
        # shellcheck disable=SC1090
        source "$HOME/.cargo/env"
    fi
    export PATH="$HOME/.cargo/bin:$PATH"
fi

# Ensure cargo command is now available
if ! command -v cargo &>/dev/null; then
    if [ -f "$HOME/.cargo/bin/cargo" ]; then
        export PATH="$HOME/.cargo/bin:$PATH"
    else
        print_error "Cargo could not be found after rustup installation. Please restart your terminal."
        exit 1
    fi
fi

print_success "Cargo environment loaded: $(cargo --version)"

# --- Step 4: Install headroom-ai[all] via pip ---
print_header "Step 4: Installing 'headroom-ai[all]' via pip"

print_info "Installing headroom-ai[all] package..."

if ${PIP_CMD} install "headroom-ai[all]" &>/dev/null; then
    print_success "'headroom-ai[all]' installed successfully."
elif ${PIP_CMD} install "headroom-ai[all]" --break-system-packages &>/dev/null; then
    print_success "'headroom-ai[all]' installed successfully."
else
    print_error "Failed to install headroom-ai[all] via pip."
    ${PIP_CMD} install "headroom-ai[all]"
    exit 1
fi

# --- Step 5: Install rtk via cargo ---
print_header "Step 5: Installing 'rtk' via cargo"

# --- Pre-flight: Auto-detect proxy ---
print_info "Pre-flight: detecting proxy configuration..."

HTTP_PROXY_VAL="${HTTP_PROXY:-${http_proxy:-}}"
HTTPS_PROXY_VAL="${HTTPS_PROXY:-${https_proxy:-}}"

if [ -z "${HTTP_PROXY_VAL}" ] && [ -z "${HTTPS_PROXY_VAL}" ]; then
    # Try macOS system proxy via scutil
    if [ "${OS_TYPE}" = "macOS" ] && command -v scutil &>/dev/null; then
        MAC_PROXY="$(scutil --proxy 2>/dev/null | awk '/HTTPEnable : 1/ {flag=1} flag && /HTTPProxy :/ {print $3; exit}')"
        MAC_PROXY_PORT="$(scutil --proxy 2>/dev/null | awk '/HTTPPort :/ {print $3; exit}')"
        if [ -n "${MAC_PROXY}" ] && [ -n "${MAC_PROXY_PORT}" ]; then
            HTTP_PROXY_VAL="http://${MAC_PROXY}:${MAC_PROXY_PORT}"
            HTTPS_PROXY_VAL="http://${MAC_PROXY}:${MAC_PROXY_PORT}"
            print_info "Detected macOS system proxy: ${HTTP_PROXY_VAL}"
        fi
    fi
    # Try Linux GNOME proxy via gsettings
    if [ -z "${HTTP_PROXY_VAL}" ] && [ "${OS_TYPE}" = "Linux" ] && command -v gsettings &>/dev/null; then
        GNOME_PROXY="$(gsettings get org.gnome.system.proxy.http host 2>/dev/null | tr -d "'")"
        GNOME_PORT="$(gsettings get org.gnome.system.proxy.http port 2>/dev/null | tr -d "'")"
        GNOME_MODE="$(gsettings get org.gnome.system.proxy mode 2>/dev/null | tr -d "'")"
        if [ "${GNOME_MODE}" = "manual" ] && [ -n "${GNOME_PROXY}" ]; then
            HTTP_PROXY_VAL="http://${GNOME_PROXY}:${GNOME_PORT:-8080}"
            HTTPS_PROXY_VAL="${HTTP_PROXY_VAL}"
            print_info "Detected GNOME system proxy: ${HTTP_PROXY_VAL}"
        fi
    fi
fi

if [ -n "${HTTP_PROXY_VAL}" ] || [ -n "${HTTPS_PROXY_VAL}" ]; then
    print_info "Configuring cargo to use proxy..."
    mkdir -p "$HOME/.cargo"
    CARGO_CFG="$HOME/.cargo/config.toml"
    {
        echo "[net]"
        echo "git-fetch-with-cli = true"
        if [ -n "${HTTP_PROXY_VAL}" ]; then
            echo "[http]"
            echo "proxy = \"${HTTP_PROXY_VAL}\""
        fi
        if [ -n "${HTTPS_PROXY_VAL}" ]; then
            echo "[https]"
            echo "proxy = \"${HTTPS_PROXY_VAL}\""
        fi
    } > "${CARGO_CFG}"
    print_success "Cargo proxy configuration written to ${CARGO_CFG}"
else
    print_info "No proxy detected. If behind a corporate proxy, set before re-running:"
    print_info "  export HTTPS_PROXY=http://your-proxy:8080"
fi

# --- Pre-flight: Test connectivity to crates.io ---
print_info "Pre-flight: testing crates.io reachability..."
if curl -fsSL --max-time 10 -o /dev/null https://crates.io 2>/dev/null; then
    print_success "crates.io is reachable."
else
    print_warning "Cannot reach crates.io directly. cargo install may fail."
    print_info "Will proceed anyway and surface detailed errors if cargo fails."
fi

print_info "Installing rtk CLI via cargo (this may take a few minutes on first run)..."

LOG_FILE="$(mktemp -t rtk-install.XXXXXX.log)"
if cargo install rtk >"$LOG_FILE" 2>&1; then
    print_success "'rtk' installed successfully."
    rm -f "$LOG_FILE"
else
    print_error "Cargo install rtk failed."
    echo -e "${BOLD}----- cargo output -----${NC}"
    cat "$LOG_FILE"
    echo -e "${BOLD}-----------------------${NC}"

    # --- Triage the error ---
    if grep -qiE 'failed to fetch|could not resolve|timeout|timed out' "$LOG_FILE"; then
        print_warning "Detected: Network/DNS connectivity issue"
        print_info "Try: ping crates.io ; switch DNS to 8.8.8.8 / 1.1.1.1"
    elif grep -qiE 'ssl|schannel|certificate|tls|handshake' "$LOG_FILE"; then
        print_warning "Detected: SSL/TLS or certificate issue"
        print_info "Try: verify system date/time is correct; ask IT to whitelist *.crates.io or import corp root CA"
    elif grep -qiE 'proxy|407|Proxy Authentication' "$LOG_FILE"; then
        print_warning "Detected: Proxy authentication required"
        print_info "Try: export HTTPS_PROXY=http://user:pass@proxy.corp:8080 then re-run"
    else
        print_info "Common causes:"
        print_info "  - No internet access or firewall blocking crates.io"
        print_info "  - Corporate proxy required (set HTTP_PROXY / HTTPS_PROXY env vars)"
        print_info "  - DNS resolution failure"
    fi

    rm -f "$LOG_FILE"
    print_info "Retry manually with: cargo install rtk"
    exit 1
fi

# --- Step 6: Install opencode CLI ---
print_header "Step 6: Installing 'opencode' CLI"

OPENCODE_BIN=""
if command -v opencode &>/dev/null; then
    OPENCODE_BIN="$(command -v opencode)"
    print_success "opencode already installed: ${OPENCODE_BIN}"
else
    print_info "Installing opencode via official installer (https://opencode.ai/install)..."
    if curl -fsSL https://opencode.ai/install | bash &>/dev/null; then
        print_success "opencode installed successfully."
        # Common install locations used by the official installer
        for candidate in "$HOME/.opencode/bin/opencode" "$HOME/.local/bin/opencode" "/usr/local/bin/opencode"; do
            if [ -x "$candidate" ]; then
                OPENCODE_BIN="$candidate"
                break
            fi
        done
        # Fall back to PATH lookup
        if [ -z "$OPENCODE_BIN" ] && command -v opencode &>/dev/null; then
            OPENCODE_BIN="$(command -v opencode)"
        fi
    else
        print_error "Failed to install opencode via official installer."
        print_info "Install manually: https://opencode.ai or 'npm install -g opencode-ai'"
        exit 1
    fi
fi

# --- Step 7: Verification & Summary ---
print_header "Step 7: Setup Verification & Status"

echo -e "${BOLD}Installation Summary:${NC}"

echo -n " - Python:   "
${PYTHON_CMD} --version 2>/dev/null || echo "Not found"

echo -n " - Rustc:    "
rustc --version 2>/dev/null || echo "Not found"

echo -n " - Cargo:    "
cargo --version 2>/dev/null || echo "Not found"

echo -n " - Headroom: "
if command -v headroom &>/dev/null; then
    headroom --version 2>/dev/null || echo "Installed"
else
    echo "Installed via pip"
fi

echo -n " - RTK CLI:  "
if command -v rtk &>/dev/null; then
    rtk --version 2>/dev/null || echo "Installed"
elif [ -f "$HOME/.cargo/bin/rtk" ]; then
    echo "Installed ($HOME/.cargo/bin/rtk)"
else
    echo "Not found"
fi

echo -n " - OpenCode: "
if command -v opencode &>/dev/null; then
    opencode --version 2>/dev/null || echo "Installed"
elif [ -n "${OPENCODE_BIN:-}" ] && [ -x "${OPENCODE_BIN}" ]; then
    echo "Installed (${OPENCODE_BIN})"
else
    echo "Not found"
fi

print_header "Setup Completed Successfully!"
