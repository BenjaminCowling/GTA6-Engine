# Side-by-side benchmark of scarlett-fox and ReVIctory on a temporary COPY of the user's save.
# The real save (victory-scarlett-data) is only ever copied from, never written.
param(
    [Parameter(Mandatory)][ValidateSet('scarlett', 'revictory')][string]$Build,
    [string]$GameDir = $env:VICTORY_GAME_DIR,
    [string]$Tag = '',
    [int]$Seconds = 420,
    [ValidateSet('series-x', 'series-s')][string]$Console = 'series-x',
    [string]$Output = '1920x1080',          # revictory only: VICTORY_OUTPUT ('' = stock 4K)
    [ValidateSet('off', 'quality', 'balanced', 'performance', 'ultra-performance')][string]$Fsr = 'off',
    [switch]$FrameGen,
    [string]$Cap = '33.333',
    [switch]$Precompile,
    [int]$ShotEvery = 30,
    [string]$Keys = '',                     # VICTORY_KEYS; default: Enter every 5 s from 25 s to 150 s
    [hashtable]$More = @{}
)
$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$root = "$env:LOCALAPPDATA\VIctory"
New-Item -ItemType Directory -Force $root | Out-Null
Set-Location $root

if (-not $GameDir -and (Test-Path "$root\launcher\settings.json")) {
    $GameDir = (Get-Content "$root\launcher\settings.json" -Raw | ConvertFrom-Json).gameDir
}
if (-not $GameDir -or -not (Test-Path (Join-Path $GameDir 'game_scarlett_master.exe'))) {
    throw 'Pass -GameDir <folder> or set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.'
}

if (-not $Tag) { $Tag = "$Build-$Console-fsr$Fsr" + $(if ($FrameGen) { '-fg' } else { '' }) }
$outDir = "$root\compare\$Tag"
New-Item -ItemType Directory -Force $outDir | Out-Null

if (Get-Process victory* -ErrorAction SilentlyContinue) { throw 'A victory process is running (the user may be playing): not starting.' }
Get-ChildItem Env: | Where-Object { $_.Name -like 'VICTORY_*' -or $_.Name -eq 'RUST_LOG' } | ForEach-Object { Remove-Item "Env:$($_.Name)" }

# Fresh copy of the user's save (+ settings/consents) for this run.
$realTitle = "$env:LOCALAPPDATA\victory-scarlett-data\7952987A"
$testData = "$env:LOCALAPPDATA\compare-data-$Build"
if (Test-Path $testData) { Remove-Item $testData -Recurse -Force }
New-Item -ItemType Directory -Force "$testData\7952987A" | Out-Null
foreach ($sub in 'saves', 'storage') { if (Test-Path "$realTitle\$sub") { Copy-Item "$realTitle\$sub" "$testData\7952987A\$sub" -Recurse } }

