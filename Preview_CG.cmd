@echo off
cd /d "%~dp0"
call "%~dp0_find_godot.cmd"
if errorlevel 1 goto no_godot
"%GODOT_EXE%" --headless --import --path .
if errorlevel 1 exit /b 1
"%GODOT_EXE%" --path . res://scenes/opening_film.tscn
exit /b 0

:no_godot
pause
exit /b 1
