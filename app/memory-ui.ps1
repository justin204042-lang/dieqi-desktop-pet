# ================= 长期记忆管理界面 =================

function Show-MemoryEditorDialog {
    param([object]$Entry = $null)
    $isEdit = ($null -ne $Entry)
    $title = if ($isEdit) { "编辑记忆" } else { "添加记忆" }
    $subtitle = if ($isEdit) { "修改这条记忆的分类或内容" } else { "写一条希望蝶祈长期记住的偏好、习惯或小事" }
    $scaffold = New-FormScaffold -Title $title -Subtitle $subtitle -Width 600 -Height 430 -HeaderHeight 66 -FooterHeight 78
    $dialog = $scaffold.Form
    $content = $scaffold.Content
    $innerWidth = 600 - 52
    $script:ActiveDialogForm = $dialog

    $categoryLabel = New-FieldLabel "类别"
    $categoryLabel.Location = [System.Drawing.Point]::new(0, 0)
    $categoryCombo = [System.Windows.Forms.ComboBox]::new()
    $categoryCombo.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    $categoryCombo.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $categoryCombo.BackColor = [System.Drawing.Color]::FromArgb(38, 56, 48)
    $categoryCombo.ForeColor = [System.Drawing.Color]::FromArgb(241, 236, 224)
    $categoryCombo.Font = [System.Drawing.Font]::new("Microsoft YaHei UI", 9.75)
    $categoryCombo.Location = [System.Drawing.Point]::new(0, 26)
    $categoryCombo.Size = [System.Drawing.Size]::new(260, 34)
    $labels = Get-MemoryCategoryLabels
    $categoryKeys = @()
    foreach ($key in $labels.Keys) {
        $categoryKeys += [string]$key
        [void]$categoryCombo.Items.Add([string]$labels[$key])
    }
    $initialCategory = if ($isEdit) { [string]$Entry.category } else { "preference" }
    $initialIndex = [Array]::IndexOf($categoryKeys, $initialCategory)
    if ($initialIndex -lt 0) { $initialIndex = 0 }
    if ($categoryCombo.Items.Count -gt 0) { $categoryCombo.SelectedIndex = $initialIndex }

    $textLabel = New-FieldLabel "记忆内容（尽量简短、具体，例如：喜欢喝无糖可乐 / 通常晚上 11 点睡觉）"
    $textLabel.Location = [System.Drawing.Point]::new(0, 82)
    if ($isEdit) {
        # 编辑时必须直接显示已有内容；带 Placeholder 时 New-ModernTextBox 会显示占位符而不是 -Text。
        $textResult = New-ModernTextBox -Text ([string]$Entry.text) -Multiline $true -Height 110
    }
    else {
        $textResult = New-ModernTextBox -Placeholder "比如：喜欢喝无糖可乐 / 通常晚上 11 点睡觉 / 希望被叫阿哲" -Multiline $true -Height 110
    }
    $textResult.Container.Location = [System.Drawing.Point]::new(0, 108)
    $textResult.Container.Size = [System.Drawing.Size]::new($innerWidth, 110)
    $textBox = $textResult.TextBox

    $hint = New-Label "只保存在本机，会用于聊天与情境发言，也可随时在这里修改或删除。"
    $hint.Location = [System.Drawing.Point]::new(0, 232)
    $hint.ForeColor = $script:Theme.TextFaint
    $errorLabel = [System.Windows.Forms.Label]::new()
    $errorLabel.Text = ""
    $errorLabel.Font = [System.Drawing.Font]::new("Microsoft YaHei UI", 9)
    $errorLabel.ForeColor = [System.Drawing.Color]::FromArgb(214, 128, 106)
    $errorLabel.AutoSize = $false
    $errorLabel.Size = [System.Drawing.Size]::new($innerWidth, 20)
    $errorLabel.Location = [System.Drawing.Point]::new(0, 262)
    $errorLabel.Visible = $false

    $cancelButton = New-ThemeButton -Text "取消" -Kind "Secondary" -Width 92 -Height 38
    $saveButton = New-ThemeButton -Text $(if ($isEdit) { "保存修改" } else { "添加记忆" }) -Kind "Primary" -Width 110 -Height 38
    $scaffold.Footer.Controls.AddRange(@($cancelButton, $saveButton))
    $content.Controls.AddRange(@($categoryLabel, $categoryCombo, $textLabel, $textResult.Container, $hint, $errorLabel))
    if ($isEdit) {
        $textBox.SelectionStart = $textBox.TextLength
    }

    $cancelButton.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
    $script:MemoryEditorControls = @{ Category = $categoryCombo; Text = $textBox; Error = $errorLabel; Save = $saveButton; EditId = $(if ($isEdit) { [string]$Entry.id } else { "" }) }
    $saveButton.Add_Click({
        param($sender, $eventArgs)
        try {
            $controls = $script:MemoryEditorControls
            $controls.Error.Visible = $false
            $selectedIndex = [int]$controls.Category.SelectedIndex
            $keys = @((Get-MemoryCategoryLabels).Keys)
            if ($selectedIndex -lt 0 -or $selectedIndex -ge $keys.Count) { throw "请选择记忆类别。" }
            $category = [string]$keys[$selectedIndex]
            $text = Get-TextInputValue $controls.Text
            if ([string]::IsNullOrWhiteSpace($text)) { throw "写一点想让我记住的内容吧。" }
            if ($text.Length -gt 200) { throw "记忆内容请控制在 200 字以内。" }
            if (-not [string]::IsNullOrWhiteSpace([string]$controls.EditId)) {
                [void](Update-MemoryEntry -Id ([string]$controls.EditId) -Category $category -Text $text)
            }
            else {
                [void](Add-MemoryEntry -Category $category -Text $text -Source "manual")
            }
            $sender.FindForm().Close()
        }
        catch {
            $script:MemoryEditorControls.Error.Text = $_.Exception.Message
            $script:MemoryEditorControls.Error.Visible = $true
        }
    })

    $dialog.ShowDialog() | Out-Null
    $dialog.Dispose()
    $script:ActiveDialogForm = $null
    $script:MemoryEditorControls = $null
}

