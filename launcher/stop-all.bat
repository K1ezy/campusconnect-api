@echo off
title CampusConnect - Stop All
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" stop
echo.
pause
