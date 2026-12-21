@echo off
rem Builds the Flutter web app, bundles it into the Spring Boot jar, and builds the jar.
setlocal
set ROOT=%~dp0..
pushd "%ROOT%\frontend" || exit /b 1
call flutter pub get || exit /b 1
call flutter build web --release --no-web-resources-cdn || exit /b 1
if exist "%ROOT%\backend\src\main\resources\static" rmdir /s /q "%ROOT%\backend\src\main\resources\static"
xcopy /e /i /q build\web "%ROOT%\backend\src\main\resources\static" >nul
popd
call "%~dp0find-java.bat" || exit /b 1
pushd "%ROOT%\backend" || exit /b 1
call mvnw.cmd -q -DskipTests package || exit /b 1
popd
echo Built backend\target\hms-backend-1.0.0.jar. Start it with scripts\start-backend.bat
