@echo off
setlocal
cd /d "%~dp0"
set "APPDATA=%~dp0backups\final_boss_preview_profile"
if not exist "%APPDATA%" mkdir "%APPDATA%"
echo.
echo Final Boss - choose act to play
echo 1 - First act
echo 2 - Second act
echo 3 - Third act
choice /c 123 /n /m "Select act [1/2/3]: "
set "ACT=%ERRORLEVEL%"
if "%ACT%"=="3" goto launch
if "%ACT%"=="2" goto launch
set "ACT=1"
:launch
start "" "%~dp0Godot_v4.7.2-stable_win64.exe" --path "%~dp0." res://tools/final_boss_preview.tscn -- --act=%ACT%
endlocal
