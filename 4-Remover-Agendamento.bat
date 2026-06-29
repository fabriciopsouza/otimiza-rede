@echo off
title Otimiza Rede - Remover agendamento
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0OtimizaRede.ps1" -Uninstall
echo.
echo Agendamento removido.
pause
