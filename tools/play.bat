@echo off
rem Double-click to play CAPERS. The menu lets you Host or Join and pick a level.
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
call "%~dp0find_godot.bat" || (pause & exit /b 1)
echo Preparing the project (first time can take a minute)...
"%GODOT%" --headless --path "%ROOT%\game" --import >nul 2>&1
start "" "%GODOT%" --path "%ROOT%\game"
