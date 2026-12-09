@echo off
cd /d "%~dp0"
call "%~dp0_find_godot.cmd"
if errorlevel 1 goto no_godot
@echo Preparing project assets. The first run may take about one minute...
"%GODOT_EXE%" --headless --import --path .
if errorlevel 1 goto import_failed
"%GODOT_EXE%" --path .
exit /b 0

:import_failed
echo Asset import failed. Open Open_Editor.cmd to view the error.
pause
exit /b 1

:no_godot
pause
exit /b 1
