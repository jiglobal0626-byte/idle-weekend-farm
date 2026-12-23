@echo off
powershell.exe -NoProfile -File "%~dp0Farm.ps1"
if errorlevel 1 pause
