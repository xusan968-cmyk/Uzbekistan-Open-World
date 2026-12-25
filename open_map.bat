@echo off
setlocal
set "MAP_DIR=%~dp0."
set "GODOT=%~dp0..\..\work\godot_4_7_2\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
    echo Open project.godot in Godot 4 to view this city.
    pause
    exit /b 1
)
start "" "%GODOT%" --path "%MAP_DIR%" --rendering-method gl_compatibility --rendering-driver opengl3_angle
endlocal
