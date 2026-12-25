@echo off
cd /d "%~dp0"
call "%~dp0_find_godot.cmd"
if errorlevel 1 goto no_godot
"%GODOT_EXE%" --path . res://tools/impact_ring_3d_demo.tscn
exit /b 0

:no_godot
pause
exit /b 1
