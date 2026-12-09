@echo off
rem Shared Godot lookup for Preview_*.cmd / Run_Game.cmd.
rem Sets GODOT_EXE only, never launches anything.
rem Usage: call "%~dp0_find_godot.cmd"
rem Order: GODOT_EXE already set by the user -> repo root -> common install dirs.

if defined GODOT_EXE if exist "%GODOT_EXE%" exit /b 0
set "GODOT_EXE="

if exist "%~dp0Godot_v4.7.2-stable_win64.exe" set "GODOT_EXE=%~dp0Godot_v4.7.2-stable_win64.exe"
if not defined GODOT_EXE if exist "D:\Tools\Godot_v4.7.2-stable_win64.exe" set "GODOT_EXE=D:\Tools\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT_EXE if exist "C:\Tools\Godot_v4.7.2-stable_win64.exe" set "GODOT_EXE=C:\Tools\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT_EXE if exist "A:\MonsterDone_Godot\Godot_v4.7.2-stable_win64.exe" set "GODOT_EXE=A:\MonsterDone_Godot\Godot_v4.7.2-stable_win64.exe"

if defined GODOT_EXE exit /b 0
echo Godot 4.7.2 was not found.
echo Put Godot_v4.7.2-stable_win64.exe next to this file, or set GODOT_EXE.
exit /b 1
