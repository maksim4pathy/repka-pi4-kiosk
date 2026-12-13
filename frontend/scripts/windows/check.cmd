@echo off
rem check.cmd - verify the server and assets without changing ExecutionPolicy.
rem Double-click or: .\scripts\windows\check.cmd
cd /d "%~dp0..\.."
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0check.ps1" %*
pause
