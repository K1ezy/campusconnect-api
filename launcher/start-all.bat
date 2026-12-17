@echo off
title CampusConnect - Start All
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" start
echo.
pause
