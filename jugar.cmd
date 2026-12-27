@echo off
rem Abre el juego.
setlocal
set "GODOT="
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v*_win64.exe") do set "GODOT=%%F"
if not defined GODOT (
    echo No se encuentra Godot. Instalalo con: winget install --id GodotEngine.GodotEngine -e
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%~dp0godot" %*
