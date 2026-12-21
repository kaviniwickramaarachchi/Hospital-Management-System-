@echo off
rem -------------------------------------------------------------------------
rem Starts a private MySQL server just for this project on 127.0.0.1:3307.
rem Data lives in backend\data\mysql. It does not touch the MySQL80 service.
rem Only reachable from this PC. Leave the window open; Ctrl+C to stop.
rem -------------------------------------------------------------------------
set "ROOT=%~dp0.."
set "MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin"
set "DATA=%ROOT%\backend\data\mysql"
if not exist "%DATA%\mysql" (
  echo Creating the project database folder...
  "%MYSQL_BIN%\mysqld.exe" --no-defaults --initialize-insecure "--datadir=%DATA%" --console || exit /b 1
)
echo Project MySQL running on 127.0.0.1:3307
"%MYSQL_BIN%\mysqld.exe" --no-defaults "--datadir=%DATA%" --port=3307 --bind-address=127.0.0.1 --mysqlx=OFF --log-bin-trust-function-creators=1 --console
