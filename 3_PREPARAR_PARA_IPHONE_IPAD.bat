@echo off
chcp 65001 >nul
title Repasa - preparar version para iPhone y iPad
echo Compila Repasa para publicarla en internet (HTTPS) y abrirla en Safari.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\repasa_windows.ps1" -Accion publicar
echo.
pause
