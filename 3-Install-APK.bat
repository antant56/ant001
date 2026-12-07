@echo off
setlocal
chcp 65001 >nul
set "ROOT=%~dp0"
title Install APK / APKS / XAPK - Redmi Note 10 Pro
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%ROOT%scripts\install-apk.ps1" %*
echo.
pause
