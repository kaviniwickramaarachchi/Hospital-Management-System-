@echo off
rem -------------------------------------------------------------------------
rem Starts the whole hospital system: the project database, then the server.
rem Each opens in its own window; keep both open. Then visit http://localhost:8080
rem -------------------------------------------------------------------------
set "SCRIPTS=%~dp0"

powershell -NoProfile -Command "if ((Test-NetConnection 127.0.0.1 -Port 3307 -WarningAction SilentlyContinue).TcpTestSucceeded) { exit 0 } else { exit 1 }" >nul 2>nul
if errorlevel 1 (
  echo Starting the database...
  start "HMS Database (keep open)" cmd /k ""%SCRIPTS%start-local-mysql.bat""
) else (
  echo The database is already running.
)

echo Waiting for the database...
for /l %%i in (1,1,60) do (
  powershell -NoProfile -Command "if ((Test-NetConnection 127.0.0.1 -Port 3307 -WarningAction SilentlyContinue).TcpTestSucceeded) { exit 0 } else { exit 1 }" >nul 2>nul && goto db_ready
  timeout /t 2 /nobreak >nul
)
echo The database did not start. Check the "HMS Database" window.
pause
exit /b 1

:db_ready
powershell -NoProfile -Command "if ((Test-NetConnection 127.0.0.1 -Port 8080 -WarningAction SilentlyContinue).TcpTestSucceeded) { exit 0 } else { exit 1 }" >nul 2>nul
if not errorlevel 1 (
  echo The server is already running: http://localhost:8080
  exit /b 0
)
echo Starting the server...
start "HMS Server (keep open)" cmd /k ""%SCRIPTS%start-backend.bat""
echo.
echo Give it about 30 seconds, then open http://localhost:8080
