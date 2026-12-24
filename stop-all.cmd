@echo off
chcp 65001 >nul
title Finance App - stop
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0stop-all.ps1" %*
echo.
pause
