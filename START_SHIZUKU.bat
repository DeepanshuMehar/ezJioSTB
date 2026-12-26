@echo off
title Start Shizuku Server on Jio STB
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Fk STB\START_SHIZUKU.ps1" %*
pause
