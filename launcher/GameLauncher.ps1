# GTA VI engine launcher: pick the engine (ReVIctory / scarlett-fox), choose its options, play.
# It drives the per-engine launch scripts (which hold all the engine settings) through their
# RV_* / SF_* options, so there is one place for each engine's settings.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Workspace = Split-Path -Parent $Here
. (Join-Path $Here 'AdvancedSettings.ps1')

$LocalStateDir = "$env:LOCALAPPDATA\VIctory\launcher"
New-Item -ItemType Directory -Force $LocalStateDir | Out-Null
$SettingsFile = Join-Path $LocalStateDir 'settings.json'
$ExtraFile = Join-Path $LocalStateDir 'extra-settings.txt'
$CaptureScript = Join-Path $Workspace 'scripts\Play-WithCaptures.ps1'
$CaptureRoot = "$env:LOCALAPPDATA\VIctory\play-captures"

$Engines = [ordered]@{
    revictory = @{
        Title    = 'ReVIctory  (recommended)'
        Desc     = 'Newer engine. Series X picture at 1080p, about 17-30 fps. Built-in fullscreen. In game: F1 = menu, F3 = fps panel.'
        Launcher = Join-Path $Workspace 'Launch-ReVIctory-RX6700XT.cmd'
        Process  = 'victory-revictory'
        Data     = "$env:LOCALAPPDATA\revictory-data"
    }
    scarlett  = @{
        Title    = 'scarlett-fox  (fallback)'
        Desc     = 'Older engine. Series S at 1080p, about 15-22 fps; Series X renders 4K (8-10 fps). Fullscreen and fps bar via a helper.'
        Launcher = Join-Path $Workspace 'Launch-ScarlettFox-RX6700XT.cmd'
        Process  = 'victory-scarlett-fox-diag'
        Data     = "$env:LOCALAPPDATA\victory-scarlett-data"
    }
}

# ---- settings -------------------------------------------------------------------------------
$DefaultGameDir = if ($env:VICTORY_GAME_DIR) { $env:VICTORY_GAME_DIR } else { '' }
$Defaults = [ordered]@{
    engine = 'revictory'; gameDir = $DefaultGameDir; screenshots = $false; extra = ''
    rvConsole = 'series-x'; rvOutput = '1920x1080'; rvCap = '33.333'; rvFsr = '0'; rvFrameGen = $false
    rvBorderless = $true; rvSkipIntro = $false; rvWarm = $true
    sfConsole = 'series-s'; sfFullscreen = $true
}
$S = [ordered]@{}; foreach ($k in $Defaults.Keys) { $S[$k] = $Defaults[$k] }
# Your own VICTORY_* values per engine (Advanced settings window); applied last at launch.
$Overrides = @{ revictory = [ordered]@{}; scarlett = [ordered]@{} }
if (Test-Path $SettingsFile) {
    try {
        $saved = Get-Content $SettingsFile -Raw | ConvertFrom-Json -AsHashtable
        foreach ($k in $saved.Keys) { if ($S.Contains($k)) { $S[$k] = $saved[$k] } }
        foreach ($e in 'revictory', 'scarlett') {
            if ($saved.overrides -and $saved.overrides[$e]) { foreach ($k in ($saved.overrides[$e].Keys | Sort-Object)) { $Overrides[$e][$k] = [string]$saved.overrides[$e][$k] } }
        }
    } catch {}
}
# Older settings had one free-text box: move it to ReVIctory's list.
if ($S.extra) {
    foreach ($part in ($S.extra -split '[;\r\n]')) { if ($part.Trim() -match '^(VICTORY_[A-Z0-9_]+)\s*=\s*(.*)$') { $Overrides.revictory[$Matches[1]] = $Matches[2].Trim() } }
    $S.extra = ''
}

# ---- look -----------------------------------------------------------------------------------
$Bg = [System.Drawing.Color]::FromArgb(28, 28, 32); $Panel = [System.Drawing.Color]::FromArgb(40, 40, 46)
$Fg = [System.Drawing.Color]::FromArgb(235, 235, 240); $Dim = [System.Drawing.Color]::FromArgb(160, 160, 170)
$Accent = [System.Drawing.Color]::FromArgb(236, 72, 153)
$Font = New-Object System.Drawing.Font('Segoe UI', 10)
$Bold = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$ToolTips = New-Object System.Windows.Forms.ToolTip; $ToolTips.AutoPopDelay = 15000

