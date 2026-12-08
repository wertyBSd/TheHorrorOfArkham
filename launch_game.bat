@echo off
setlocal
set "GAME=%~dp0the-horror-of-arkham"
set "GODOT=C:\research\games\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe"

if exist "%GODOT%" (
  start "" "%GODOT%" --path "%GAME%"
) else (
  start "" godot --path "%GAME%"
)
endlocal
