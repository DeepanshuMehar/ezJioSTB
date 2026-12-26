@echo off
title Jio STB - Run_Magic Setup Wizard
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Fk STB\Run_Magic.ps1" %*
if %ERRORLEVEL% neq 0 (
    echo.
    echo [Run_Magic exited with code %ERRORLEVEL%]
)
echo.
pause
