@echo off
rem Starts Launch-ScarlettFox-RX6700XT.cmd and screenshots the game window every 10 s.
rem Press F8 in-game for a burst of 5 shots when you see a glitch.
rem Shots go to %LOCALAPPDATA%\VIctory\play-captures\<date-time>\ ; this window closes when the game exits.
set "SCRIPT_ROOT=%~dp0"
if not exist "%LOCALAPPDATA%\VIctory" mkdir "%LOCALAPPDATA%\VIctory"
cd /d "%LOCALAPPDATA%\VIctory"
pwsh -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_ROOT%scripts\Play-WithCaptures.ps1" %*
if errorlevel 1 pause
