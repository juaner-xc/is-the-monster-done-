@echo off
cd /d "%~dp0"
call "%~dp0_find_godot.cmd"
if errorlevel 1 goto no_godot
"%GODOT_EXE%" --path . res://scenes/hero_film.tscn
exit /b 0

:no_godot
pause
exit /b 1
