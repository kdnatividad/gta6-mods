@echo off
title Principe Multivia 1200
if not exist "%~dp0files\uninstall.ps1" (
  echo Unpack the whole zip into a folder first, then start Uninstall.bat from there.
  echo.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\uninstall.ps1" %*
set result=%errorlevel%
echo.
if "%~1"=="" pause
exit /b %result%
