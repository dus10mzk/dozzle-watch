@echo off
title 2MRW Dozzle Watch - Cleanup
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0DozzleCleanup.ps1"
echo.
pause
