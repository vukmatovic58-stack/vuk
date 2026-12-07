@echo off
rem Double-click this to start the live sync loop (pulls, Studio's Script Sync applies).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0echo-sync.ps1"
pause
