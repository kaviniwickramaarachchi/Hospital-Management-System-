@echo off
rem -------------------------------------------------------------------------
rem One-click run for the Hospital Management System (used by Android Studio's Run button).
rem   - starts the project database and the server on http://localhost:8080 (if not already running)
rem   - opens http://localhost:8080 in your normal Chrome window (not developer / debug mode)
rem The server runs in this window. Stop it with the red Stop square in Android Studio (or Ctrl+C).
rem -------------------------------------------------------------------------
setlocal
set "SCRIPTS=%~dp0"

netstat -an | findstr /r /c:"TCP *0\.0\.0\.0:8080 .*LISTENING" /c:"TCP *\[::\]:8080 .*LISTENING" >nul && (
  echo The server is already running. Opening http://localhost:8080 in Chrome...
  powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPTS%open-hms-browser.ps1"
  exit /b 0
)

echo Starting the hospital system. Chrome opens by itself when the server is ready...
start "" /b powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%SCRIPTS%open-hms-browser.ps1"
call "%SCRIPTS%start-backend.bat"