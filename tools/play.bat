@echo off
rem Double-click to play CAPERS. Boots into the title screen, then Host or Join, lobby, and the heist.
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
call "%~dp0find_godot.bat" || (pause & exit /b 1)
echo Preparing the project (first time can take a minute)...
"%GODOT%" --headless --path "%ROOT%\game" --import >nul 2>&1
start "" "%GODOT%" --path "%ROOT%\game"
