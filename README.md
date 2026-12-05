# GTA VI Engine Toolkit & AMD RX 6700 XT Profiles

A Windows GUI launcher, searchable `VICTORY_*` settings explorer, helper utilities, RX 6700 XT (12 GB RDNA 2 / 32 GB RAM) launch profiles, and patched `VIctory-Belobug-AMD` Rust source for running Xbox Series X|S builds of Grand Theft Auto VI via [VIctory](https://github.com/Marvisak/VIctory)-based runtimes.

> **Disclaimer — No Game Assets or Binaries Included:**  
> This repository contains **zero** game files, game code, proprietary assets, shader dumps, screenshots, or pre-built engine binaries (see [`VIctory-Belobug-AMD/docs/asset-policy.md`](VIctory-Belobug-AMD/docs/asset-policy.md)). Everything runs from files you supply legally on your own machine. Not affiliated with or endorsed by Rockstar Games, Take-Two Interactive, or Microsoft.

---

## Repository Contents

```text
├── GTA6-Launcher.cmd                 # Opens the WinForms Engine Launcher GUI
├── Launch-ReVIctory-RX6700XT.cmd     # Tuned ReVIctory profile (Series X @ 1080p, ~17-30 FPS)
├── Launch-ScarlettFox-RX6700XT.cmd   # Tuned scarlett-fox profile (Series S @ 1080p, ~15-22 FPS)
├── Launch-GTA6-RX6700XT.cmd          # Tuned VIctory-Belobug-AMD profile (12 GB VRAM / 32 GB RAM)
├── Play-ScarlettFox-WithCaptures.cmd # Launches with periodic + F8 burst window capture
├── launcher/
│   ├── GameLauncher.ps1              # Main WinForms GUI (engine selector, FSR/cap/resolution, warm)
│   ├── AdvancedSettings.ps1          # Searchable VICTORY_* settings browser & per-engine overrides
│   └── settings-guide.json           # Curated + source-extracted guide for 300+ VICTORY_* switches
├── scripts/
│   ├── Fullscreen-Helper.ps1         # Borderless 16:9 fullscreen backdrop + live yellow FPS bar
│   ├── Play-WithCaptures.ps1         # Foreground JPEG capture every N sec + F8 5-shot glitch burst
│   ├── Extract-Settings.ps1          # Extracts VICTORY_* switches & doc comments from Rust source
│   ├── Build-SettingsGuide.ps1       # Merges curated guides + extracted notes into settings-guide.json
│   ├── Test-Compare.ps1              # Side-by-side ReVIctory vs scarlett-fox benchmark harness
│   └── Test-ScarlettFox.ps1          # Automated scarlett-fox stability & VRAM/commit telemetry script
└── VIctory-Belobug-AMD/              # Patched AMD Radeon fork of VIctory (Rust workspace)
```

---

## Highlights & AMD RX 6700 XT (12 GB / 32 GB RAM) Tuning

1. **Multi-Engine WinForms Launcher (`GTA6-Launcher.cmd`):**
   - Switch between **ReVIctory** (Series X quality patched to 1080p output, FSR 3.1 + Frame Generation toggles, frame-time cap, built-in borderless fullscreen, ~17–30 FPS on RX 6700 XT) and **scarlett-fox** (Series S 1080p at ~15–22 FPS, or native 4K Series X).
   - **Prepare Shaders & Pipelines** button runs offline `shaders` translation and `warm --used` PSO compilation so new areas do not stall or render black while AMD's driver compiles pipelines.
   - **Advanced Settings Browser** (`AdvancedSettings.ps1` + `settings-guide.json`) lets you search 300+ `VICTORY_*` environment switches by name, category, or risk level (`Safe` / `Moderate` / `Expert`) and save per-engine overrides locally under `%LOCALAPPDATA%\VIctory\launcher\settings.json`.
2. **RDNA 2 Stability & 32 GB RAM Commit Guardrails:**
   - Sets `VICTORY_ASYNC_SUBMIT=0` on RDNA 2 where needed to prevent concurrent CPU descriptor-table mutations while waves are in flight (resolving `0x887A0007` / `DXGI_ERROR_DEVICE_RESET`).
   - Tuned texture streaming and staging budgets (`VICTORY_TEXTURE_BUDGET_MB=8192` / `VICTORY_TEXTURE_MAX=512`) to stay within 12 GB VRAM and ~52 GB total Windows commit on 32 GB RAM systems.
3. **Patched `VIctory-Belobug-AMD` Source:**
   - **Runtime Output Resolution & Render Scale (`crates/victory-loader/src/resolution.rs`):** Byte-verified in-memory patching for `VICTORY_OUTPUT` (`1280x720`, `1664x936`, `1920x1080`, `2560x1440`, `3840x2160`), `VICTORY_RENDER_SCALE`, `VICTORY_FFX_SCALE`, and `VICTORY_UPSCALER`.
   - **AMD Pipeline Compiler Hang Fix (`crates/victory-gpu/src/pipeline*`):** Prevents skipped ray-activation shaders (`CS_ScreenProbes_ActivateRays` when ray tracing is off) from being queued to background AMD driver compiler workers via `make::early` or `HostPipeline::new`.
   - **Headless Input Override (`crates/victory-hle/src/modules/gameinput.rs`):** Adds `VICTORY_NO_XINPUT=1` in diagnostics builds so scripted `VICTORY_KEYS` input works even when a physical XInput controller is plugged in.

---

## Getting Started

### Prerequisites
- **OS:** Windows 11 x64 (22H2+ recommended for D3D12 Shader Model 6.6 + Mesh Shaders)
- **PowerShell:** PowerShell 7 (`pwsh`) for the WinForms launcher and helper scripts
- **Rust Toolchain:** Rust stable (pinned in [`VIctory-Belobug-AMD/rust-toolchain.toml`](VIctory-Belobug-AMD/rust-toolchain.toml)) if building from source

### 1. Place or Build Engine Binaries
The launch scripts look for engine binaries in `%LOCALAPPDATA%\VIctory\bin\`:
- **ReVIctory:** `%LOCALAPPDATA%\VIctory\bin\victory-revictory.exe` (built from [ReTerryDavis/ReVIctory](https://github.com/ReTerryDavis/ReVIctory))
- **scarlett-fox:** `%LOCALAPPDATA%\VIctory\bin\victory-scarlett-fox-diag.exe` (built from `victory-scarlett`)
- **VIctory-Belobug-AMD (included in this repo):**
  ```powershell
  cd VIctory-Belobug-AMD
  cargo build --release -p victory
  New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\VIctory\bin" | Out-Null
  Copy-Item target\release\victory.exe "$env:LOCALAPPDATA\VIctory\bin\victory-belobug.exe"

  # Optional diagnostics build (includes VICTORY_CAPTURE, DRED, and resolution stats):
  cargo build --profile diag -p victory --features diagnostics
  Copy-Item target\diag\victory.exe "$env:LOCALAPPDATA\VIctory\bin\victory-belobug-diag.exe"
  ```

### 2. Launch via GUI or Direct `.cmd` Profile
1. Double-click **`GTA6-Launcher.cmd`**.
2. Click **Browse** next to **Game folder** and select your directory containing `game_scarlett_master.exe` (saved locally to `%LOCALAPPDATA%\VIctory\launcher\settings.json`).
3. *(First run)* Click **Prepare shaders & pipelines** to pre-translate shaders and build cached PSOs.
4. Click **PLAY** (or run any `Launch-*-RX6700XT.cmd` script directly — each script automatically reads `VICTORY_GAME_DIR` or your saved folder from `%LOCALAPPDATA%\VIctory\launcher\settings.json`).

---

## Credits

- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and contributors — foundational Xbox Series X|S compatibility runtime and shader translator.
- **[VIctory-Belobug-AMD](https://free-git.org/Belobug/VIctory-Belobug-AMD)** by Belobug — AMD Radeon rendering, sky-following ambient lighting, shader clean-up passes, and memory watch optimizations.
- **[ReVIctory](https://github.com/ReTerryDavis/ReVIctory)** by ReTerryDavis and contributors — high-performance runtime, FSR 3.1 / frame generation integration, and live `F1` overlay.
- **victory-scarlett (`scarlett-fox`)** contributors — Series S/X pipeline and bindless heap optimizations.

## License

Licensed under **GPL-3.0-or-later**. See [`LICENSE`](LICENSE) for the full text and [`VIctory-Belobug-AMD/docs/asset-policy.md`](VIctory-Belobug-AMD/docs/asset-policy.md) for the `bcpack-tables.bin` format table exception.
