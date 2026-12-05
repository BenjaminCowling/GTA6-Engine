# Headless test of the scarlett-fox build on an RX 6700 XT (12 GB VRAM).
# Uses isolated cache + data dirs, upstream's -AutoStart input script to advance through menus,
# and samples FPS, system commit, and VRAM usage.
param(
    [Parameter(Mandatory)][string]$Exe,
    [string]$GameDir = $env:VICTORY_GAME_DIR,
    [string]$Tag = 'scarlett',
    [int]$Seconds = 420,
    [string]$Console = 'series-s',
    [string]$Capture = '',
    [switch]$Precompile,
    [hashtable]$More = @{}
)
$ErrorActionPreference = 'Stop'
$root = "$env:LOCALAPPDATA\VIctory"
New-Item -ItemType Directory -Force $root | Out-Null
Set-Location $root

if (-not $GameDir -and (Test-Path "$root\launcher\settings.json")) {
    $GameDir = (Get-Content "$root\launcher\settings.json" -Raw | ConvertFrom-Json).gameDir
}
if (-not $GameDir -or -not (Test-Path (Join-Path $GameDir 'game_scarlett_master.exe'))) {
    throw 'Pass -GameDir <folder> or set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.'
}

Get-Process victory* -ErrorAction SilentlyContinue | Stop-Process -Force
Get-ChildItem Env: | Where-Object { $_.Name -like 'VICTORY_*' -or $_.Name -eq 'RUST_LOG' } | ForEach-Object { Remove-Item "Env:$($_.Name)" }

$set = [ordered]@{
    VICTORY_GAME_DIR = $GameDir
    VICTORY_CACHE_DIR = "$env:LOCALAPPDATA\victory-scarlett-fox"
    VICTORY_DATA_DIR = "$env:LOCALAPPDATA\victory-scarlett-data"
    VICTORY_PROBE_RAYS = '1'; VICTORY_PLANE_NOW = '1'
    VICTORY_CARD_BUFFERS_MIN_KB = '64'
    VICTORY_PIPELINE_BOOK = '1'; VICTORY_LOG = 'info'; VICTORY_LEVELS_ON_DEMAND = '0'
    VICTORY_REFRESH_ONCE = '1'; VICTORY_CARD_REHASH_RUNS = '1'; VICTORY_WIDE_MERGE = '1'
    VICTORY_MIRROR_FAST = '1'; VICTORY_PIPELINE_WAIT_MS = '500'; VICTORY_ASYNC_SUBMIT = '0'; VICTORY_INDIRECT_WINDOW = '1'
    VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_WIDE_TEXTURES = '1'; VICTORY_INDIRECT_GATHER = '1'
    VICTORY_LATE_WAIT_LISTS = '1024'; VICTORY_GATHER_DISPATCH = '0'; VICTORY_RELAY = '2'
    VICTORY_WIDE_BACK = '1'; VICTORY_RELAY_COPY = '1'; VICTORY_CARD_STEPS = '2'; VICTORY_INDIRECT_BATCH = '2'
    VICTORY_MAP_THREADS = '1'; VICTORY_CARD_AWAKE = '0'; VICTORY_SHOW_AFTER = '1'; VICTORY_JOIN_PARTS = '8'
    VICTORY_UPLOAD_AHEAD = '1'; VICTORY_POOL_DISCARD = '1'; VICTORY_FILL_TITLE = '1'; VICTORY_PARTIAL_DELTA = '1'
    VICTORY_BAKE_DELTA = '1'; VICTORY_MAP_LOCK_FINE = '1'; VICTORY_POOL_CAP = '1'; VICTORY_TABLE_MEMO = '1'
    VICTORY_LIST_ALIAS_EXACT = '1'; VICTORY_LIST_HOLD = '1'; VICTORY_EARLY_TEXTURES_MS = '40'
    VICTORY_BAKE_TEXTURES_MS = '10000'
    VICTORY_SOFT_VIEWS = 'copies'; VICTORY_SAMPLERS_MADE = '1'
    VICTORY_TABLE_NAMED_ONLY = '1'; VICTORY_QUEUE_MARKS = '1'; VICTORY_EARLY_DEPTH = '1'
    VICTORY_AMBIENT = '0.8'; VICTORY_AMBIENT_AIR = '1.5'
    # 12 GB profile
    VICTORY_TEXTURE_BUDGET_MB = '8192'; VICTORY_TEXTURE_ROOM_PERCENT = '90'; VICTORY_CARD_BUFFERS_MB = '1024'
    VICTORY_DYNAMIC_SLOTS = '524288'
    # AutoStart menu progression
    VICTORY_AUTO_INPUT = 'd>=15,rep(A,1,d<10),w3,d>=20,w1,rep(A,1,d>=35),w1.5,Down,w7,Down,w0.6,A,w1.5,A,w0.7,Down,w0.5,A,w0.7,Down,w0.5,A'
}
if ($Capture) {
    New-Item -ItemType Directory -Force $Capture | Out-Null
    $set.VICTORY_CAPTURE = $Capture
    $set.VICTORY_CAPTURE_WORLD = '1'
    $set.VICTORY_CAPTURE_WORLD_ALSO = '150,300,600,1200,2000,3000'
}
foreach ($k in $More.Keys) { $set[$k] = [string]$More[$k] }
foreach ($k in $set.Keys) { Set-Item -Path "Env:$k" -Value $set[$k] }
New-Item -ItemType Directory -Force $set.VICTORY_CACHE_DIR, $set.VICTORY_DATA_DIR | Out-Null

