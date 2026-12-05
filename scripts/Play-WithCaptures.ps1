# Play normally while the game window is screenshotted every N seconds (full resolution, JPEG).
# Press F8 at any time for a burst of 5 shots ~0.15 s apart (to catch transient glitches).
# Shots are skipped while the game is not the foreground window. Stops when the game exits.
param(
    [string]$Launcher = (Join-Path (Split-Path -Parent $PSScriptRoot) 'Launch-ScarlettFox-RX6700XT.cmd'),
    [string]$ProcessName = 'victory-scarlett-fox-diag',
    [int]$IntervalSeconds = 10,
    [int]$BurstCount = 5,
    [int]$Quality = 92,
    [string]$OutRoot = "$env:LOCALAPPDATA\VIctory\play-captures",
    [switch]$NoLaunch,      # attach to an already running process instead of starting the launcher
    [int]$MaxShots = 0,     # 0 = unlimited (used for testing)
    [int]$WaitSeconds = 900 # how long to wait for the game window (pipeline warm runs first)
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class W {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vk);
}
'@
[void][W]::SetProcessDPIAware()

$dir = Join-Path $OutRoot (Get-Date -Format 'yyyyMMdd-HHmmss')
New-Item -ItemType Directory -Force $dir | Out-Null
$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
$encParams = New-Object System.Drawing.Imaging.EncoderParameters 1
$encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]$Quality)

if (-not $NoLaunch) {
    Start-Process -FilePath $env:ComSpec -ArgumentList @('/c', "`"$Launcher`"")
}
Write-Host "Waiting for $ProcessName window..."
$proc = $null
for ($i = 0; $i -lt $WaitSeconds * 2 -and -not $proc; $i++) {
    $proc = Get-Process $ProcessName -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if (-not $proc) { Start-Sleep -Milliseconds 500 }
}
if (-not $proc) { throw "No $ProcessName window appeared within $WaitSeconds seconds." }
$h = $proc.MainWindowHandle
Write-Host "Capturing to $dir  (every $IntervalSeconds s; F8 = burst of $BurstCount). Close the game to stop."

$script:shots = 0
function Save-Shot([string]$kind) {
    if ([W]::GetForegroundWindow() -ne $h -or [W]::IsIconic($h)) { return $false }
    $r = New-Object W+RECT; [void][W]::GetClientRect($h, [ref]$r)
    $p = New-Object W+POINT; [void][W]::ClientToScreen($h, [ref]$p)
    $wd = $r.R - $r.L; $ht = $r.B - $r.T
    if ($wd -le 0 -or $ht -le 0) { return $false }
    $bmp = New-Object System.Drawing.Bitmap $wd, $ht
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.CopyFromScreen($p.X, $p.Y, 0, 0, $bmp.Size)
        $proc.Refresh()
        $t = $proc.MainWindowTitle
        $fps = if ($t -match '([\d.]+) FPS') { $Matches[1] } else { 'na' }
        $draws = if ($t -match '(\d+) draws') { $Matches[1] } else { 'na' }
        $name = '{0}-{1}-{2}fps-{3}draws.jpg' -f (Get-Date -Format 'HHmmss-fff'), $kind, $fps, $draws
        $bmp.Save((Join-Path $dir $name), $jpeg, $encParams)
        $script:shots++
        return $true
    } finally { $g.Dispose(); $bmp.Dispose() }
}

$next = [DateTime]::Now
$f8Down = $false
while (-not $proc.HasExited) {
    if ($MaxShots -gt 0 -and $script:shots -ge $MaxShots) { break }
    $down = ([W]::GetAsyncKeyState(0x77) -band 0x8000) -ne 0   # F8
    if ($down -and -not $f8Down) {
        for ($b = 0; $b -lt $BurstCount; $b++) { [void](Save-Shot 'F8'); Start-Sleep -Milliseconds 150 }
        Write-Host "[$(Get-Date -Format HH:mm:ss)] F8 burst saved"
    }
    $f8Down = $down
    if ([DateTime]::Now -ge $next) {
        [void](Save-Shot 'auto')
        $next = [DateTime]::Now.AddSeconds($IntervalSeconds)
    }
    Start-Sleep -Milliseconds 40
}
$n = (Get-ChildItem $dir -Filter *.jpg).Count
Write-Host "Done: $n shots in $dir"
