@echo off
title CampusConnect Control Center
:menu
cls
echo ======================================================================
echo  CampusConnect Control Center
echo ======================================================================
echo   [1] Start All Services (XAMPP + Gemma 4 + API + ngrok)
echo   [2] Restart All Services (Full Restart including Gemma 4)
echo   [3] Fast Restart Web/API Only (Keep Gemma 4 Warm in VRAM)
echo   [4] Stop All CampusConnect Services
echo   [5] Check Status and Live URLs
echo   [6] Open Gemma 4 Live Monitor
echo   [7] Refresh Seeded Future Events (XAMPP MySQL)
echo   [8] Open phpMyAdmin (campusconnect_module12)
echo   [0] Exit
echo ======================================================================
set /p choice=Select an option [0-8]: 

if "%choice%"=="1" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" start & pause & goto menu
if "%choice%"=="2" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" restart & pause & goto menu
if "%choice%"=="3" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" restart-web & pause & goto menu
if "%choice%"=="4" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" stop & pause & goto menu
if "%choice%"=="5" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" status & pause & goto menu
if "%choice%"=="6" start "CampusConnect | Gemma 4 Monitor" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Module12\watch-gemma4.ps1" & goto menu
if "%choice%"=="7" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0campusconnect-ctl.ps1" seed & pause & goto menu
if "%choice%"=="8" start "" "http://localhost/phpmyadmin/index.php?route=/database/structure&db=campusconnect_module12" & goto menu
if "%choice%"=="0" exit /b 0

echo Invalid option.
pause
goto menu