$set = [ordered]@{}
if ($Build -eq 'scarlett') {
    $exe = "$root\bin\victory-scarlett-fox-diag.exe"
    foreach ($line in Get-Content (Join-Path $RepoRoot 'Launch-ScarlettFox-RX6700XT.cmd')) {
        if ($line -match '^\s*(?:if not defined \S+ )?set "?(VICTORY_[A-Z0-9_]+)=([^"]*)"?\s*$') { $set[$Matches[1]] = $Matches[2] -replace '%LOCALAPPDATA%', $env:LOCALAPPDATA }
    }
} else {
    $exe = "$root\bin\victory-revictory.exe"
    $sets = @(
        'TEXTURE_NO_WAIT=1', 'RELAY=2', 'RELAY_COPY=1', 'CARD_STEPS=2', 'INDIRECT_BATCH=2', 'MAP_THREADS=1', 'TITLE_PRIORITIES=0',
        'CARD_AWAKE=1', 'AMBIENT=0.8', 'TABLE_TEMPLATES=0',
        'THIN=1', 'JOIN_PARTS=8', 'UPLOAD_AHEAD=1',
        'TITLE_QUALITY=directionalShadowQuality=1,localShadowQuality=1,volumetricsQuality=2,volumetricsRaymarchQuality=0,waterQuality=2,decalQuality=1,computeScratchQuality=1',
        'SMALL_CULL=1.35', 'LOD_SCALE=0.85',
        'PORT_GUARD=1', 'PORT_JOURNAL=1', 'PORT_DESCRIPTORS=1', 'PORT_CONSTANTS=1', 'UP_QUEUE=1', 'JOIN_BARRIERS=1', 'WIDE_SPIN=200',
        'PLACED_ORDER=1', 'GPU_ONLY=1', 'ASYNC_ALIAS=1', 'PIPELINE_WAIT_MS=50', 'PIPELINE_BOOK=1', 'DSTORAGE_PRIORITY=below',
        'PICKED_WRITES=2', 'PRECISE_BARRIERS=1', 'TITLE_CBV_ALIGN=256', 'TITLE_RING_PAGES=64', 'TITLE_PUMP_RETIRE=1', 'TITLE_PUMP_POLL=1',
        'TITLE_PUMP_WAIT_US=1500', 'TITLE_POLL_MID=1', 'SEND_STAGE=1', 'TITLE_SUBMIT_MERGE=1',
        'INDIRECT_BATCH_WIDE=1', 'CLAMP_SCAN=1', 'JOIN_SEND=1',
        'TITLE_STREAM_RING=32', 'TITLE_TEX_JOB_CAPS=2',
        'SOFT_PAGES=1', 'SOFT_TITLE_MAPS=2', 'SOFT_WRITE_PAGES=1',
        'JOIN_BARRIERS_MORE=1', 'JOIN_CLAMP_BARRIERS=1', 'TARGET_BARRIERS=1', 'CARD_BUFFERS_MIN_KB=256', 'LEGACY_MUL=data', 'SUBMIT_PREP=full',
        'PORT_CBV=1', 'WINDOWS_BAR_MB=1024', 'SHADER_OPT=255', 'FAST_MATH=1', 'NATIVE_FP16=1', 'MESH_SPLIT=0', 'JOIN_BORROW=1',
        'POOL_BLOCK_MB=16', 'RIPE_BLOCKS=4', 'CARD_AWAKE=0', 'RECOMP=2', 'RT_PRESET=nort',
        'NVIDIA=0', 'DLSS=0', 'DLSS_FRAMEGEN=0', 'THIN_THREADS=16', 'WIDE_THREADS=8', 'INPLACE=1', 'FSR_VERSION=3'
    )
    foreach ($s in $sets) { $k, $v = $s -split '=', 2; $set["VICTORY_$k"] = $v }
    $set.VICTORY_FSR_4K = if ($Fsr -eq 'off') { '0' } else { $Fsr }
    $set.VICTORY_FSR_FRAMEGEN = if ($FrameGen -and $Fsr -ne 'off') { '1' } else { '0' }
    $set.VICTORY_FRAME_INTERVAL_MS = $Cap
    if ($Output) { $set.VICTORY_OUTPUT = $Output }
    $set.VICTORY_FIDELITYFX_DIR = "$root\forks\revictory-upstream\bin\fidelityfx-2.4.0"
    $set.VICTORY_CACHE_DIR = "$env:LOCALAPPDATA\revictory-cache"
}
$set.VICTORY_GAME_DIR = $GameDir
$set.VICTORY_DATA_DIR = $testData
$set.VICTORY_LOG = 'info'
$set.VICTORY_KEYS = if ($Keys) { $Keys } else { ((25..150) | Where-Object { $_ % 5 -eq 0 } | ForEach-Object { "${_}:Enter" }) -join ',' }
foreach ($k in $More.Keys) { $set[$k] = [string]$More[$k] }
foreach ($k in $set.Keys) { Set-Item -Path "Env:$k" -Value $set[$k] }
New-Item -ItemType Directory -Force $set.VICTORY_CACHE_DIR | Out-Null
$set.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" } | Set-Content "$outDir\settings.txt"

if ($Precompile) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $saved = $env:VICTORY_KEYS; Remove-Item Env:VICTORY_KEYS
    & $exe shaders "$GameDir\shaders.rpf" *> "$outDir\shaders.log"
    "precompile exit=$LASTEXITCODE in $([int]$sw.Elapsed.TotalSeconds)s: $((Get-Content "$outDir\shaders.log" -Tail 1))"
    $env:VICTORY_KEYS = $saved
}

