@echo off
rem GTA VI launcher window: pick the engine (ReVIctory / scarlett-fox) and its options.
start "" pwsh -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0launcher\GameLauncher.ps1"
