@echo off
rem Daily MySQL backup, keeps the last 14. Schedule with Windows Task Scheduler. Needs mysqldump on PATH.
setlocal
set ROOT=%~dp0..
if "%DB_USER%"=="" set DB_USER=hms
if "%DB_PASSWORD%"=="" set DB_PASSWORD=hms_password
if not exist "%ROOT%\backups" mkdir "%ROOT%\backups"
for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd_HHmm"') do set STAMP=%%i
set MYSQL_PWD=%DB_PASSWORD%
mysqldump -u %DB_USER% --single-transaction --routines --triggers --no-tablespaces hms > "%ROOT%\backups\hms_%STAMP%.sql" || exit /b 1
powershell -NoProfile -Command "Get-ChildItem '%ROOT%\backups\hms_*.sql' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 14 | Remove-Item"
echo Backup written: backups\hms_%STAMP%.sql
