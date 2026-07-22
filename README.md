# OpenCode / Kilo-Code Machine Setup Guide

Automated installation and configuration guide for **OpenCode**, **Kilo-Code**, **Headroom AI**, and **RTK CLI**.

---

## ⚡ 1. Run the Setup Script

### 🪟 For Windows Users
Choose **one** of the options below:

- **Option 1 (Easiest)**: Double-click the **`setup.bat`** file in this folder.
- **Option 2 (PowerShell)**: Open **PowerShell** in this folder and run:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\install.ps1
  ```
  *(Or if execution policy is restricted, run: `Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process; .\install.ps1`)*

---

### 🍎 For macOS Users
Open **Terminal** in this folder and run:
```bash
./install.sh
```

---

### 🐧 For Linux Users
Open **Terminal** in this folder and run:
```bash
chmod +x install.sh
./install.sh
```

---

## 🚀 2. How to Start OpenCode / Kilo-Code

Once installation completes, launch the editor using **one** of the following commands:

### Standard Launch
```bash
opencode
```
*(or `kilo-code` if using Kilo-Code CLI)*

### Launch with Headroom AI Wrapper
```bash
headroom wrap opencode
```
*(or `headroom wrap kilo-code`)*

---

## ⚙️ 3. Post-Startup Configuration (In-Editor)

After starting OpenCode / Kilo-Code, configure your environment with these in-editor commands:

### Step 1: Connect Organization API Key
1. In the chat prompt, type `/connect` and press **Enter**.
2. Select **API Route** from the menu.
3. Paste the **API Key** provided by your organization.

### Step 2: Verify Headroom MCP Status
1. Type `/mcp` and press **Enter**.
2. Confirm that **Headroom** is active and connected.

### Step 3: Select Organization Paid Model
1. Type `/models` and press **Enter**.
2. Select **MiniMax-M3** (or your organization's designated paid model).

---

## 📦 What Gets Installed Automatically

1. **Python 3 & Pip** - Environment checked and configured.
2. **Rust & Cargo** - Installed via `rustup` (macOS/Linux) or `winget install Rustlang.Rustup` (Windows).
3. **Headroom AI** - Installed via `pip install "headroom-ai[all]"`.
4. **RTK CLI** - Installed via `cargo install rtk`.
5. **OpenCode / Kilo-Code CLI** - Installed via official installer.

---

## 💡 Troubleshooting & Environment Tips

- **Command Not Found Error after installation?**  
  Close your terminal/PowerShell window completely and open a new one so your operating system loads the updated `PATH` environment variables (`.cargo/bin` and `.opencode/bin`).
