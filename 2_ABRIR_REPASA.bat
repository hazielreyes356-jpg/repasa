@echo off
chcp 65001 >nul
title Repasa
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\repasa_windows.ps1" -Accion abrir
echo.
pause
