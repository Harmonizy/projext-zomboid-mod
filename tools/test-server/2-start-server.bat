@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp02-start-server.ps1" %*
pause
