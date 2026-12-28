@echo off
cd /d "%~dp0"
if exist "Godot.exe" (
  start "Ludhiana City Roads" "%~dp0Godot.exe" --path "%~dp0"
  exit /b
)
where godot.exe >nul 2>&1
if %errorlevel%==0 (
  start "Ludhiana City Roads" godot.exe --path "%~dp0"
  exit /b
)
echo Godot Engine 4.8 was not found.
echo Download the standard Godot Engine from https://godotengine.org/download/
echo In Godot Project Manager import the project.godot file in this folder and press F5.
echo You can also rename the Godot executable Godot.exe and place it here to use this launcher.
pause
