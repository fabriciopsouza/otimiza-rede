@echo off
title Otimiza Rede - Reverter ajustes
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0OtimizaRede.ps1" -Revert
echo.
echo Ajustes revertidos (DNS automatico, USB suspend ligado).
echo Para remover o agendamento: 4-Remover-Agendamento.bat
pause
