@echo off
title AuctionKing Companion
if not exist "%~dp0AuctionKing-Window.ps1" goto unpack
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0AuctionKing-Window.ps1" %*
if errorlevel 1 pause
exit /b

:unpack
echo Please unpack the whole ZIP file first, then double-click AuctionKing-Companion.cmd again.
pause
