@echo off
rem Sets GODOT to the Godot 4.8 exe. Called by run_perf.bat and play.bat (they enable delayed expansion).
rem Order: GODOT variable, path saved last time, tools or repo folder, Downloads, Desktop
rem (each also one folder deep, e.g. an extracted zip), "godot" on PATH, then asks you.
set "SAVED=%~dp0godot_path.txt"
if not defined GODOT if exist "%SAVED%" (
  set /p GODOT=<"%SAVED%"
  if not exist "!GODOT!" set "GODOT="
)
if not defined GODOT call :search "%~dp0"
if not defined GODOT call :search "%~dp0..\"
if not defined GODOT call :search "%USERPROFILE%\Downloads\"
if not defined GODOT call :search "%USERPROFILE%\Desktop\"
if not defined GODOT (
  where godot >nul 2>&1 && set "GODOT=godot"
)
if not defined GODOT (
  echo Could not find Godot 4.8.
  echo Drag the Godot .exe file into this window, then press Enter:
  set /p GODOT=
  set "GODOT=!GODOT:"=!"
)
if not "%GODOT%"=="godot" if not exist "%GODOT%" (
  echo That file does not exist: %GODOT%
  exit /b 1
)
if not "%GODOT%"=="godot" > "%SAVED%" echo %GODOT%
echo Using Godot: %GODOT%
exit /b 0

:search
rem Look for Godot*_win64.exe (not the _console one) in %1 and one folder below it.
for %%f in ("%~1Godot*_win64.exe") do if not defined GODOT set "GODOT=%%~ff"
if defined GODOT exit /b 0
for /d %%d in ("%~1*") do (
  if not defined GODOT for %%f in ("%%~fd\Godot*_win64.exe") do if not defined GODOT set "GODOT=%%~ff"
)
exit /b 0
