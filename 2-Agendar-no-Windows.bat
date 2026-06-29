@echo off
title Otimiza Rede - Agendar
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0OtimizaRede.ps1" -Install
echo.
echo Tarefa agendada: roda no logon e todo dia as 12h.
pause
