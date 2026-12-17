@echo off
title CampusConnect - Restart All
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" restart
echo.
pause
