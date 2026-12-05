@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem ============================================================================
rem Tuned Launcher for VIctory-Belobug-AMD on Radeon RX 6700 XT (12 GB, 32 GB RAM)
rem Pre-warmed shader & PSO cache + RDNA 2 async-descriptor race fix (0x887A0007)
rem ============================================================================

rem Diagnostics build under its original file name: it reuses the warm shader cache (VICTORY_SHADER_BUILD_OF)
rem and the AMD driver cache, which is keyed by exe name. Includes the VICTORY_OUTPUT resolution patch.
set "SCRIPT_ROOT=%~dp0"
if not defined VICTORY_SHADER_BUILD_OF if exist "%LOCALAPPDATA%\VIctory\bin\victory-belobug.exe" set "VICTORY_SHADER_BUILD_OF=%LOCALAPPDATA%\VIctory\bin\victory-belobug.exe"
set "RUNNER=%LOCALAPPDATA%\VIctory\bin\victory-belobug-diag.exe"
if not exist "%RUNNER%" set "RUNNER=%LOCALAPPDATA%\VIctory\bin\victory-belobug.exe"
if not exist "%RUNNER%" set "RUNNER=%SCRIPT_ROOT%VIctory-Belobug-AMD\target\release\victory.exe"
if not exist "%RUNNER%" (
  echo VIctory-Belobug-AMD executable not found at "%RUNNER%". 1>&2
  pause
  exit /b 2
)

if not defined VICTORY_GAME_DIR if exist "%LOCALAPPDATA%\VIctory\launcher\settings.json" (
  for /f "usebackq delims=" %%g in (`pwsh -NoProfile -Command "$s = Get-Content '%LOCALAPPDATA%\VIctory\launcher\settings.json' -Raw | ConvertFrom-Json; if ($s.gameDir) { $s.gameDir }" 2^>nul`) do set "VICTORY_GAME_DIR=%%g"
)
if not defined VICTORY_GAME_DIR (
  echo VICTORY_GAME_DIR is not set. Run GTA6-Launcher.cmd to choose your game folder or set VICTORY_GAME_DIR. 1>&2
  pause
  exit /b 2
)
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo game_scarlett_master.exe not found in "%VICTORY_GAME_DIR%". 1>&2
  pause
  exit /b 2
)

rem Run from local SSD
if not exist "%LOCALAPPDATA%\VIctory" mkdir "%LOCALAPPDATA%\VIctory"
cd /d "%LOCALAPPDATA%\VIctory"

rem --- Isolated Pre-Warmed Cache for VIctory-Belobug-AMD ---
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-belobug"

rem --- RX 6700 XT (12 GB RDNA 2) Stability & 32 GB RAM Commit Guardrails ---
rem Disables async submission overlap so CPU command-list recording never mutates
rem live bindless descriptors while RDNA 2 waves are executing (fixes 0x887A0007).
if not defined VICTORY_ASYNC_SUBMIT set "VICTORY_ASYNC_SUBMIT=0"

rem Caps streamed textures at 512px max side (~8.7 GB / 11.5 GB VRAM used)
if not defined VICTORY_TEXTURE_MAX set "VICTORY_TEXTURE_MAX=512"
if not defined VICTORY_SWEEP_TILES set "VICTORY_SWEEP_TILES=0"
if not defined VICTORY_STAGING_BUDGET_MB set "VICTORY_STAGING_BUDGET_MB=192"

rem --- Belobug-AMD Render & Output Settings ---
if not defined VICTORY_CARD_BUFFERS set "VICTORY_CARD_BUFFERS=0"
if not defined VICTORY_HAIR set "VICTORY_HAIR=1"
if not defined VICTORY_OUTPUT set "VICTORY_OUTPUT=1920x1080"
if not defined VICTORY_CARD_BUFFERS_MB set "VICTORY_CARD_BUFFERS_MB=512"
if not defined VICTORY_HOIST_CLAMPS set "VICTORY_HOIST_CLAMPS=7"
if not defined VICTORY_STRETCH set "VICTORY_STRETCH=1"

rem Note: Top-left FPS readout + sky-following ambient lighting are ON by default.
rem Uncomment below to hide the on-screen yellow FPS counter:
rem set "VICTORY_FPS=0"

if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn"

echo Starting GTA VI via VIctory-Belobug-AMD (RX 6700 XT 12GB / 32GB RAM Profile)...
echo Controls: Xbox/DualSense controller, or Keyboard when no controller is connected (Enter=A, Backspace=B, WASD=Move, Esc=Menu)
"%RUNNER%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --console series-x --execute
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" (
  echo.
  echo VIctory exited with code %EXIT_CODE%. Check "%LOCALAPPDATA%\victory\data\7952987A\crashes.log" if it crashed.
  pause
)
exit /b %EXIT_CODE%
