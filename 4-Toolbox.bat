@echo off
setlocal
chcp 65001 >nul
set "ROOT=%~dp0"
title Toolbox - Redmi Note 10 Pro Emulator
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%ROOT%scripts\toolbox.ps1"
if errorlevel 1 (
    echo.
    pause
)