function New-Label($text, $x, $y, $w = 160, $font = $Font, $color = $Fg) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = [System.Drawing.Point]::new($x, $y); $l.Size = [System.Drawing.Size]::new($w, 24)
    $l.Font = $font; $l.ForeColor = $color; $l
}
function New-Combo($items, $selected, $x, $y, $w = 300, $tip = '') {
    # $items: ordered hashtable  value -> label
    $c = New-Object System.Windows.Forms.ComboBox
    $c.DropDownStyle = 'DropDownList'; $c.Location = [System.Drawing.Point]::new($x, $y); $c.Width = $w; $c.Font = $Font
    $c.BackColor = $Panel; $c.ForeColor = $Fg; $c.FlatStyle = 'Flat'
    $c.Tag = @($items.Keys)
    foreach ($v in $items.Keys) { [void]$c.Items.Add($items[$v]) }
    $i = [array]::IndexOf(@($items.Keys), [string]$selected); $c.SelectedIndex = [math]::Max(0, $i)
    if ($tip) { $ToolTips.SetToolTip($c, $tip) }
    $c
}
function Get-ComboValue($c) { @($c.Tag)[$c.SelectedIndex] }
function New-Check($text, $checked, $x, $y, $w = 460, $tip = '') {
    $b = New-Object System.Windows.Forms.CheckBox
    $b.Text = $text; $b.Checked = [bool]$checked; $b.Location = [System.Drawing.Point]::new($x, $y); $b.Size = [System.Drawing.Size]::new($w, 26)
    $b.Font = $Font; $b.ForeColor = $Fg
    if ($tip) { $ToolTips.SetToolTip($b, $tip) }
    $b
}
function New-Button($text, $x, $y, $w, $h, $primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = [System.Drawing.Point]::new($x, $y); $b.Size = [System.Drawing.Size]::new($w, $h)
    $b.FlatStyle = 'Flat'; $b.Font = if ($primary) { New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold) } else { $Font }
    $b.BackColor = if ($primary) { $Accent } else { $Panel }; $b.ForeColor = [System.Drawing.Color]::White
    $b.FlatAppearance.BorderColor = if ($primary) { $Accent } else { [System.Drawing.Color]::FromArgb(70, 70, 80) }
    $b
}

# ---- window ---------------------------------------------------------------------------------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'GTA VI Launcher  -  RX 6700 XT'; $form.ClientSize = [System.Drawing.Size]::new(560, 700)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedSingle'; $form.MaximizeBox = $false
$form.BackColor = $Bg; $form.ForeColor = $Fg; $form.Font = $Font

$form.Controls.Add((New-Label 'GTA VI Launcher' 20 14 400 (New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold))))
$form.Controls[0].Height = 34

# Engine choice
$form.Controls.Add((New-Label 'Engine' 20 58 200 $Bold $Accent))
$rbRe = New-Object System.Windows.Forms.RadioButton; $rbRe.Text = $Engines.revictory.Title; $rbRe.Location = [System.Drawing.Point]::new(24, 84); $rbRe.Size = [System.Drawing.Size]::new(240, 26); $rbRe.ForeColor = $Fg
$rbSf = New-Object System.Windows.Forms.RadioButton; $rbSf.Text = $Engines.scarlett.Title; $rbSf.Location = [System.Drawing.Point]::new(280, 84); $rbSf.Size = [System.Drawing.Size]::new(240, 26); $rbSf.ForeColor = $Fg
$lblDesc = New-Label '' 24 112 516 $Font $Dim; $lblDesc.Height = 42
$form.Controls.AddRange(@($rbRe, $rbSf, $lblDesc))

# Options box (one panel per engine, same place)
$form.Controls.Add((New-Label 'Options' 20 160 200 $Bold $Accent))
function New-OptionsPanel { $p = New-Object System.Windows.Forms.Panel; $p.Location = [System.Drawing.Point]::new(20, 186); $p.Size = [System.Drawing.Size]::new(520, 250); $p.BackColor = $Panel; $p }

