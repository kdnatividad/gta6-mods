@echo off
title Principe Multivia 1200
if not exist "%~dp0files\install.ps1" (
  echo Unpack the whole zip into a folder first, then start Install.bat from there.
  echo.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0files\install.ps1" %*
set result=%errorlevel%
echo.
if "%~1"=="" pause
exit /b %result%
