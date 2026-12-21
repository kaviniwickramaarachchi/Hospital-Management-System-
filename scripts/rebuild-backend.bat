@echo off
rem Rebuilds the backend jar after you change Java code. Needs internet the first time
rem (the Maven wrapper downloads Maven and the libraries). No Maven install needed.
setlocal
set "ROOT=%~dp0.."
call "%~dp0finish-setup.bat" || exit /b 1
call "%~dp0find-java.bat" || exit /b 1
pushd "%ROOT%\backend"
call mvnw.cmd -q -DskipTests package
set ERR=%ERRORLEVEL%
popd
if not "%ERR%"=="0" (echo Build failed. & exit /b %ERR%)
echo Built backend\target\hms-backend-1.0.0.jar
