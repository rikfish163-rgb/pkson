@echo off
set "GODOT=C:\Users\CYL\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot 4.8 not found: %GODOT%
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