function Update-MemoryListSelectionState {
    if ($null -eq $script:MemoryListView -or $script:MemoryListView.IsDisposed) { return }
    $hasSelection = ($script:MemoryListView.SelectedItems.Count -gt 0)
    if ($null -ne $script:MemoryEditButton -and -not $script:MemoryEditButton.IsDisposed) { $script:MemoryEditButton.Enabled = $hasSelection }
    if ($null -ne $script:MemoryDeleteButton -and -not $script:MemoryDeleteButton.IsDisposed) { $script:MemoryDeleteButton.Enabled = $hasSelection }
}

function Update-MemoryManagerList {
    if ($null -eq $script:MemoryListView -or $script:MemoryListView.IsDisposed) { return }
    $script:MemoryListUpdating = $true
    try {
        $script:MemoryListView.BeginUpdate()
        $script:MemoryListView.Items.Clear()
        $labels = Get-MemoryCategoryLabels
        $categoryKeys = @($labels.Keys)
        $categoryOrder = @{}
        for ($i = 0; $i -lt $categoryKeys.Count; $i++) { $categoryOrder[[string]$categoryKeys[$i]] = $i }
        $sorted = @($script:Memory | Sort-Object @{ Expression = { $idx = 6; if ($categoryOrder.ContainsKey([string]$_.category)) { $idx = [int]$categoryOrder[[string]$_.category] }; $idx } }, @{ Expression = { [string]$_.updatedAt }; Descending = $true })
        $orderIndex = 0
        foreach ($entry in $sorted) {
            $item = [System.Windows.Forms.ListViewItem]::new((Get-MemoryCategoryLabel -Key ([string]$entry.category)))
            $item.SubItems.Add([string]$entry.text)
            $item.SubItems.Add((Get-MemorySourceLabel -Source ([string]$entry.source)))
            $item.Tag = [string]$entry.id
            $item.ForeColor = if (($orderIndex % 2) -eq 1) { [System.Drawing.Color]::FromArgb(241, 236, 224) } else { [System.Drawing.Color]::FromArgb(241, 236, 224) }
            [void]$script:MemoryListView.Items.Add($item)
            $orderIndex++
        }
        if ($null -ne $script:MemoryEmptyState -and -not $script:MemoryEmptyState.IsDisposed) {
            $script:MemoryEmptyState.Visible = ($script:Memory.Count -eq 0)
        }
        if ($null -ne $script:MemoryInfoLabel -and -not $script:MemoryInfoLabel.IsDisposed) {
            if ([bool]$script:MemoryEnabled) {
                $script:MemoryInfoLabel.Text = "长期记忆已开启 · 共 $($script:Memory.Count) 条 · 聊天中自动记住，也可手动添加"
                $script:MemoryInfoLabel.ForeColor = $script:Theme.GreenBright
            }
            else {
                $script:MemoryInfoLabel.Text = "长期记忆已关闭 · 可在「设置… → 记忆与识屏」里重新开启"
                $script:MemoryInfoLabel.ForeColor = $script:Theme.TextFaint
            }
        }
    }
    finally {
        if ($null -ne $script:MemoryListView -and -not $script:MemoryListView.IsDisposed) { $script:MemoryListView.EndUpdate() }
        $script:MemoryListUpdating = $false
    }
    Update-MemoryListSelectionState
}

