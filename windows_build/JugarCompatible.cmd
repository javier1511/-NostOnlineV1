@echo off
setlocal
cd /d "%~dp0"
if not exist "%~dp0NostOnline.exe" (
    echo NostOnline.exe no esta junto a este archivo.
    echo Extrae todos los archivos del ZIP a una misma carpeta.
    pause
    exit /b 1
)
"%~dp0NostOnline.exe" --rendering-method gl_compatibility %*
exit /b %errorlevel%
