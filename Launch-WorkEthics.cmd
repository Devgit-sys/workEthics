@echo off
cd /d "%~dp0"
echo Starting WorkEthics...
echo.

:: Check for node_modules
if not exist "node_modules\" (
    echo node_modules not found. Running npm install...
    call npm install
)

:: Start the dev server in the background from the correct app folder
start "WorkEthics Dev Server" cmd /c "cd /d "%~dp0" && npm run dev"

:: Wait for server to start
timeout /t 5 /nobreak > nul

:: Open the installation page in the default browser
start "" http://localhost:5173/install.html

echo WorkEthics is now running at http://localhost:5173/
echo You can install the app from the browser or using the install page.
echo.
pause
