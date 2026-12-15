@echo off
rem CAPERS performance benchmark (target: 100+ FPS on an RTX 4060 laptop).
rem Double-click this file, or run:  tools\run_perf.bat [--duration=30] [--fullscreen] ...
rem Report: perf-results\latest.txt. Needs Godot 4.8: put the Godot .exe on PATH as "godot",
rem set the GODOT variable to its full path, or drop the .exe into this tools folder.
setlocal
set "ROOT=%~dp0.."
if not defined GODOT (
  for %%f in ("%~dp0Godot*.exe") do set "GODOT=%%f"
)
if not defined GODOT set "GODOT=godot"
"%GODOT%" --headless --path "%ROOT%\game" --import >nul 2>&1
"%GODOT%" --path "%ROOT%\game" res://tests/perf/perf_benchmark.tscn -- --out-dir="%ROOT%\perf-results" %*
set "CODE=%ERRORLEVEL%"
echo.
echo Report saved to %ROOT%\perf-results\latest.txt
pause
exit /b %CODE%