# ReVIctory options
$pRe = New-OptionsPanel
$cRvConsole = New-Combo ([ordered]@{ 'series-x' = 'Series X  (best picture)'; 'series-s' = 'Series S' }) $S.rvConsole 190 12 310 'Which Xbox the game thinks it runs on. Series X has the better picture.'
$cRvOutput = New-Combo ([ordered]@{ '1920x1080' = '1920 x 1080  (recommended)'; '1280x720' = '1280 x 720  (fastest)'; '1920x1200' = '1920 x 1200  fill screen (experimental)'; '2560x1440' = '2560 x 1440  (slower)'; '3840x2160' = '3840 x 2160  stock 4K (slow)' }) $S.rvOutput 190 46 310 'The resolution the game renders its picture at. Lower = faster.'
$cRvCap = New-Combo ([ordered]@{ '33.333' = '30 fps  (smoothest pacing)'; '25.000' = '40 fps'; '16.667' = '60 fps'; '0.000' = 'Uncapped' }) $S.rvCap 190 80 310 'Frame limit. Calm scenes have headroom above 30; heavy scenes run 17-20 fps either way.'
$cRvFsr = New-Combo ([ordered]@{ '0' = 'Off  (game''s own)'; 'quality' = 'FSR Quality'; 'balanced' = 'FSR Balanced'; 'performance' = 'FSR Performance'; 'ultra-performance' = 'FSR Ultra Performance' }) $S.rvFsr 190 114 310 'AMD FSR 3.1 renders below the output resolution and upscales. Needed for frame generation.'
$chRvFg = New-Check 'Frame generation  (about 2x frames shown; needs FSR on)' $S.rvFrameGen 14 148 490 'AMD FSR frame generation inserts in-between frames: smoother motion, not faster response.'
$chRvBorderless = New-Check 'Fullscreen  (borderless, black bars on 16:10 screens)' $S.rvBorderless 14 176 490
$chRvSkip = New-Check 'Skip the startup intro movie' $S.rvSkipIntro 14 204 240
$chRvWarm = New-Check 'Build new pipelines first' $S.rvWarm 270 204 240 'A few seconds before each start; avoids the black world while pipelines compile in game.'
$pRe.Controls.AddRange(@((New-Label 'Console' 14 14), $cRvConsole, (New-Label 'Resolution' 14 48), $cRvOutput, (New-Label 'Frame cap' 14 82), $cRvCap, (New-Label 'Upscaler' 14 116), $cRvFsr, $chRvFg, $chRvBorderless, $chRvSkip, $chRvWarm))
$syncFg = { $chRvFg.Enabled = (Get-ComboValue $cRvFsr) -ne '0'; if (-not $chRvFg.Enabled) { $chRvFg.Checked = $false } }
$cRvFsr.Add_SelectedIndexChanged($syncFg); & $syncFg

# scarlett-fox options
$pSf = New-OptionsPanel
$cSfConsole = New-Combo ([ordered]@{ 'series-s' = 'Series S  (faster, 15-22 fps)'; 'series-x' = 'Series X  (better picture, 8-10 fps)' }) $S.sfConsole 190 12 310 'scarlett-fox renders Series X at 4K, which halves the frame rate on this card.'
$lblSfCap = New-Label 'No frame cap setting: scarlett-fox runs at the game''s own pace.' 14 48 490 $Font $Dim
$chSfFull = New-Check 'Fullscreen with fps bar  (borderless helper)' $S.sfFullscreen 14 82 490
$pSf.Controls.AddRange(@((New-Label 'Console' 14 14), $cSfConsole, $lblSfCap, $chSfFull))
$form.Controls.AddRange(@($pRe, $pSf))

# Common
$form.Controls.Add((New-Label 'General' 20 446 200 $Bold $Accent))
$form.Controls.Add((New-Label 'Game folder' 24 476 100))
$tbGame = New-Object System.Windows.Forms.TextBox; $tbGame.Text = $S.gameDir; $tbGame.Location = [System.Drawing.Point]::new(128, 474); $tbGame.Width = 320; $tbGame.BackColor = $Panel; $tbGame.ForeColor = $Fg; $tbGame.BorderStyle = 'FixedSingle'
$tbGame.PlaceholderText = 'Select folder containing game_scarlett_master.exe...'
$btBrowse = New-Button 'Browse' 456 472 84 28
$chShots = New-Check 'Screenshot mode  (one every 10 s, F8 = burst of 5)' $S.screenshots 24 506 500 'Saves pictures of the game window to play-captures, for checking glitches afterwards.'
$form.Controls.Add((New-Label 'Advanced' 24 548 90))
$lblAdv = New-Label '' 118 548 240 $Font $Dim
$btAdv = New-Button 'Advanced settings...' 366 542 174 34
$ToolTips.SetToolTip($btAdv, 'Every engine setting, with a guide to each. Your values are kept per engine and applied last.')
$form.Controls.AddRange(@($tbGame, $btBrowse, $chShots, $lblAdv, $btAdv))

# Buttons + status
$btPlay = New-Button 'PLAY' 20 606 250 52 $true
$btPrep = New-Button 'Prepare shaders && pipelines' 282 606 258 24
$btShots = New-Button 'Screenshots' 282 634 126 24
$btSaves = New-Button 'Save folder' 414 634 126 24
$lblStatus = New-Label 'Ready.' 20 668 520 $Font $Dim
$ToolTips.SetToolTip($btPrep, 'Translate all shaders and build recorded pipelines without starting the game (after an engine or driver update).')
$form.Controls.AddRange(@($btPlay, $btPrep, $btShots, $btSaves, $lblStatus))

