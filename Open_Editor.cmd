@echo off
cd /d "%~dp0"
rem 依次尝试：仓库自带 → 本机常用安装位 → 旧的 A 盘便携位
set "GODOT_EXE="
for %%P in (
  "%~dp0Godot_v4.7.2-stable_win64.exe"
  "D:\Tools\Godot_v4.7.2-stable_win64.exe"
  "C:\Tools\Godot_v4.7.2-stable_win64.exe"
  "A:\MonsterDone_Godot\Godot_v4.7.2-stable_win64.exe"
) do (
  if not defined GODOT_EXE if exist %%P set "GODOT_EXE=%%~P"
)
if defined GODOT_EXE (
  "%GODOT_EXE%" --editor --path "%~dp0"
  exit /b
)
echo Godot 4.7.2 was not found.
echo Put Godot_v4.7.2-stable_win64.exe next to this file, or set GODOT_EXE.
pause
