@echo off
chcp 65001 >nul
title Repasa - subir a GitHub (web gratis en cualquier dispositivo)
echo Sube Repasa a TU repositorio de GitHub. GitHub la compila y la publica gratis
echo en https://TU-USUARIO.github.io/TU-REPOSITORIO/  (lee PUBLICAR_GRATIS.md)
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\repasa_windows.ps1" -Accion github
echo.
pause
