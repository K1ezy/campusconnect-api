@echo off
title CampusConnect - Status
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" status
echo.
pause
