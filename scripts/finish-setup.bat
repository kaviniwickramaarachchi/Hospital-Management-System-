@echo off
rem -------------------------------------------------------------------------
rem One-time setup after copying the project to this PC.
rem  1. Joins dist\parts\*.part0-4 into dist\hms-backend-1.0.0.jar
rem     (the ready-made backend, split only so it could be copied over).
rem  2. Restores backend\.mvn\wrapper\maven-wrapper.properties, which the
rem     Maven wrapper (mvnw.cmd) needs to rebuild the backend.
rem Safe to run more than once. start-backend.bat runs it for you.
rem -------------------------------------------------------------------------
setlocal
set "ROOT=%~dp0.."
set "P=%ROOT%\dist\parts\hms-backend-1.0.0.jar.part"
if not exist "%ROOT%\dist\hms-backend-1.0.0.jar" if exist "%P%0" (
  echo Joining the backend jar...
  copy /b "%P%0"+"%P%1"+"%P%2"+"%P%3"+"%P%4" "%ROOT%\dist\hms-backend-1.0.0.jar" >nul || (echo Could not join the jar. & exit /b 1)
  echo Created dist\hms-backend-1.0.0.jar
)
if not exist "%ROOT%\backend\.mvn\wrapper\maven-wrapper.properties" if exist "%ROOT%\backend\maven-wrapper.properties" (
  if not exist "%ROOT%\backend\.mvn\wrapper" mkdir "%ROOT%\backend\.mvn\wrapper"
  copy /y "%ROOT%\backend\maven-wrapper.properties" "%ROOT%\backend\.mvn\wrapper\maven-wrapper.properties" >nul
  echo Restored backend\.mvn\wrapper\maven-wrapper.properties
)
exit /b 0