Add-Type -AssemblyName System.Drawing
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class CW {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
}
'@
[void][CW]::SetProcessDPIAware()
function Save-WindowShot($p, [string]$path) {
    $h = $p.MainWindowHandle
    if ($h -eq 0 -or [CW]::GetForegroundWindow() -ne $h) { return }
    $r = New-Object CW+RECT; [void][CW]::GetClientRect($h, [ref]$r)
    $pt = New-Object CW+POINT; [void][CW]::ClientToScreen($h, [ref]$pt)
    if ($r.R -le 0 -or $r.B -le 0) { return }
    $bmp = New-Object System.Drawing.Bitmap $r.R, $r.B
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try { $g.CopyFromScreen($pt.X, $pt.Y, 0, 0, $bmp.Size); $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Jpeg) } finally { $g.Dispose(); $bmp.Dispose() }
}

$out = "$outDir\run.out.log"; $err = "$outDir\run.err.log"
$runArgs = @('run', "$GameDir\game_scarlett_master.exe", '--execute', '--console', $Console)
$proc = Start-Process -FilePath $exe -ArgumentList $runArgs -WorkingDirectory $root -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
$sw = [Diagnostics.Stopwatch]::StartNew()
$peakPriv = 0; $peakVram = 0; $peakCommit = 0; $nextShot = $ShotEvery
$samples = @()
while (-not $proc.HasExited -and $sw.Elapsed.TotalSeconds -lt $Seconds) {
    Start-Sleep -Seconds 10
    $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
    if (-not $p) { break }
    $t = [int]$sw.Elapsed.TotalSeconds
    $priv = [math]::Round($p.PrivateMemorySize64 / 1GB, 1); $peakPriv = [math]::Max($peakPriv, $priv)
    $os = Get-CimInstance Win32_OperatingSystem
    $commit = [math]::Round(($os.TotalVirtualMemorySize - $os.FreeVirtualMemory) / 1MB, 1); $peakCommit = [math]::Max($peakCommit, $commit)
    $vram = 0
    try { $vram = (Get-Counter "\GPU Process Memory(pid_$($proc.Id)*)\Dedicated Usage" -ErrorAction Stop).CounterSamples | Measure-Object CookedValue -Sum | ForEach-Object { [math]::Round($_.Sum / 1MB) } } catch {}
    $peakVram = [math]::Max($peakVram, $vram)
    $fpsLine = Get-Content $err -Tail 400 -ErrorAction SilentlyContinue | Where-Object { $_ -match '\d fps' } | Select-Object -Last 1
    $fps = if ($fpsLine -match '([\d.]+) fps,\s*([\d.]+) ms/frame') { "$($Matches[1]) fps $($Matches[2]) ms" } else { '' }
    $draws = if ($fpsLine -match '(\d+) draws/frame') { $Matches[1] } else { '' }
    $line = "[{0,4}s] priv={1}GB commit={2}GB vram={3}MB log: {4} {5}draws | title: {6}" -f $t, $priv, $commit, $vram, $fps, $draws, $p.MainWindowTitle
    $line; $samples += $line
    if ($t -ge $nextShot) { Save-WindowShot $p ("$outDir\{0:D4}s.jpg" -f $t); $nextShot += $ShotEvery }
}
if ($proc.HasExited) { "EXITED code=$($proc.ExitCode) at $([int]$sw.Elapsed.TotalSeconds)s" } else { "survived $Seconds s; stopping"; Stop-Process -Id $proc.Id -Force; Start-Sleep 2 }
"peak private=$peakPriv GB, peak system commit=$peakCommit GB, peak VRAM=$peakVram MB"
$samples | Set-Content "$outDir\samples.txt"
$crash = Get-ChildItem $testData -Recurse -Filter crashes.log -ErrorAction SilentlyContinue
if ($crash) { "crashes.log:"; Get-Content $crash[0].FullName -Tail 6 }
Select-String -Path $err -Pattern 'ERROR|device removed|0x887A|panick' -ErrorAction SilentlyContinue | Select-Object -Last 10 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(300, $_.Line.Length)) }
