@echo off
rem -------------------------------------------------------------------------
rem Starts the Spring Boot backend on http://localhost:8080
rem   - Needs Java 21 or newer. Uses JAVA_HOME, then Android Studio's built-in
rem     Java (jbr), then java on PATH.
rem   - Uses backend\target\hms-backend-1.0.0.jar if you rebuilt the backend,
rem     otherwise the ready-made dist\hms-backend-1.0.0.jar.
rem   - Database settings: backend\src\main\resources\application.properties
rem     (or the environment variables DB_URL, DB_USER, DB_PASSWORD).
rem Leave this window open while you use the system. Close it (or Ctrl+C) to stop.
rem -------------------------------------------------------------------------
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
netstat -an | findstr /r /c:"TCP *0\.0\.0\.0:8080 .*LISTENING" /c:"TCP *\[::\]:8080 .*LISTENING" >nul && (
  echo.
  echo  The backend is already running at http://localhost:8080
  echo  Nothing to do: just run "2. Flutter app" or open http://localhost:8080.
  echo  To restart it, stop the other backend window first, then run this again.
  echo.
  exit /b 0
)
call "%~dp0finish-setup.bat" || exit /b 1
call "%~dp0find-java.bat" || exit /b 1

set "JAR=%ROOT%\backend\target\hms-backend-1.0.0.jar"
if not exist "%JAR%" set "JAR=%ROOT%\dist\hms-backend-1.0.0.jar"
if not exist "%JAR%" (
  echo No backend jar found. Building it now with the Maven wrapper...
  call "%~dp0rebuild-backend.bat" || exit /b 1
  set "JAR=%ROOT%\backend\target\hms-backend-1.0.0.jar"
)

rem If this PC uses the project's own MySQL (scripts\start-local-mysql.bat, port 3307),
rem start it when needed and point the backend at it.
if not defined DB_URL if exist "%ROOT%\backend\data\mysql\mysql" (
  netstat -an | findstr /c:"127.0.0.1:3307" | findstr LISTENING >nul || (
    echo Starting the project MySQL on port 3307...
    start "Project MySQL (port 3307)" /min cmd /c ""%~dp0start-local-mysql.bat""
    timeout /t 8 /nobreak >nul
  )
  set "DB_URL=jdbc:mysql://127.0.0.1:3307/hms?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=Asia/Colombo&createDatabaseIfNotExist=true"
)

rem Payment settings (PayHere keys etc.) come from the .env file in the project folder, if it exists.
rem Only the payment lines are read, so a copied .env.example can never change the database login.
if exist "%ROOT%\.env" for /f "usebackq eol=# tokens=1,* delims==" %%A in (`findstr /b /i /c:"PAYHERE_" /c:"PAYMENT_" /c:"HMS_PUBLIC_URL" "%ROOT%\.env"`) do set "%%A=%%B"
rem Use the settings file from the source folder, so editing application.properties works without a rebuild
set "PROPS=%ROOT%\backend\src\main\resources\application.properties"
set "PROPS=%PROPS:\=/%"
if not exist "%ROOT%\backend\data" mkdir "%ROOT%\backend\data"
rem Serve the latest Flutter web build (frontend\build\web) on port 8080, falling back to the copy inside the jar
set "WEB=%ROOT%\frontend\build\web\"
set "WEB=%WEB:\=/%"
set "STATIC=classpath:/static/"
if exist "%ROOT%\frontend\build\web\index.html" set "STATIC=file:%WEB%,classpath:/static/"
pushd "%ROOT%\backend"
echo Starting backend with "!JAVA_EXE!"
echo When you see "Started HmsApplication", open http://localhost:8080
"!JAVA_EXE!" -jar "%JAR%" --spring.config.additional-location="optional:file:%PROPS%" --spring.web.resources.static-locations="%STATIC%"
popd
