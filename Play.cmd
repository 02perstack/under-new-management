@echo off
setlocal
cd /d "%~dp0"
where godot >nul 2>nul
if errorlevel 1 (
  echo Godot 4 is required. Import project.godot into Godot and press F6 or F5.
  pause
  exit /b 1
)
start "Under New Management" godot --path "%~dp0."
