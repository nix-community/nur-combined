@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
if exist "%SCRIPT_DIR%iis-honeypot.py" (
  python "%SCRIPT_DIR%iis-honeypot.py" %*
) else if exist "%SCRIPT_DIR%..\iis-honeypot.py" (
  python "%SCRIPT_DIR%..\iis-honeypot.py" %*
) else (
  python iis-honeypot.py %*
)
exit /b %ERRORLEVEL%
