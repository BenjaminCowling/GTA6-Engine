# Pull every VICTORY_* setting an engine's source reads, with the developers' comments around
# each place it is read. Output: JSON  name -> { files, notes, live, launcherValues }.
param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Out
)
$ErrorActionPreference = 'Stop'
$files = Get-ChildItem $Source -Recurse -Include *.rs -File | Where-Object { $_.FullName -notmatch '\\(target|tests|benches|xtask)\\' }
$db = @{}
function Get-Entry($n) { if (-not $db.ContainsKey($n)) { $db[$n] = [ordered]@{ files = [System.Collections.Generic.List[string]]::new(); notes = [System.Collections.Generic.List[string]]::new(); live = $false; launcherValues = [System.Collections.Generic.List[string]]::new() } }; $db[$n] }
function Add-Note($e, [string]$t) {
    $t = ($t -replace '\s+', ' ').Trim()
    if ($t.Length -lt 8) { return }
    foreach ($x in $e.notes) { if ($x -eq $t -or $x.Contains($t)) { return } }
    if ($e.notes.Count -lt 6) { $e.notes.Add($t) }
}
function Get-CommentAbove($lines, [int]$i) {
    $buf = @(); $j = $i - 1
    while ($j -ge 0 -and $lines[$j].Trim() -match '^#\[') { $j-- }
    while ($j -ge 0 -and $lines[$j].Trim() -match '^//') { $buf = , ($lines[$j].Trim() -replace '^//[/!]?\s?', '') + $buf; $j--; if ($buf.Count -ge 14) { break } }
    $buf -join ' '
}
$nameRx = [regex]'VICTORY_[A-Z0-9_]*[A-Z0-9]'
foreach ($f in $files) {
    $lines = [System.IO.File]::ReadAllLines($f.FullName)
    $rel = $f.FullName.Substring($Source.Length + 1)
    # Lines inside #[cfg(test)] mod ... { } blocks (anywhere in the file) are skipped.
    $skip = New-Object bool[] $lines.Count
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        if ($lines[$i] -match '^\s*#\[cfg\(test\)\]' -and $lines[$i + 1] -match '^\s*(pub(\([a-z]+\))?\s+)?mod\s+\w+\s*\{') {
            $depth = 0; $j = $i + 1
            do { $depth += ([regex]::Matches($lines[$j], '\{')).Count - ([regex]::Matches($lines[$j], '\}')).Count; $skip[$j] = $true; $j++ } while ($j -lt $lines.Count -and $depth -gt 0)
            $i = $j - 1
        }
    }
    $isChoices = $rel -like '*launcher\choices.rs'; $isLive = $rel -like '*src\live.rs'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($skip[$i]) { continue }
        $line = $lines[$i]
        if ($line -notmatch 'VICTORY_') { continue }
        $isComment = $line.Trim() -match '^//'
        foreach ($m in $nameRx.Matches($line)) {
            $n = $m.Value
            if ($isComment) {
                # A comment that names the setting: keep the sentence around it.
                if ($db.ContainsKey($n) -or $line -match "$n\s*=|``$n") { Add-Note (Get-Entry $n) ((Get-CommentAbove $lines ($i + 1)) ) }
                continue
            }
            if ($line -notmatch "`"$n`"") { continue }   # only string literals = places it is read/set
            $e = Get-Entry $n
            if ($isChoices) { if ($line -match "`"$n`",\s*`"([^`"]*)`"") { if (-not $e.launcherValues.Contains($Matches[1])) { $e.launcherValues.Add($Matches[1]) } }; continue }
            if ($isLive) { $e.live = $true }
            if (-not $e.files.Contains($rel) -and $e.files.Count -lt 4) { $e.files.Add($rel) }
            Add-Note $e (Get-CommentAbove $lines $i)
            if ($line -match '//\s*(.+)$') { Add-Note $e $Matches[1] }
            # doc comment of the enclosing function
            for ($k = $i - 1; $k -ge [math]::Max(0, $i - 80); $k--) {
                if ($lines[$k] -match '^\s*(pub(\([a-z]+\))?\s+)?(const\s+)?(unsafe\s+)?fn\s') { Add-Note $e (Get-CommentAbove $lines $k); break }
            }
        }
    }
}
$result = [ordered]@{}
foreach ($n in ($db.Keys | Sort-Object)) {
    $e = $db[$n]
    $notes = ($e.notes -join ' | '); if ($notes.Length -gt 900) { $notes = $notes.Substring(0, 900) + '...' }
    $result[$n] = [ordered]@{ files = @($e.files); notes = $notes; live = $e.live; launcherValues = @($e.launcherValues) }
}
$result | ConvertTo-Json -Depth 4 | Set-Content $Out -Encoding utf8
"$($result.Count) settings -> $Out"