function Show-MemoryManagerWindow {
    if ($null -ne $script:MemoryManagerWindow -and -not $script:MemoryManagerWindow.IsDisposed) {
        $script:MemoryManagerWindow.Show()
        $script:MemoryManagerWindow.BringToFront()
        $script:MemoryManagerWindow.Activate()
        Update-MemoryManagerList
        return
    }

    $scaffold = New-FormScaffold -Title "记忆与习惯" -Subtitle "关于你的长期画像 · 只保存在本机，可随时修改或删除" -Width 840 -Height 620 -HeaderHeight 76 -FooterHeight 76
    $form = $scaffold.Form
    $content = $scaffold.Content
    $script:MemoryManagerWindow = $form

    $infoLabel = New-Label "长期记忆已开启"
    $infoLabel.Dock = [System.Windows.Forms.DockStyle]::Top
    $infoLabel.Height = 30
    $infoLabel.AutoSize = $false
    $infoLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $infoLabel.Padding = [System.Windows.Forms.Padding]::new(4, 0, 0, 6)
    $script:MemoryInfoLabel = $infoLabel

    $card = New-Card -Radius 14
    $card.Dock = [System.Windows.Forms.DockStyle]::Fill

    $list = [System.Windows.Forms.ListView]::new()
    $list.View = [System.Windows.Forms.View]::Details
    $list.FullRowSelect = $true
    $list.MultiSelect = $false
    $list.Dock = [System.Windows.Forms.DockStyle]::Fill
    $list.ForeColor = $script:Theme.Text
    $list.BackColor = $script:Theme.Surface
    $list.BorderStyle = [System.Windows.Forms.BorderStyle]::None
    $list.OwnerDraw = $true
    $list.HeaderStyle = [System.Windows.Forms.ColumnHeaderStyle]::Nonclickable
    $list.HideSelection = $false
    $rowSizingList = [System.Windows.Forms.ImageList]::new()
    $rowSizingList.ImageSize = [System.Drawing.Size]::new(1, 50)
    $list.SmallImageList = $rowSizingList
    $list.Columns.Add("类别", 116)
    $list.Columns.Add("记忆内容", 500)
    $list.Columns.Add("来源", 112)
    $list.Add_Resize({
        param($sender, $eventArgs)
        if ($sender.Columns.Count -lt 3) { return }
        $fill = $sender.ClientSize.Width - $sender.Columns[0].Width - $sender.Columns[1].Width - 2
        if ($fill -gt 88 -and $sender.Columns[2].Width -ne $fill) { $sender.Columns[2].Width = $fill }
    })
    $card.Controls.Add($list)
    $script:MemoryListView = $list
    Enable-DarkScrollbar -Control $list

    $list.Add_DrawColumnHeader({
        param($sender, $e)
        $e.DrawDefault = $false
        $g = $e.Graphics
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $bg = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(31, 45, 38))
        $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(43, 61, 51), 1)
        $font = [System.Drawing.Font]::new("Microsoft YaHei UI", 8.75, [System.Drawing.FontStyle]::Bold)
        $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(140, 152, 134))
        $headers = @("类别", "记忆内容", "来源")
        try {
            $g.FillRectangle($bg, $e.Bounds)
            $g.DrawLine($pen, $e.Bounds.Left, $e.Bounds.Bottom - 1, $e.Bounds.Right, $e.Bounds.Bottom - 1)
            $rect = [System.Drawing.RectangleF]::new($e.Bounds.X + 14, $e.Bounds.Y, $e.Bounds.Width - 20, $e.Bounds.Height)
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
            $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            try { $g.DrawString([string]$headers[$e.ColumnIndex], $font, $brush, $rect, $fmt) }
            finally { $fmt.Dispose() }
        }
        finally {
            $bg.Dispose(); $pen.Dispose(); $font.Dispose(); $brush.Dispose()
        }
    })
    $list.Add_DrawItem({
        param($sender, $e)
        $e.DrawDefault = $false
        $item = $e.Item
        $g = $e.Graphics
        $isSelected = ($null -ne $item -and $item.Selected)
        $rowIndex = 0
        if ($null -ne $item) { $rowIndex = $item.Index }
        $backColor = if ($isSelected) { [System.Drawing.Color]::FromArgb(46, 74, 58) }
            elseif (($rowIndex % 2) -eq 1) { [System.Drawing.Color]::FromArgb(35, 49, 41) }
            else { [System.Drawing.Color]::FromArgb(31, 45, 38) }
        $back = [System.Drawing.SolidBrush]::new($backColor)
        $sepPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(43, 61, 51), 1)
        try {
            $g.FillRectangle($back, $e.Bounds)
            $g.DrawLine($sepPen, $e.Bounds.Left, $e.Bounds.Bottom - 1, $e.Bounds.Right, $e.Bounds.Bottom - 1)
        }
        finally { $back.Dispose(); $sepPen.Dispose() }
    })
    $list.Add_DrawSubItem({
        param($sender, $e)
        $e.DrawDefault = $false
        $item = $e.Item
        $g = $e.Graphics
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $isSelected = ($null -ne $item -and $item.Selected)
        if ($e.ColumnIndex -eq 0) {
            $font = [System.Drawing.Font]::new("Microsoft YaHei UI", 9, [System.Drawing.FontStyle]::Bold)
            $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(199, 167, 107))
            $rect = [System.Drawing.RectangleF]::new($e.Bounds.X + 14, $e.Bounds.Y, $e.Bounds.Width - 20, $e.Bounds.Height)
        }
        elseif ($e.ColumnIndex -eq 1) {
            $font = [System.Drawing.Font]::new("Microsoft YaHei UI", 9.75)
            $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(241, 236, 224))
            $rect = [System.Drawing.RectangleF]::new($e.Bounds.X + 10, $e.Bounds.Y, $e.Bounds.Width - 22, $e.Bounds.Height)
        }
        else {
            $font = [System.Drawing.Font]::new("Microsoft YaHei UI", 8.5)
            $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(140, 152, 134))
            $rect = [System.Drawing.RectangleF]::new($e.Bounds.X + 10, $e.Bounds.Y, $e.Bounds.Width - 20, $e.Bounds.Height)
        }
        $fmt = [System.Drawing.StringFormat]::new()
        $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
        $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
        $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
        try {
            $g.DrawString([string]$item.SubItems[$e.ColumnIndex].Text, $font, $brush, $rect, $fmt)
        }
        finally {
            $brush.Dispose(); $font.Dispose(); $fmt.Dispose()
        }
    })

    $emptyState = New-EmptyState -Title "还没有关于你的记忆" -Subtitle "聊聊你的习惯和喜好，或点「添加记忆」；蝶祈会在之后自然地记得你。"
    $card.Controls.Add($emptyState)
    $emptyState.BringToFront()
    $script:MemoryEmptyState = $emptyState
    $card.Tag = $emptyState
    $card.Add_Resize({
        param($sender, $eventArgs)
        $es = $sender.Tag
        if ($null -ne $es) { $es.Bounds = [System.Drawing.Rectangle]::new([System.Drawing.Point]::Empty, $sender.ClientSize) }
    })

    $content.Controls.Add($card)
    $content.Controls.Add($infoLabel)

    $closeButton = New-ThemeButton -Text "关闭" -Kind "Secondary" -Width 78 -Height 38
    $deleteButton = New-ThemeButton -Text "删除选中" -Kind "Ghost" -Width 94 -Height 38
    $editButton = New-ThemeButton -Text "编辑选中" -Kind "Ghost" -Width 94 -Height 38
    $addButton = New-ThemeButton -Text "添加记忆" -Kind "Primary" -Width 100 -Height 38
    $clearButton = New-ThemeButton -Text "清空全部…" -Kind "Danger" -Width 102 -Height 38
    $deleteButton.Enabled = $false
    $editButton.Enabled = $false
    $script:MemoryEditButton = $editButton
    $script:MemoryDeleteButton = $deleteButton
    $form.Tag = @{ Add = $addButton; Edit = $editButton; Delete = $deleteButton; Clear = $clearButton; Close = $closeButton }
    # RightToLeft：先加的靠右 → 视觉顺序 清空 / 添加 / 编辑 / 删除 / 关闭
    $scaffold.Footer.Controls.AddRange(@($closeButton, $deleteButton, $editButton, $addButton, $clearButton))

    $list.Add_SelectedIndexChanged({ Update-MemoryListSelectionState })
    $list.Add_MouseDoubleClick({
        param($sender, $e)
        $hit = $sender.HitTest($e.Location)
        if ($null -eq $hit.Item) { return }
        $id = [string]$hit.Item.Tag
        $entry = @($script:Memory | Where-Object { [string]$_.id -eq $id } | Select-Object -First 1)
        if ($entry.Count -gt 0) {
            Show-MemoryEditorDialog -Entry $entry[0]
            Update-MemoryManagerList
        }
    })

    $closeButton.Add_Click({ $script:MemoryManagerWindow.Close() })
    $addButton.Add_Click({
        Show-MemoryEditorDialog
        Update-MemoryManagerList
    })
    $editButton.Add_Click({
        if ($script:MemoryListView.SelectedItems.Count -eq 0) { return }
        $id = [string]$script:MemoryListView.SelectedItems[0].Tag
        $entry = @($script:Memory | Where-Object { [string]$_.id -eq $id } | Select-Object -First 1)
        if ($entry.Count -gt 0) {
            Show-MemoryEditorDialog -Entry $entry[0]
            Update-MemoryManagerList
        }
    })
    $deleteButton.Add_Click({
        if ($script:MemoryListView.SelectedItems.Count -eq 0) { return }
        $id = [string]$script:MemoryListView.SelectedItems[0].Tag
        [void](Remove-MemoryEntry -Id $id)
        Update-MemoryManagerList
    })
    $clearButton.Add_Click({
        if (@($script:Memory).Count -eq 0) { return }
        $answer = [System.Windows.Forms.MessageBox]::Show(
            "确定清空全部长期记忆吗？聊天记录、提醒和待办不会被删除。",
            "清空长期记忆",
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Question
        )
        if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        $script:Memory = @()
        Save-Memory
        Update-MemoryManagerList
    })

    $form.Add_FormClosed({
        if ($null -ne $script:MemoryListView) { try { $script:MemoryListView.SmallImageList.Dispose() } catch { } }
        $script:MemoryManagerWindow = $null
        $script:MemoryListView = $null
        $script:MemoryEmptyState = $null
        $script:MemoryInfoLabel = $null
        $script:MemoryEditButton = $null
        $script:MemoryDeleteButton = $null
    })

    Update-MemoryManagerList
    $form.Show()
    $form.BringToFront()
}