# ---- behaviour ------------------------------------------------------------------------------
function Get-EngineKey { if ($rbSf.Checked) { 'scarlett' } else { 'revictory' } }
function Update-Engine {
    $e = $Engines[(Get-EngineKey)]
    $lblDesc.Text = $e.Desc
    $pRe.Visible = $rbRe.Checked; $pSf.Visible = $rbSf.Checked
    $n = $Overrides[(Get-EngineKey)].Count
    $lblAdv.Text = if ($n) { "$n change$(if ($n -ne 1) { 's' }) of your own" } else { 'Engine defaults' }
    $lblAdv.ForeColor = if ($n) { $Accent } else { $Dim }
}
$rbRe.Add_CheckedChanged({ Update-Engine }); $rbSf.Add_CheckedChanged({ Update-Engine })
if ($S.engine -eq 'scarlett') { $rbSf.Checked = $true } else { $rbRe.Checked = $true }
Update-Engine

function Save-Settings {
    $S.engine = Get-EngineKey; $S.gameDir = $tbGame.Text.Trim(); $S.screenshots = $chShots.Checked
    $S.rvConsole = Get-ComboValue $cRvConsole; $S.rvOutput = Get-ComboValue $cRvOutput; $S.rvCap = Get-ComboValue $cRvCap; $S.rvFsr = Get-ComboValue $cRvFsr
    $S.rvFrameGen = $chRvFg.Checked; $S.rvBorderless = $chRvBorderless.Checked; $S.rvSkipIntro = $chRvSkip.Checked; $S.rvWarm = $chRvWarm.Checked
    $S.sfConsole = Get-ComboValue $cSfConsole; $S.sfFullscreen = $chSfFull.Checked
    $all = [ordered]@{}; foreach ($k in $S.Keys) { if ($k -ne 'extra') { $all[$k] = $S[$k] } }
    $all.overrides = $Overrides
    $all | ConvertTo-Json -Depth 4 | Set-Content $SettingsFile -Encoding utf8
}

function Get-RunningGame {
    foreach ($k in $Engines.Keys) { if (Get-Process $Engines[$k].Process -ErrorAction SilentlyContinue) { return $k } }
    $null
}

# Your own values for the selected engine as VICTORY_NAME=value lines (an empty value unsets it).
# Characters cmd.exe would misread are refused here as well as in the window.
function Get-ExtraLines {
    $ok = @(); $bad = @()
    $o = $Overrides[(Get-EngineKey)]
    foreach ($k in $o.Keys) {
        if ($k -match '^VICTORY_[A-Z0-9_]+$' -and $o[$k] -notmatch '["&|<>^%!\r\n]') { $ok += "$k=$($o[$k])" } else { $bad += "$k=$($o[$k])" }
    }
    [pscustomobject]@{ Ok = $ok; Bad = $bad }
}

function Set-ChildEnv([string]$mode) {
    # Start from a clean slate so nothing from an earlier start leaks into this one.
    Get-ChildItem Env: | Where-Object { $_.Name -like 'VICTORY_*' -or $_.Name -like 'RV_*' -or $_.Name -like 'SF_*' -or $_.Name -in 'LAUNCH_MODE', 'LAUNCHER_EXTRA_FILE' } | ForEach-Object { Remove-Item "Env:$($_.Name)" }
    $env:VICTORY_GAME_DIR = $tbGame.Text.Trim()
    if ($mode) { $env:LAUNCH_MODE = $mode }
    if ($rbRe.Checked) {
        $env:RV_CONSOLE = Get-ComboValue $cRvConsole; $env:RV_OUTPUT = Get-ComboValue $cRvOutput; $env:RV_CAP = Get-ComboValue $cRvCap
        $env:RV_FSR = Get-ComboValue $cRvFsr; $env:RV_FRAMEGEN = if ($chRvFg.Checked) { '1' } else { '0' }
        $env:RV_BORDERLESS = if ($chRvBorderless.Checked) { '1' } else { '0' }; $env:RV_SKIP_INTRO = if ($chRvSkip.Checked) { '1' } else { '0' }
        $env:RV_WARM = if ($chRvWarm.Checked) { '1' } else { '0' }
    } else {
        $env:SF_CONSOLE = Get-ComboValue $cSfConsole; $env:SF_FULLSCREEN = if ($chSfFull.Checked) { '1' } else { '0' }
    }
    $ok = (Get-ExtraLines).Ok
    if ($ok.Count) { $ok | Set-Content $ExtraFile -Encoding ascii; $env:LAUNCHER_EXTRA_FILE = $ExtraFile } else { Remove-Item $ExtraFile -ErrorAction SilentlyContinue }
}
function Clear-ChildEnv { Get-ChildItem Env: | Where-Object { $_.Name -like 'VICTORY_*' -or $_.Name -like 'RV_*' -or $_.Name -like 'SF_*' -or $_.Name -in 'LAUNCH_MODE', 'LAUNCHER_EXTRA_FILE' } | ForEach-Object { Remove-Item "Env:$($_.Name)" } }

