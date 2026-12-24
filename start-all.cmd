@echo off
chcp 65001 >nul
title Finance App - start
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start-all.ps1" %*
echo.
pause
