@echo off
rem Finds Java 21+ and sets JAVA_EXE and JAVA_HOME. Used by the other scripts.
set "JAVA_EXE="
for %%J in ("%JAVA_HOME%" "%ProgramFiles%\Android\Android Studio\jbr" "%LOCALAPPDATA%\Programs\Android Studio\jbr" "%ProgramFiles%\Java\jdk-21" "%ProgramFiles%\Eclipse Adoptium\jdk-21") do (
  if not defined JAVA_EXE if exist "%%~J\bin\java.exe" (
    "%%~J\bin\java.exe" -version 2>&1 | findstr /r /c:"version \"1\.[0-9]" /c:"version \"1[0-9][\.\"]" /c:"version \"20[\.\"]" >nul
    if errorlevel 1 (
      set "JAVA_EXE=%%~J\bin\java.exe"
      set "JAVA_HOME=%%~J"
    )
  )
)
if not defined JAVA_EXE (
  where java >nul 2>nul && (
    java -version 2>&1 | findstr /r /c:"version \"1\.[0-9]" /c:"version \"1[0-9][\.\"]" /c:"version \"20[\.\"]" >nul
    if errorlevel 1 set "JAVA_EXE=java"
  )
)
if not defined JAVA_EXE (
  echo.
  echo  Java 21 or newer was not found.
  echo  Install it from https://adoptium.net/temurin/releases/?version=21
  echo  or set JAVA_HOME to a JDK 21 folder, then try again.
  echo.
  exit /b 1
)
exit /b 0
