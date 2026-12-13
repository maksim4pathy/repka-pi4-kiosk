@echo off
rem run.cmd - start the server without changing ExecutionPolicy.
rem Double-click or: .\scripts\windows\run.cmd
cd /d "%~dp0..\.."
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1" %*
pause