function Test-Ready {
    if (-not $tbGame.Text.Trim() -or -not (Test-Path (Join-Path $tbGame.Text.Trim() 'game_scarlett_master.exe'))) {
        [void][System.Windows.Forms.MessageBox]::Show("game_scarlett_master.exe was not found in:`n$($tbGame.Text)`n`nClick Browse to select your game directory.", 'Game folder', 'OK', 'Warning'); return $false
    }
    $bad = (Get-ExtraLines).Bad
    if ($bad.Count) {
        [void][System.Windows.Forms.MessageBox]::Show("These advanced settings are not in the form VICTORY_NAME=value (or use characters like & | < > `" % !):`n`n$($bad -join "`n")", 'Advanced settings', 'OK', 'Warning'); return $false
    }
    $running = Get-RunningGame
    if ($running) { [void][System.Windows.Forms.MessageBox]::Show("$($Engines[$running].Title.Split(' ')[0]) is already running. Close it first.", 'Game running', 'OK', 'Information'); return $false }
    if (-not (Test-Path $Engines[(Get-EngineKey)].Launcher)) { [void][System.Windows.Forms.MessageBox]::Show("Launch script missing:`n$($Engines[(Get-EngineKey)].Launcher)", 'Missing file', 'OK', 'Error'); return $false }
    $true
}

$btPlay.Add_Click({
    if (-not (Test-Ready)) { return }
    Save-Settings
    $e = $Engines[(Get-EngineKey)]
    Set-ChildEnv ''
    try {
        if ($chShots.Checked) {
            Start-Process pwsh -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$CaptureScript`"", '-Launcher', "`"$($e.Launcher)`"", '-ProcessName', $e.Process) -WindowStyle Minimized
        } else {
            Start-Process $env:ComSpec -ArgumentList @('/c', "`"$($e.Launcher)`"") -WindowStyle Minimized
        }
        $lblStatus.Text = "Starting $($e.Title.Split(' ')[0])..."
    } finally { Clear-ChildEnv }
})
$btPrep.Add_Click({
    if (-not (Test-Ready)) { return }
    Save-Settings
    $e = $Engines[(Get-EngineKey)]
    Set-ChildEnv 'prepare'
    try { Start-Process $env:ComSpec -ArgumentList @('/c', "`"$($e.Launcher)`"") ; $lblStatus.Text = "Preparing $($e.Title.Split(' ')[0]) (see the console window)..." } finally { Clear-ChildEnv }
})
$btAdv.Add_Click({
    $key = Get-EngineKey
    $r = Show-AdvancedWindow $key $Overrides[$key]
    if ($null -ne $r) { $Overrides[$key] = $r; Update-Engine; try { Save-Settings } catch {} }
})
$btBrowse.Add_Click({
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = 'The folder that contains game_scarlett_master.exe'; $d.SelectedPath = $tbGame.Text
    if ($d.ShowDialog() -eq 'OK') { $tbGame.Text = $d.SelectedPath }
})
$btShots.Add_Click({ New-Item -ItemType Directory -Force $CaptureRoot | Out-Null; Start-Process explorer.exe $CaptureRoot })
$btSaves.Add_Click({ $d = $Engines[(Get-EngineKey)].Data; New-Item -ItemType Directory -Force $d | Out-Null; Start-Process explorer.exe $d })

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 1500
$timer.Add_Tick({
    $running = Get-RunningGame
    $btPlay.Enabled = -not $running; $btPrep.Enabled = -not $running
    $btPlay.BackColor = if ($running) { $Panel } else { $Accent }
    if ($running) { $lblStatus.Text = "$($Engines[$running].Title.Split(' ')[0]) is running. Close the game to start again." }
    elseif ($lblStatus.Text -like '* is running.*') { $lblStatus.Text = 'Ready.' }
})
$timer.Start()
$form.Add_FormClosing({ $timer.Stop(); try { Save-Settings } catch {} })
[void]$form.ShowDialog()
