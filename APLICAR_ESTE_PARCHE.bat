@echo off
chcp 65001 >nul
title Repasa - aplicar parche
echo Copia este parche a tu carpeta de Repasa y abre la version nueva.
echo Tus tarjetas no se tocan: estan guardadas en el navegador.
echo.
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0aplicar_parche.ps1"
echo.
pause
