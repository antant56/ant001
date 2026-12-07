@echo off
setlocal
chcp 65001 >nul
set "ROOT=%~dp0"
title Start Redmi Note 10 Pro Emulator
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%ROOT%scripts\start-emulator.ps1"
if errorlevel 1 (
    echo.
    pause
)
