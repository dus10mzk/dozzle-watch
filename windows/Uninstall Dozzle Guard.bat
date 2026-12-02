@echo off
title 2MRW Dozzle Guard - turn off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0UninstallGuard.ps1"
echo.
pause
