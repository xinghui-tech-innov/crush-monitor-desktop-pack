@echo off
setlocal
rem CrushMonitor launcher (Windows)

set "HERE=%~dp0"
set "APP=%HERE%app"
set "NODE=%HERE%node.exe"
set "PORT=3178"

rem already running? just open the page
curl -s -o nul --max-time 2 "http://127.0.0.1:%PORT%/api/health" >nul 2>&1
if not errorlevel 1 (
  start "" "http://127.0.0.1:%PORT%/"
  exit /b 0
)

if not exist "%NODE%" (
  echo node.exe not found: %NODE%
  pause
  exit /b 1
)

set "CRUSH_CONFIG_PATH=%APPDATA%\CrushMonitor\model.json"
if not exist "%APPDATA%\CrushMonitor" mkdir "%APPDATA%\CrushMonitor"
set "CRUSH_OPEN_BROWSER=1"

cd /d "%APP%"
"%NODE%" node_modules\tsx\dist\cli.mjs server\index.ts
if errorlevel 1 pause
