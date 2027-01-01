@echo off
title AuctionKing Companion
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0AuctionKing-Companion.ps1" %*
if errorlevel 1 pause
