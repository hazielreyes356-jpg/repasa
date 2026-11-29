@echo off
chcp 65001 >nul
title Repasa - instalar, probar y abrir
echo Repasa: instalacion, verificacion y apertura en el navegador.
echo Si falta Git o Flutter, se descargan de sus sitios oficiales (Flutter pesa ~1-1,5 GB).
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\repasa_windows.ps1" -Accion instalar
echo.
echo Fin. El registro esta en la carpeta "registro" y en registro.zip.
pause
