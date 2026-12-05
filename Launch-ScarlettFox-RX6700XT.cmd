@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem ============================================================================
rem ZJOU scarlett-fox (Op-lite/victory-scarlett @ bc264a4) on RX 6700 XT 12 GB / 32 GB RAM
rem Settings = ZJOU package _Start-GTA6.cmd, 12 GB profile, EXCEPT VICTORY_ASYNC_SUBMIT=0
rem (=1 gave 0x887A0007 device reset after 6 min on this card; =0 ran 9 min clean).
rem Verified 2026-11-29: diag build, prison cell walls + bodies render, 15-22 fps in-world.
rem Peak system commit ~50 of 52.9 GB: close browsers etc. before playing.
rem ============================================================================

set "SCRIPT_ROOT=%~dp0"
set "RUNNER=%LOCALAPPDATA%\VIctory\bin\victory-scarlett-fox-diag.exe"
if not exist "%RUNNER%" (
  echo scarlett-fox executable not found at "%RUNNER%". 1>&2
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

if not exist "%LOCALAPPDATA%\VIctory" mkdir "%LOCALAPPDATA%\VIctory"
cd /d "%LOCALAPPDATA%\VIctory"

rem Isolated cache + saves (never share with Belobug/cool_fox caches)
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\victory-scarlett-fox"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\victory-scarlett-data"

rem RX 6700 XT fix
set VICTORY_ASYNC_SUBMIT=0

rem Picture fixes
set VICTORY_PROBE_RAYS=1
set VICTORY_PLANE_NOW=1

rem Reverted to upstream defaults (2026-11-29, spiky geometry / ghosting hunt).
rem To go back to ZJOU's values, uncomment these three:
rem   set VICTORY_CARD_WINDOWS_MB=512    (vertex/index data copied to VRAM; upstream notes: risk of spiky geometry)
rem   set VICTORY_WAIT_RESIDENT=0        (disables upstream's device-loss fix for not-yet-mapped memory)
rem   set VICTORY_PIPELINE_WAIT_MS=20    (draws dropped after 20 ms instead of 500 when a pipeline isn't ready)
set VICTORY_PIPELINE_WAIT_MS=500

rem ZJOU package set (switches this source never reads have been removed)
set VICTORY_CARD_BUFFERS_MIN_KB=64
set VICTORY_PIPELINE_BOOK=1
set VICTORY_LEVELS_ON_DEMAND=0
set VICTORY_REFRESH_ONCE=1
set VICTORY_CARD_REHASH_RUNS=1
set VICTORY_WIDE_MERGE=1
set VICTORY_MIRROR_FAST=1
set VICTORY_INDIRECT_WINDOW=1
set VICTORY_TEXTURE_NO_WAIT=1
set VICTORY_WIDE_TEXTURES=1
set VICTORY_INDIRECT_GATHER=1
set VICTORY_LATE_WAIT_LISTS=1024
set VICTORY_GATHER_DISPATCH=0
set VICTORY_RELAY=2
set VICTORY_WIDE_BACK=1
set VICTORY_RELAY_COPY=1
set VICTORY_CARD_STEPS=2
set VICTORY_INDIRECT_BATCH=2
set VICTORY_MAP_THREADS=1
set VICTORY_CARD_AWAKE=0
set VICTORY_SHOW_AFTER=1
set VICTORY_JOIN_PARTS=8
set VICTORY_UPLOAD_AHEAD=1
set VICTORY_POOL_DISCARD=1
set VICTORY_FILL_TITLE=1
set VICTORY_PARTIAL_DELTA=1
set VICTORY_BAKE_DELTA=1
set VICTORY_MAP_LOCK_FINE=1
set VICTORY_POOL_CAP=1
set VICTORY_TABLE_MEMO=1
set VICTORY_LIST_ALIAS_EXACT=1
set VICTORY_LIST_HOLD=1
set VICTORY_EARLY_TEXTURES_MS=40
set VICTORY_BAKE_TEXTURES_MS=10000
set VICTORY_SOFT_VIEWS=copies
set VICTORY_SAMPLERS_MADE=1
set VICTORY_TABLE_NAMED_ONLY=1
set VICTORY_QUEUE_MARKS=1
set VICTORY_EARLY_DEPTH=1
set VICTORY_AMBIENT=0.8
set VICTORY_AMBIENT_AIR=1.5

rem 12 GB VRAM profile
set VICTORY_TEXTURE_BUDGET_MB=8192
set VICTORY_TEXTURE_ROOM_PERCENT=90
set VICTORY_CARD_BUFFERS_MB=1024
set VICTORY_DYNAMIC_SLOTS=524288

if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn"

rem Extra VICTORY_NAME=value lines from the game launcher GUI (applied last, over everything above)
if defined LAUNCHER_EXTRA_FILE if exist "%LAUNCHER_EXTRA_FILE%" for /f "usebackq eol=# tokens=1* delims==" %%a in ("%LAUNCHER_EXTRA_FILE%") do set "%%a=%%b"

rem LAUNCH_MODE=prepare: translate shaders and build recorded pipelines, then stop (no game)
if /i "%LAUNCH_MODE%"=="prepare" (
  echo Translating shaders...
  "%RUNNER%" shaders "%VICTORY_GAME_DIR%\shaders.rpf"
  echo Building recorded pipelines...
  "%RUNNER%" warm --used
  echo Done.
  timeout /t 5 >nul
  exit /b 0
)

echo Starting GTA VI via scarlett-fox (RX 6700 XT profile)...
echo Controls: Xbox controller, or keyboard: WASD move, IJKL camera, Enter=A, Backspace=B, Esc=Menu
rem Console profile decides the render resolution (VICTORY_DISPLAY_MODE does not change it):
rem   series-s = 1920x1080, ~15-22 fps in-world on this PC (default)
rem   series-x = 3840x2160, ~8-10 fps, less ghosting/jaggies.  Use: set SF_CONSOLE=series-x
if not defined SF_CONSOLE set "SF_CONSOLE=series-s"
echo Console profile: %SF_CONSOLE%

rem Borderless fullscreen: 16:9 centred with black bars, covers the taskbar, alt-tab works.
rem Turn off with: set SF_FULLSCREEN=0
if not defined SF_FULLSCREEN set "SF_FULLSCREEN=1"
if "%SF_FULLSCREEN%"=="1" start "" /min pwsh -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%SCRIPT_ROOT%scripts\Fullscreen-Helper.ps1"
"%RUNNER%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --execute --console %SF_CONSOLE%
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" (
  echo.
  echo VIctory exited with code %EXIT_CODE%. See "%VICTORY_DATA_DIR%\7952987A\crashes.log".
  pause
)
exit /b %EXIT_CODE%