if ($Precompile) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & $Exe shaders "$GameDir\shaders.rpf" *> "$root\$Tag-shaders.log"
    "precompile exit=$LASTEXITCODE in $([int]$sw.Elapsed.TotalSeconds)s"
    Get-Content "$root\$Tag-shaders.log" -Tail 5
}

$out = "$root\$Tag.out.log"; $err = "$root\$Tag.err.log"
Remove-Item $out, $err -Force -ErrorAction SilentlyContinue
$crashes = Get-ChildItem $set.VICTORY_DATA_DIR -Recurse -Filter crashes.log -ErrorAction SilentlyContinue
$before = ($crashes | Measure-Object Length -Sum).Sum

$proc = Start-Process -FilePath $Exe -ArgumentList @('run', "$GameDir\game_scarlett_master.exe", '--execute', '--console', $Console) `
    -WorkingDirectory $root -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
$sw = [Diagnostics.Stopwatch]::StartNew()
$peakPriv = 0; $peakVram = 0
while (-not $proc.HasExited -and $sw.Elapsed.TotalSeconds -lt $Seconds) {
    Start-Sleep -Seconds 20
    $p = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
    if (-not $p) { break }
    $priv = [math]::Round($p.PrivateMemorySize64 / 1GB, 1); $peakPriv = [math]::Max($peakPriv, $priv)
    $os = Get-CimInstance Win32_OperatingSystem
    $commitUsedGB = [math]::Round(($os.TotalVirtualMemorySize - $os.FreeVirtualMemory) / 1MB, 1)
    $vram = 0
    try {
        $vram = (Get-Counter "\GPU Process Memory(pid_$($proc.Id)*)\Dedicated Usage" -ErrorAction Stop).CounterSamples |
            Measure-Object CookedValue -Sum | ForEach-Object { [math]::Round($_.Sum / 1MB) }
    } catch {}
    $peakVram = [math]::Max($peakVram, $vram)
    "[{0,4}s] priv={1}GB sysCommit={2}GB vram={3}MB | {4}" -f [int]$sw.Elapsed.TotalSeconds, $priv, $commitUsedGB, $vram, $p.MainWindowTitle
}
if ($proc.HasExited) { "EXITED code=$($proc.ExitCode) at $([int]$sw.Elapsed.TotalSeconds)s" }
else { "survived $Seconds s; stopping"; Stop-Process -Id $proc.Id -Force; Start-Sleep 2 }
"peak private=$peakPriv GB, peak VRAM=$peakVram MB"
$crashes = Get-ChildItem $set.VICTORY_DATA_DIR -Recurse -Filter crashes.log -ErrorAction SilentlyContinue
"crashes.log delta: $((($crashes | Measure-Object Length -Sum).Sum) - $before) bytes"
if ($Capture) { Get-ChildItem $Capture -Filter *.png | Select-Object Name, Length | Format-Table -AutoSize | Out-String }
Select-String -Path $err, $out -Pattern 'ERROR|device removed|0x887A|panick' -ErrorAction SilentlyContinue | Select-Object -Last 25 | ForEach-Object { $_.Line }
