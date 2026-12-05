# Borderless "fullscreen" for the victory game window: removes the border, fits the window to the
# monitor at 16:9 (1920x1080 centred on a 1920x1200 screen) and puts a black backdrop behind it that
# also covers the taskbar. Alt-tab works: when another app is in front, the backdrop hides and nothing
# stays on top. Exits when the game exits.
param(
    [string]$ProcessName = 'victory-scarlett-fox-diag',
    [double]$Aspect = 16 / 9,
    [int]$WaitSeconds = 180
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class FW {
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint f);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
    public static string Title(IntPtr h) { var s = new System.Text.StringBuilder(256); GetWindowTextW(h, s, 256); return s.ToString(); }
    public static readonly IntPtr TOPMOST = new IntPtr(-1), NOTOPMOST = new IntPtr(-2);
    public const int GWL_STYLE = -16;
    public const long WS_POPUP = 0x80000000L, WS_VISIBLE = 0x10000000L;
    public const uint SWP_NOMOVE = 0x2, SWP_NOSIZE = 0x1, SWP_NOACTIVATE = 0x10, SWP_FRAMECHANGED = 0x20, SWP_SHOWWINDOW = 0x40;
}
'@
[void][FW]::SetProcessDPIAware()

$proc = $null
for ($i = 0; $i -lt $WaitSeconds * 2 -and -not $proc; $i++) {
    $proc = Get-Process $ProcessName -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if (-not $proc) { Start-Sleep -Milliseconds 500 }
}
if (-not $proc) { exit 1 }
$game = $proc.MainWindowHandle
Start-Sleep -Seconds 2   # let the title finish creating its swap chain

# The monitor the window is on, and the largest 16:9 rectangle centred in it.
$screen = [System.Windows.Forms.Screen]::FromHandle($game).Bounds
$w = $screen.Width; $h = [int][math]::Round($w / $Aspect)
if ($h -gt $screen.Height) { $h = $screen.Height; $w = [int][math]::Round($h * $Aspect) }
$x = $screen.X + [int](($screen.Width - $w) / 2); $y = $screen.Y + [int](($screen.Height - $h) / 2)

[void][FW]::SetWindowLongPtr($game, [FW]::GWL_STYLE, [IntPtr]([FW]::WS_POPUP -bor [FW]::WS_VISIBLE))

$back = New-Object System.Windows.Forms.Form
$back.FormBorderStyle = 'None'; $back.BackColor = [System.Drawing.Color]::Black
$back.StartPosition = 'Manual'; $back.Bounds = $screen; $back.ShowInTaskbar = $false
$back.Text = 'victory backdrop'
$back.Add_Click({ [void][FW]::SetForegroundWindow($game) })

# FPS readout (from the game's window title) in the black bar above the picture.
$fpsLabel = New-Object System.Windows.Forms.Label
$fpsLabel.AutoSize = $true
$fpsLabel.ForeColor = [System.Drawing.Color]::Yellow
$fpsLabel.BackColor = [System.Drawing.Color]::Black
$fpsLabel.Font = New-Object System.Drawing.Font('Consolas', 14, [System.Drawing.FontStyle]::Bold)
$barHeight = $y - $screen.Y
$fpsLabel.Location = New-Object System.Drawing.Point(12, [math]::Max(0, [int](($barHeight - 24) / 2)))
$fpsLabel.Add_Click({ [void][FW]::SetForegroundWindow($game) })
$back.Controls.Add($fpsLabel)
$back.Show()

function Set-Front {
    $back.Visible = $true
    [void][FW]::SetWindowPos($back.Handle, [FW]::TOPMOST, 0, 0, 0, 0, [FW]::SWP_NOMOVE -bor [FW]::SWP_NOSIZE -bor [FW]::SWP_NOACTIVATE)
    [void][FW]::SetWindowPos($game, [FW]::TOPMOST, $x, $y, $w, $h, [FW]::SWP_FRAMECHANGED -bor [FW]::SWP_SHOWWINDOW)
}
function Set-Back {
    [void][FW]::SetWindowPos($game, [FW]::NOTOPMOST, 0, 0, 0, 0, [FW]::SWP_NOMOVE -bor [FW]::SWP_NOSIZE -bor [FW]::SWP_NOACTIVATE)
    [void][FW]::SetWindowPos($back.Handle, [FW]::NOTOPMOST, 0, 0, 0, 0, [FW]::SWP_NOMOVE -bor [FW]::SWP_NOSIZE -bor [FW]::SWP_NOACTIVATE)
    $back.Visible = $false
}

Set-Front
[void][FW]::SetForegroundWindow($game)
$front = $true
$tick = 0
while (-not $proc.HasExited -and [FW]::IsWindow($game)) {
    [System.Windows.Forms.Application]::DoEvents()
    if (($tick++ % 5) -eq 0) {
        # "Scarlett | Grand Theft Auto VI | 18.4 FPS | 54.4 ms | 3025 draws" -> "18.4 FPS | 54.4 ms | 3025 draws"
        $t = [FW]::Title($game)
        $i = $t.IndexOf(' FPS')
        if ($i -gt 0) { $s = $t.LastIndexOf('|', $i); $fpsLabel.Text = $t.Substring($s + 1).Trim() }
    }
    $fg = [FW]::GetForegroundWindow()
    $ours = ($fg -eq $game) -or ($fg -eq $back.Handle)
    if ($ours -and -not $front) { Set-Front; $front = $true }
    elseif (-not $ours -and $front) { Set-Back; $front = $false }
    Start-Sleep -Milliseconds 100
}
$back.Close()
