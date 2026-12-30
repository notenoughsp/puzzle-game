@echo off
rem Runs the project with a local Godot. Set GODOT to use another copy.
if not defined GODOT set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\godot.exe"
start "" "%GODOT%" --path "%~dp0."
