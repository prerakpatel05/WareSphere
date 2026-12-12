@echo off
setlocal
cd /d "%~dp0"

set "TEMP=D:\WareSphereBuild\temp"
set "TMP=%TEMP%"
set "PUB_CACHE=D:\WareSphereBuild\pub-cache"
set "GRADLE_USER_HOME=D:\WareSphereBuild\gradle"
set "npm_config_cache=D:\WareSphereBuild\npm-cache"
set "LOG_DIR=D:\WareSphereBuild\logs"

for %%I in ("%TEMP%" "%PUB_CACHE%" "%GRADLE_USER_HOME%" "%npm_config_cache%" "%LOG_DIR%") do (
    if not exist "%%~I" mkdir "%%~I" || exit /b 1
)

rem Start local Node.js backend once if not already listening on 127.0.0.1:4000
if exist "%~dp0backend\node_modules" (
    powershell -NoProfile -Command "try { Invoke-WebRequest -UseBasicParsing http://127.0.0.1:4000/api/health -TimeoutSec 1 | Out-Null; exit 0 } catch { exit 1 }"
    if errorlevel 1 (
        echo Starting WareSphere backend on http://127.0.0.1:4000 ...
        start "WareSphere Backend" /min cmd /c "cd /d ""%~dp0backend"" && node src\server.js > ""%LOG_DIR%\backend.log"" 2>&1"
        ping -n 3 127.0.0.1 >nul
    ) else (
        echo WareSphere backend already running on http://127.0.0.1:4000.
    )
)

rem Ensure ADB daemon is up before setting reverse port forwarding
set "ADB_BIN=adb"
where adb >nul 2>nul || if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "ADB_BIN=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
"%ADB_BIN%" start-server >nul 2>nul
ping -n 3 127.0.0.1 >nul
"%ADB_BIN%" -s 790d2745 reverse tcp:4000 tcp:4000 >nul 2>nul

call flutter run -d 790d2745 %*
exit /b %ERRORLEVEL%
