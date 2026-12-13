@echo off
rem setup.cmd - first run on a new device without changing ExecutionPolicy.
rem Double-click or: .\scripts\windows\setup.cmd
cd /d "%~dp0..\.."
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1" %*
pause
