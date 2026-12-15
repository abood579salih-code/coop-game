@echo off
rem CAPERS performance benchmark (target: 100+ FPS on an RTX 4060 laptop).
rem Double-click this file, or run:  tools\run_perf.bat [--duration=30] [--fullscreen] ...
rem Finds Godot by itself (see find_godot.bat). Report: perf-results\latest.txt.
setlocal EnableDelayedExpansion
set "ROOT=%~dp0.."
call "%~dp0find_godot.bat" || (pause & exit /b 1)
echo Preparing the project (first time can take a minute)...
"%GODOT%" --headless --path "%ROOT%\game" --import >nul 2>&1
echo Running the benchmark. Don't touch the mouse or keyboard until it finishes.
"%GODOT%" --path "%ROOT%\game" res://tests/perf/perf_benchmark.tscn -- --out-dir="%ROOT%\perf-results" %*
set "CODE=%ERRORLEVEL%"
echo.
if exist "%ROOT%\perf-results\latest.txt" type "%ROOT%\perf-results\latest.txt"
echo.
echo Report saved to %ROOT%\perf-results\latest.txt
pause
exit /b %CODE%
