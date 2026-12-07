@echo off
setlocal
chcp 65001 >nul
set "ROOT=%~dp0"
title Install Setup - Redmi Note 10 Pro Emulator
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%scripts\setup.ps1"
echo.
pause
