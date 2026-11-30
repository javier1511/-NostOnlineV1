@echo off
cd /d "%~dp0"
py -3 build-tools\build_windows.py %*
exit /b %errorlevel%
