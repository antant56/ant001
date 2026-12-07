@echo off
setlocal
chcp 65001 >nul
set "ROOT=%~dp0"
title Check System - Redmi Note 10 Pro Emulator
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%scripts\check-env.ps1"
echo.
pause
