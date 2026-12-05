# Advanced settings window for GameLauncher.ps1: browse every VICTORY_* setting the selected engine
# reads, read its guide, and set your own value (stored per engine, applied last at launch).
# Dot-sourced by GameLauncher.ps1; uses its colour/font variables.

$GuideFile = Join-Path $Here 'settings-guide.json'
$script:Guide = $null
function Get-Guide {
    if (-not $script:Guide) {
        if (Test-Path $GuideFile) { $script:Guide = @(Get-Content $GuideFile -Raw | ConvertFrom-Json) } else { $script:Guide = @() }
    }
    $script:Guide
}

# Values the engine's launch script sets today (so the window can show "the script sets X").
function Get-ScriptValues([string]$cmdPath) {
    $v = @{}
    if (-not (Test-Path $cmdPath)) { return $v }
    foreach ($line in [System.IO.File]::ReadAllLines($cmdPath)) {
        $t = $line.Trim()
        if ($t -match '^(rem|::)') { continue }
        if ($t -match 'set\s+"?(VICTORY_[A-Z0-9_]+)=([^"]*)"?\s*$') {
            $n = $Matches[1]; $val = $Matches[2]
            if ($val -match '%RV_|%SF_') { $val = '(from the main window)' }
            elseif ($val -match '%') { $val = '(computed by the script)' }
            if ($t -match '^if\s') { if (-not $v.ContainsKey($n)) { $v[$n] = "$val  (only in some cases)" } }
            else { $v[$n] = $val }
        }
    }
    $v
}

function Test-ValueText([string]$s) { $s -notmatch '["&|<>^%!\r\n]' }

$RiskText = @{ safe = 'Safe'; moderate = 'Moderate'; expert = 'Expert' }
$RiskColor = @{
    safe     = [System.Drawing.Color]::FromArgb(120, 220, 140)
    moderate = [System.Drawing.Color]::FromArgb(240, 190, 90)
    expert   = [System.Drawing.Color]::FromArgb(240, 110, 110)
}

