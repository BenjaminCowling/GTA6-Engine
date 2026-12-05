@echo off
setlocal EnableExtensions DisableDelayedExpansion

rem ============================================================================
rem ReVIctory v0.5.0 (ReTerryDavis/ReVIctory @ 44406e7) on RX 6700 XT 12 GB / 32 GB RAM
rem Settings = the ReVIctory launcher's defaults on an AMD card, plus:
rem   Series X at a patched 1920x1080 output (Series X picture, ~17-30 fps; scarlett-fox
rem   rendered Series X at 4K = 8-10 fps), FSR off, 30 fps cap, built-in borderless.
rem Verified 2026-12-05: world renders, 30 fps capped in calm scenes, 17-20 in heavy ones.
rem In game: F1 = ReVIctory menu (FSR, frame gen, frame cap...), F3 = fps panel.
rem ============================================================================

set "RUNNER=%LOCALAPPDATA%\VIctory\bin\victory-revictory.exe"
if not exist "%RUNNER%" (
  echo ReVIctory executable not found at "%RUNNER%". 1>&2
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

rem Own cache and saves
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\revictory-cache"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\revictory-data"
rem AMD FidelityFX DLLs (signature-checked AMD files from the source checkout)
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%LOCALAPPDATA%\VIctory\forks\revictory-upstream\bin\fidelityfx-2.4.0"

rem --- Your choices (override any of these by setting them before running) ---
rem Output resolution: 1920x1080 (default), 1280x720 (faster), or 1920x1200 (16:10 widescreen patch; experimental)
if not defined RV_OUTPUT set "RV_OUTPUT=1920x1080"
rem Frame cap in ms: 33.333 = 30 fps, 25.000 = 40 fps, 16.667 = 60 fps, 0.000 = uncapped
if not defined RV_CAP set "RV_CAP=33.333"
rem Upscaler: 0 (off), quality, balanced, performance, ultra-performance
if not defined RV_FSR set "RV_FSR=0"
rem FSR frame generation (only with an upscaler on): 0 or 1
if not defined RV_FRAMEGEN set "RV_FRAMEGEN=0"
rem Console: series-x (default) or series-s
if not defined RV_CONSOLE set "RV_CONSOLE=series-x"
rem Built-in borderless fullscreen: 1 (default) or 0 (window)
if not defined RV_BORDERLESS set "RV_BORDERLESS=1"
rem Build new pipelines before each start: 1 (default) or 0
if not defined RV_WARM set "RV_WARM=1"
rem Skip the game's startup intro movie: 0 (default) or 1
if not defined RV_SKIP_INTRO set "RV_SKIP_INTRO=0"

rem --- ReVIctory launcher defaults on AMD (apps/victory/src/launcher/choices.rs) ---
set VICTORY_TEXTURE_NO_WAIT=1
set VICTORY_RELAY=2
set VICTORY_RELAY_COPY=1
set VICTORY_CARD_STEPS=2
set VICTORY_INDIRECT_BATCH=2
set VICTORY_MAP_THREADS=1
set VICTORY_TITLE_PRIORITIES=0
set VICTORY_AMBIENT=0.8
set VICTORY_TABLE_TEMPLATES=0
set VICTORY_THIN=1
set VICTORY_JOIN_PARTS=8
set VICTORY_UPLOAD_AHEAD=1
set "VICTORY_TITLE_QUALITY=directionalShadowQuality=1,localShadowQuality=1,volumetricsQuality=2,volumetricsRaymarchQuality=0,waterQuality=2,decalQuality=1,computeScratchQuality=1"
set VICTORY_SMALL_CULL=1.35
set VICTORY_LOD_SCALE=0.85
set VICTORY_PORT_GUARD=1
set VICTORY_PORT_JOURNAL=1
set VICTORY_PORT_DESCRIPTORS=1
set VICTORY_PORT_CONSTANTS=1
set VICTORY_UP_QUEUE=1
set VICTORY_JOIN_BARRIERS=1
set VICTORY_WIDE_SPIN=200
set VICTORY_PLACED_ORDER=1
set VICTORY_GPU_ONLY=1
set VICTORY_ASYNC_ALIAS=1
set VICTORY_PIPELINE_WAIT_MS=50
set VICTORY_PIPELINE_BOOK=1
set VICTORY_DSTORAGE_PRIORITY=below
set VICTORY_PICKED_WRITES=2
set VICTORY_PRECISE_BARRIERS=1
set VICTORY_TITLE_CBV_ALIGN=256
set VICTORY_TITLE_RING_PAGES=64
set VICTORY_TITLE_PUMP_RETIRE=1
set VICTORY_TITLE_PUMP_POLL=1
set VICTORY_TITLE_PUMP_WAIT_US=1500
set VICTORY_TITLE_POLL_MID=1
set VICTORY_SEND_STAGE=1
set VICTORY_TITLE_SUBMIT_MERGE=1
set VICTORY_INDIRECT_BATCH_WIDE=1
set VICTORY_CLAMP_SCAN=1
set VICTORY_JOIN_SEND=1
set VICTORY_TITLE_STREAM_RING=32
set VICTORY_TITLE_TEX_JOB_CAPS=2
set VICTORY_SOFT_PAGES=1
set VICTORY_SOFT_TITLE_MAPS=2
set VICTORY_SOFT_WRITE_PAGES=1
set VICTORY_JOIN_BARRIERS_MORE=1
set VICTORY_JOIN_CLAMP_BARRIERS=1
set VICTORY_TARGET_BARRIERS=1
set VICTORY_CARD_BUFFERS_MIN_KB=256
set VICTORY_LEGACY_MUL=data
set VICTORY_SUBMIT_PREP=full
set VICTORY_PORT_CBV=1
set VICTORY_WINDOWS_BAR_MB=1024
set VICTORY_SHADER_OPT=255
set VICTORY_FAST_MATH=1
set VICTORY_NATIVE_FP16=1
set VICTORY_MESH_SPLIT=0
set VICTORY_JOIN_BORROW=1
set VICTORY_POOL_BLOCK_MB=16
set VICTORY_RIPE_BLOCKS=4
set VICTORY_CARD_AWAKE=0
set VICTORY_RECOMP=2
set VICTORY_RT_PRESET=nort
set VICTORY_NVIDIA=0
set VICTORY_DLSS=0
set VICTORY_DLSS_FRAMEGEN=0
set VICTORY_THIN_THREADS=16
set VICTORY_WIDE_THREADS=8
set VICTORY_INPLACE=1
set VICTORY_FSR_VERSION=3
set "VICTORY_FSR_4K=%RV_FSR%"
set "VICTORY_FSR_FRAMEGEN=%RV_FRAMEGEN%"
set "VICTORY_FRAME_INTERVAL_MS=%RV_CAP%"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn"
if "%RV_SKIP_INTRO%"=="1" set VICTORY_SKIP_BINK=intro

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

rem Build any pipelines new areas recorded last session (seconds when there are none;
rem prevents the black-world-for-a-minute you get while the driver compiles them in game).
if "%RV_WARM%"=="1" (
  echo Preparing GPU pipelines ^(warm --used^)...
  "%RUNNER%" warm --used
  if errorlevel 1 echo ^(pipeline warm reported a problem; starting anyway^)
)

rem Play-only settings (warm must not get these)
set "VICTORY_OUTPUT=%RV_OUTPUT%"
if /i "%RV_OUTPUT%"=="1920x1200" set VICTORY_ULTRAWIDE=1
if /i "%RV_OUTPUT%"=="3840x2160" set "VICTORY_OUTPUT="
if "%RV_BORDERLESS%"=="1" set VICTORY_BORDERLESS=1

echo Starting GTA VI via ReVIctory (%RV_CONSOLE%, output %RV_OUTPUT%, FSR %RV_FSR%, cap %RV_CAP% ms)...
echo In game: F1 = ReVIctory menu, F3 = fps panel.
"%RUNNER%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --execute --console %RV_CONSOLE%
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" (
  echo.
  echo ReVIctory exited with code %EXIT_CODE%. See "%VICTORY_DATA_DIR%\7952987A\crashes.log".
  pause
)
exit /b %EXIT_CODE%
