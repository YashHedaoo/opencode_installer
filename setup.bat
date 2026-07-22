@echo off
REM ==============================================================================
REM OpenCode Windows Batch Launcher
REM ==============================================================================
echo Launching OpenCode Setup via PowerShell...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo OpenCode Setup encountered an error.
    pause
    exit /b %ERRORLEVEL%
)
echo.
echo OpenCode Setup completed successfully.
pause
