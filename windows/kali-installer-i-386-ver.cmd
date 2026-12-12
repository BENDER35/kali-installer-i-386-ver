@echo off
rem Lanzador Windows para Kali-Installer Build-Script (delega en el .ps1 de esta carpeta)
setlocal
powershell -ExecutionPolicy Bypass -File "%~dp0kali-installer-i-386-ver.ps1" %*
exit /b %ERRORLEVEL%
