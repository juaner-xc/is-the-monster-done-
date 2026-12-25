@echo off
cd /d "%~dp0"
call "%~dp0_find_godot.cmd"
if errorlevel 1 exit /b 1
start "" "%GODOT_EXE%" --path . --script res://tools/preview_snow_npc_dialogue.gd
