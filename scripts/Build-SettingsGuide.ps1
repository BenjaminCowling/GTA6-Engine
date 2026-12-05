# Merge the hand-written guides (guide-work\curated-*.json) with the developer-comment reference
# (guide-work\*-raw.json, from Extract-Settings.ps1) into launcher\settings-guide.json.
param(
    [string]$LauncherDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'launcher'),
    [string]$WorkDir = "$env:LOCALAPPDATA\VIctory\launcher\guide-work"
)
$ErrorActionPreference = 'Stop'
$rv = Get-Content "$WorkDir\revictory-raw.json" -Raw | ConvertFrom-Json -AsHashtable
$sf = Get-Content "$WorkDir\scarlett-raw.json" -Raw | ConvertFrom-Json -AsHashtable
$curated = @{}
foreach ($f in Get-ChildItem $WorkDir -Filter 'curated-*.json') {
    foreach ($e in (Get-Content $f.FullName -Raw | ConvertFrom-Json -AsHashtable)) { $curated[$e.name] = $e }
}
$Categories = 'Display & frame rate', 'Upscaling & frame generation', 'Picture & detail', 'Lighting & reflections', 'HUD & overlay', 'Controls', 'Performance & threads', 'GPU memory', 'Shaders & pipelines', 'Streaming & textures', 'Stability & sync', 'Logging & diagnostics', 'Paths & hardware', 'Gameplay & cheats'
$Guess = [ordered]@{
    'LOG|DUMP|TRACE|RECORD|REC_|PROFILE|DEBUG|PANEL|STATS|CAPTURE|REPORT|COUNT|PROBE_LOG|CHECK|VERIFY|DIAG|WATCH|SPY|SAMPLE' = 'Logging & diagnostics'
    'CHEAT|GOD|WANTED|MONEY'                                           = 'Gameplay & cheats'
    'HUD|OVERLAY|MENU|STARTUP_CARD'                                    = 'HUD & overlay'
    'FSR|DLSS|FRAMEGEN|UPSCAL|XESS|STREAMLINE'                         = 'Upscaling & frame generation'
    'AMBIENT|REFLECT|LIGHT|SHADOW|SKY|SUN|FOG|RT_|BVH|RAY|PROBE'       = 'Lighting & reflections'
    'PAD|KBM|MOUSE|KEY|INPUT|CONTROLLER|GAMEPAD|RUMBLE'                = 'Controls'
    'TEXTURE|STREAM|DSTORAGE|LOAD|MIP|BAKE|EARLY|LEVELS'               = 'Streaming & textures'
    'PIPELINE|SHADER|RECOMP|PSO|FP16|MATH|WAVE|DXIL|SPIRV'             = 'Shaders & pipelines'
    'CARD|POOL|HEAP|MEM|_MB|_KB|BUDGET|RESIDENT|PAGE|BAR|RIPE|ALIAS'   = 'GPU memory'
    'THREAD|SPIN|WIDE|THIN|JOIN|BATCH|MERGE|ASYNC|QUEUE|PUMP|SUBMIT'   = 'Performance & threads'
    'FRAME|VSYNC|PRESENT|SWAP|OUTPUT|WINDOW|DISPLAY|BORDERLESS|FULLSCREEN|HDR|ULTRAWIDE|BINK' = 'Display & frame rate'
    'LOD|CULL|QUALITY|DETAIL|DOF|BLUR|VIGNETTE|_AA|SHARP'              = 'Picture & detail'
    'DIR$|PATH|ADAPTER|NVIDIA|AMD|INTEL|DEVICE'                        = 'Paths & hardware'
}
function Get-Title($n) { (Get-Culture).TextInfo.ToTitleCase((($n -replace '^VICTORY_', '') -replace '_', ' ').ToLower()) }

$all = @($rv.Keys) + @($sf.Keys) + @($curated.Keys) | Sort-Object -Unique | Where-Object { $_ -ne 'VICTORY_NAME' }
$out = [System.Collections.Generic.List[object]]::new()
foreach ($n in $all) {
    $engines = @(); if ($rv.ContainsKey($n)) { $engines += 'revictory' }; if ($sf.ContainsKey($n)) { $engines += 'scarlett' }
    $raw = if ($rv.ContainsKey($n)) { $rv[$n] } else { $sf[$n] }
    $live = [bool]($rv.ContainsKey($n) -and $rv[$n].live)
    $official = if ($rv.ContainsKey($n)) { @($rv[$n].launcherValues) } else { @() }
    if ($curated.ContainsKey($n)) {
        $c = $curated[$n]
        $cat = if ($c.category -in $Categories) { $c.category } else { 'Stability & sync' }
        $out.Add([ordered]@{ name = $n; curated = $true; category = $cat; title = $c.title; summary = $c.summary; guide = $c.guide
                values = @($c.values); range = [string]$c.range; engineDefault = [string]$c.engineDefault; risk = $(if ($c.risk -in 'safe','moderate','expert') { $c.risk } else { 'expert' })
                engines = $engines; live = $live; official = $official })
    } else {
        $cat = 'Internal & other'; foreach ($k in $Guess.Keys) { if ($n -match $k) { $cat = $Guess[$k]; break } }
        $notes = [string]$raw.notes
        $first = ($notes -split ' \| ')[0]; if ($first.Length -gt 220) { $first = $first.Substring(0, 217) + '...' }
        if (-not $first) { $first = 'No developer comment found for this setting.' }
        $out.Add([ordered]@{ name = $n; curated = $false; category = $cat; title = (Get-Title $n); summary = $first
                guide = if ($notes) { "Developer notes from the source code (technical):`r`n`r`n" + ($notes -replace ' \| ', "`r`n`r`n") } else { 'No developer comment was found for this setting. Read in: ' + ($raw.files -join ', ') }
                values = @(); range = ''; engineDefault = ''; risk = 'expert'; engines = $engines; live = $live; official = $official })
    }
}
$targetFile = Join-Path $LauncherDir 'settings-guide.json'
$out | ConvertTo-Json -Depth 5 | Set-Content $targetFile -Encoding utf8
"$($out.Count) settings ($(@($out | ? curated).Count) with full guides) -> $targetFile"