function Show-AdvancedWindow([string]$engineKey, [System.Collections.IDictionary]$overrides) {
    $eng = $Engines[$engineKey]
    $engName = $eng.Title.Split(' ')[0]
    $scriptVals = Get-ScriptValues $eng.Launcher
    $all = @(Get-Guide | Where-Object { $engineKey -in $_.engines }); $script:all = $all
    if (-not $all.Count) {
        [void][System.Windows.Forms.MessageBox]::Show("The settings guide was not found:`n$GuideFile", 'Advanced settings', 'OK', 'Warning'); return $null
    }
    # Work on a copy: Cancel throws it away.
    $work = [ordered]@{}; foreach ($k in $overrides.Keys) { $work[$k] = [string]$overrides[$k] }

    $f = New-Object System.Windows.Forms.Form
    $f.Text = "Advanced settings  -  $engName"; $f.ClientSize = [System.Drawing.Size]::new(1180, 760); $f.MinimumSize = [System.Drawing.Size]::new(980, 600)
    $f.StartPosition = 'CenterParent'; $f.BackColor = $Bg; $f.ForeColor = $Fg; $f.Font = $Font

    $head = New-Label "Advanced settings for $engName" 16 10 700 (New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)); $head.Height = 30
    $sub = New-Label "$($all.Count) settings this engine reads. Your values are applied last, over the launch script. Hover a row or click it for its guide." 18 42 1100 $Font $Dim

    $tbSearch = New-Object System.Windows.Forms.TextBox; $tbSearch.Location = [System.Drawing.Point]::new(18, 72); $tbSearch.Width = 300; $tbSearch.BackColor = $Panel; $tbSearch.ForeColor = $Fg; $tbSearch.BorderStyle = 'FixedSingle'
    $tbSearch.PlaceholderText = 'Search names and guides...'
    $cats = @('All with full guides', 'Your changes', 'Set by the launch script', 'Adjustable live in F1 menu') + @($all | Where-Object curated | ForEach-Object category | Sort-Object -Unique) + @('Reference: every setting (technical)')
    $cbCat = New-Object System.Windows.Forms.ComboBox; $cbCat.DropDownStyle = 'DropDownList'; $cbCat.Location = [System.Drawing.Point]::new(330, 71); $cbCat.Width = 300; $cbCat.BackColor = $Panel; $cbCat.ForeColor = $Fg; $cbCat.FlatStyle = 'Flat'
    foreach ($c in $cats) { [void]$cbCat.Items.Add($c) }; $cbCat.SelectedIndex = 0
    $lblCount = New-Label '' 644 74 300 $Font $Dim

    $lv = New-Object System.Windows.Forms.ListView
    $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.MultiSelect = $false; $lv.HideSelection = $false
    $lv.Location = [System.Drawing.Point]::new(18, 106); $lv.Size = [System.Drawing.Size]::new(640, 590); $lv.Anchor = 'Top,Bottom,Left'
    $lv.BackColor = $Panel; $lv.ForeColor = $Fg; $lv.BorderStyle = 'FixedSingle'; $lv.ShowItemToolTips = $true
    [void]$lv.Columns.Add('Setting', 200); [void]$lv.Columns.Add('Your value', 110); [void]$lv.Columns.Add('Launch script', 120); [void]$lv.Columns.Add('Risk', 70); [void]$lv.Columns.Add('Category', 120)

    # Right: guide + editor
    $rt = New-Object System.Windows.Forms.RichTextBox
    $rt.Location = [System.Drawing.Point]::new(672, 106); $rt.Size = [System.Drawing.Size]::new(490, 452); $rt.Anchor = 'Top,Bottom,Left,Right'
    $rt.ReadOnly = $true; $rt.BackColor = $Panel; $rt.ForeColor = $Fg; $rt.BorderStyle = 'None'; $rt.DetectUrls = $false

    $ed = New-Object System.Windows.Forms.Panel; $ed.Location = [System.Drawing.Point]::new(672, 566); $ed.Size = [System.Drawing.Size]::new(490, 130); $ed.Anchor = 'Bottom,Left,Right'; $ed.BackColor = $Panel
    $lblVal = New-Label 'Your value' 10 10 100
    $cbVal = New-Object System.Windows.Forms.ComboBox; $cbVal.DropDownStyle = 'DropDown'; $cbVal.Location = [System.Drawing.Point]::new(110, 8); $cbVal.Width = 368; $cbVal.Anchor = 'Top,Left,Right'
    $cbVal.BackColor = $Bg; $cbVal.ForeColor = $Fg
    $lblHint = New-Label '' 110 36 370 $Font $Dim; $lblHint.Anchor = 'Top,Left,Right'
    $btSet = New-Button 'Use this value' 10 66 150 30 $false; $btSet.BackColor = $Accent; $btSet.FlatAppearance.BorderColor = $Accent
    $btUnset = New-Button 'Turn off (unset)' 168 66 150 30
    $btClear = New-Button 'Remove my change' 326 66 152 30
    $lblEdit = New-Label '' 10 102 470 $Font $Dim
    $ed.Controls.AddRange(@($lblVal, $cbVal, $lblHint, $btSet, $btUnset, $btClear, $lblEdit))
    $ToolTips.SetToolTip($btUnset, 'Removes the variable entirely for this engine, even if the launch script sets it (the engine then uses its built-in default).')
    $ToolTips.SetToolTip($btClear, 'Forget your value: the launch script''s value (or the engine default) applies again.')

    $btImport = New-Button 'Paste settings...' 18 712 140 32; $btImport.Anchor = 'Bottom,Left'
    $btCopy = New-Button 'Copy my changes' 166 712 140 32; $btCopy.Anchor = 'Bottom,Left'
    $btReset = New-Button 'Remove all my changes' 314 712 180 32; $btReset.Anchor = 'Bottom,Left'
    $btOk = New-Button 'Save' 932 712 110 32; $btOk.Anchor = 'Bottom,Right'; $btOk.BackColor = $Accent; $btOk.FlatAppearance.BorderColor = $Accent
    $btCancel = New-Button 'Cancel' 1052 712 110 32; $btCancel.Anchor = 'Bottom,Right'
    $f.Controls.AddRange(@($head, $sub, $tbSearch, $cbCat, $lblCount, $lv, $rt, $ed, $btImport, $btCopy, $btReset, $btOk, $btCancel))
    $f.AcceptButton = $null; $f.CancelButton = $btCancel

    $script:advSel = $null
    function Write-Rt([string]$text, $font = $Font, $color = $Fg) {
        $rt.SelectionStart = $rt.TextLength; $rt.SelectionLength = 0
        $rt.SelectionFont = $font; $rt.SelectionColor = $color; $rt.AppendText($text)
    }
    $hFont = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
    $mono = New-Object System.Drawing.Font('Consolas', 10)

    function Format-Value([string]$v) { if ($v -eq '') { '(unset)' } else { $v } }

    function Update-Row($item) {
        $s = $item.Tag
        $mine = $work.Contains($s.name)
        $item.SubItems[1].Text = if ($mine) { Format-Value $work[$s.name] } else { '' }
        $item.SubItems[2].Text = if ($scriptVals.ContainsKey($s.name)) { $scriptVals[$s.name] } else { '' }
        $item.Font = if ($mine) { $Bold } else { $Font }
        $item.ForeColor = if ($mine) { $Accent } elseif ($s.curated) { $Fg } else { $Dim }
        $item.UseItemStyleForSubItems = $false
        $item.SubItems[3].ForeColor = $RiskColor[[string]$s.risk]
        $item.SubItems[1].ForeColor = $Accent
    }

    function Update-List {
        $q = $tbSearch.Text.Trim()
        $cat = [string]$cbCat.SelectedItem
        # Your values for names this engine does not read (typed or pasted) still get a row.
        foreach ($k in @($work.Keys)) {
            if (-not ($all | Where-Object name -eq $k)) {
                $script:all += [pscustomobject]@{ name = $k; curated = $false; category = 'Internal & other'; title = $k; risk = 'expert'; engines = @($engineKey); live = $false; official = @()
                    summary = "$engName does not read this name, so it probably has no effect."; guide = 'It was not found in this engine''s source code. Check the spelling, or remove it.'; values = @(); range = ''; engineDefault = '' }
            }
        }
        $all = $script:all
        $rows = switch ($cat) {
            'All with full guides' { $all | Where-Object curated }
            'Your changes' { $all | Where-Object { $work.Contains($_.name) } }
            'Set by the launch script' { $all | Where-Object { $scriptVals.ContainsKey($_.name) } }
            'Adjustable live in F1 menu' { $all | Where-Object live }
            'Reference: every setting (technical)' { $all }
            default { $all | Where-Object { $_.curated -and $_.category -eq $cat } }
        }
        if ($q) { $rows = $rows | Where-Object { $_.name -like "*$q*" -or $_.title -like "*$q*" -or $_.summary -like "*$q*" -or $_.guide -like "*$q*" } }
        $rows = @($rows | Sort-Object @{ e = { -not $_.curated } }, category, title)
        $lv.BeginUpdate(); $lv.Items.Clear()
        foreach ($s in $rows) {
            $it = New-Object System.Windows.Forms.ListViewItem([string]$s.title)
            [void]$it.SubItems.Add(''); [void]$it.SubItems.Add(''); [void]$it.SubItems.Add($RiskText[[string]$s.risk]); [void]$it.SubItems.Add([string]$s.category)
            $it.Tag = $s; $it.ToolTipText = "$($s.name)`n$($s.summary)"
            Update-Row $it
            [void]$lv.Items.Add($it)
        }
        $lv.EndUpdate()
        $lblCount.Text = "$($rows.Count) shown"
        if ($lv.Items.Count) { $lv.Items[0].Selected = $true } else { Show-Setting $null }
    }

    function Show-Setting($s) {
        $script:advSel = $s
        $rt.Clear(); $cbVal.Items.Clear(); $cbVal.Text = ''; $cbVal.Tag = @()
        $ed.Enabled = [bool]$s
        if (-not $s) { $lblHint.Text = ''; $lblEdit.Text = ''; return }
        Write-Rt "$($s.title)`n" $hFont
        Write-Rt "$($s.name)`n" $mono $Accent
        $engs = ($s.engines | ForEach-Object { $Engines[$_].Title.Split(' ')[0] }) -join ' + '
        Write-Rt "$($s.category)   |   " $Font $Dim; Write-Rt "Risk: $($RiskText[[string]$s.risk])" $Bold $RiskColor[[string]$s.risk]
        Write-Rt "   |   Read by: $engs" $Font $Dim
        if ($s.live) { Write-Rt "   |   Also in the F1 menu" $Font $Dim }
        Write-Rt "`n`n"
        Write-Rt "$($s.summary)`n`n" $Bold
        Write-Rt "$($s.guide)`n`n"
        if (@($s.values | Where-Object { $_ }).Count) {
            Write-Rt "Values`n" $Bold $Accent
            foreach ($v in $s.values) { Write-Rt "  $($v.value)" $mono; Write-Rt "   $($v.label)`n" }
            Write-Rt "`n"
        }
        if ($s.range) { Write-Rt 'Range / format:  ' $Bold; Write-Rt "$($s.range)`n" }
        if ($s.engineDefault) { Write-Rt 'When not set:  ' $Bold; Write-Rt "$($s.engineDefault)`n" }
        $off = @($s.official | Where-Object { $_ })
        if ($off.Count) { Write-Rt 'Official ReVIctory launcher uses:  ' $Bold; Write-Rt "$($off -join ' / ')`n" }
        $sv = if ($scriptVals.ContainsKey($s.name)) { $scriptVals[$s.name] } else { 'not set' }
        Write-Rt 'Your launch script:  ' $Bold; Write-Rt "$sv`n"
        if (-not $s.curated) { Write-Rt "`nThis is an internal switch without a hand-written guide; the notes above are the developers' own comments. Change it only to experiment, one at a time." $Font $RiskColor.expert }
        $rt.SelectionStart = 0; $rt.ScrollToCaret()

        $vals = @(); foreach ($v in $s.values) { [void]$cbVal.Items.Add("$($v.value)   -   $($v.label)"); $vals += [string]$v.value }
        $cbVal.Tag = $vals
        if ($work.Contains($s.name)) { $cbVal.Text = $work[$s.name] } elseif ($scriptVals.ContainsKey($s.name) -and $scriptVals[$s.name] -notmatch '^\(') { $cbVal.Text = ($scriptVals[$s.name] -replace '  \(only in some cases\)$', '') }
        $lblHint.Text = if ($s.range) { "Range: $($s.range)" } elseif ($vals.Count) { 'Pick a value or type your own.' } else { 'Type a value.' }
        $lblEdit.Text = if ($work.Contains($s.name)) { "Your value: $(Format-Value $work[$s.name])  (applied at launch)" } else { 'Not changed by you.' }
    }

    function Get-EditorValue {
        $i = $cbVal.SelectedIndex
        if ($i -ge 0 -and $cbVal.Text -eq $cbVal.Items[$i]) { return @($cbVal.Tag)[$i] }
        $t = $cbVal.Text.Trim()
        if ($t -match '^(.+?)\s{3}-\s{3}') { $t = $Matches[1] }   # a list entry the user edited around
        $t
    }
    function Set-Mine([string]$name, $value) {
        if ($null -eq $value) { $work.Remove($name) } else { $work[$name] = $value }
        foreach ($it in $lv.Items) { if ($it.Tag.name -eq $name) { Update-Row $it } }
        if ($script:advSel -and $script:advSel.name -eq $name) { Show-Setting $script:advSel }
    }

    $lv.Add_SelectedIndexChanged({ if ($lv.SelectedItems.Count) { Show-Setting $lv.SelectedItems[0].Tag } })
    $tbSearch.Add_TextChanged({ Update-List })
    $cbCat.Add_SelectedIndexChanged({ Update-List })
    $btSet.Add_Click({
        if (-not $script:advSel) { return }
        $v = Get-EditorValue
        if ($v -eq '') { [void][System.Windows.Forms.MessageBox]::Show('Type or pick a value first (or use "Turn off").', 'Value', 'OK', 'Information'); return }
        if (-not (Test-ValueText $v)) { [void][System.Windows.Forms.MessageBox]::Show('Values cannot contain  " & | < > ^ % !', 'Value', 'OK', 'Warning'); return }
        if ($script:advSel.risk -eq 'expert' -and -not $work.Contains($script:advSel.name)) {
            $r = [System.Windows.Forms.MessageBox]::Show("$($script:advSel.name) is an expert setting: a wrong value can crash or hang the game or break the picture.`n`nUse it anyway?", 'Expert setting', 'YesNo', 'Warning')
            if ($r -ne 'Yes') { return }
        }
        Set-Mine $script:advSel.name $v
    })
    $btUnset.Add_Click({ if ($script:advSel) { Set-Mine $script:advSel.name '' } })
    $btClear.Add_Click({ if ($script:advSel) { Set-Mine $script:advSel.name $null } })
    $btReset.Add_Click({
        if (-not $work.Count) { return }
        if ([System.Windows.Forms.MessageBox]::Show("Remove all $($work.Count) of your changes for $engName?", 'Reset', 'YesNo', 'Question') -eq 'Yes') { $work.Clear(); Update-List }
    })
    $btCopy.Add_Click({
        if (-not $work.Count) { return }
        [System.Windows.Forms.Clipboard]::SetText((($work.Keys | ForEach-Object { "$_=$($work[$_])" }) -join "`r`n"))
        $lblCount.Text = "Copied $($work.Count) settings"
    })
    $btImport.Add_Click({
        $d = New-Object System.Windows.Forms.Form; $d.Text = 'Paste settings'; $d.ClientSize = [System.Drawing.Size]::new(560, 340); $d.StartPosition = 'CenterParent'; $d.BackColor = $Bg; $d.ForeColor = $Fg; $d.Font = $Font; $d.FormBorderStyle = 'FixedDialog'
        $d.Controls.Add((New-Label 'One per line or separated by ;   e.g.  VICTORY_LOD_SCALE=1.0' 12 10 540 $Font $Dim))
        $tb = New-Object System.Windows.Forms.TextBox; $tb.Multiline = $true; $tb.ScrollBars = 'Vertical'; $tb.Location = [System.Drawing.Point]::new(12, 38); $tb.Size = [System.Drawing.Size]::new(536, 250); $tb.BackColor = $Panel; $tb.ForeColor = $Fg; $tb.Font = $mono
        $ok = New-Button 'Add' 348 296 96 32; $ok.DialogResult = 'OK'; $no = New-Button 'Cancel' 452 296 96 32; $no.DialogResult = 'Cancel'
        $d.Controls.AddRange(@($tb, $ok, $no)); $d.AcceptButton = $null; $d.CancelButton = $no
        if ($d.ShowDialog($f) -ne 'OK') { return }
        $bad = @(); $n = 0
        foreach ($part in ($tb.Text -split '[;\r\n]')) {
            $p = $part.Trim(); if (-not $p -or $p.StartsWith('#')) { continue }
            $p = $p -replace '^(set\s+)?"?', '' -replace '"$', ''
            if ($p -match '^(VICTORY_[A-Za-z0-9_]+)\s*=\s*(.*)$' -and (Test-ValueText $Matches[2])) { $work[$Matches[1].ToUpper()] = $Matches[2].Trim(); $n++ } else { $bad += $part.Trim() }
        }
        Update-List
        if ($bad.Count) { [void][System.Windows.Forms.MessageBox]::Show("Added $n. Skipped (not VICTORY_NAME=value):`n`n$($bad -join "`n")", 'Paste settings', 'OK', 'Warning') }
    })
    $btOk.Add_Click({ $f.DialogResult = 'OK'; $f.Close() })

    Update-List
    if ($f.ShowDialog() -eq 'OK') { return $work }
    $null
}
