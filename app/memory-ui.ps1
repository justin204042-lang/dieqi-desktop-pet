# ================= 长期记忆管理界面 =================
# 记忆就是一整块可以直接改的文字：一行一条；不再需要分类、弹窗、逐条编辑。
# 蝶祈在普通聊天、识屏主动搭话、空闲搭话后会自动整理值得记住的事并写回这里。

function Get-MemoryEditorText {
    return (@($script:Memory | ForEach-Object { [string]$_.text }) -join "`r`n")
}

function Update-MemoryEditorStatus {
    if ($null -eq $script:MemoryInfoLabel -or $script:MemoryInfoLabel.IsDisposed) { return }
    $count = @($script:Memory).Count
    if ([bool]$script:MemoryEnabled) {
        $info = "长期记忆已开启 · 共 $count 条 · 聊天/识屏搭话后自动整理"
        $infoColor = $script:Theme.GreenBright
    }
    else {
        $info = "长期记忆已关闭 · 共 $count 条 · 仍可手动查看、修改；可在「设置… → 记忆与识屏」重新开启"
        $infoColor = $script:Theme.TextFaint
    }
    if ([bool]$script:MemoryEditorDirty) {
        $info += " · 有未保存修改"
    }
    $script:MemoryInfoLabel.Text = $info
    $script:MemoryInfoLabel.ForeColor = $infoColor

    if ($null -ne $script:MemoryHintLabel -and -not $script:MemoryHintLabel.IsDisposed) {
        if ([bool]$script:MemoryBackgroundPending -and [bool]$script:MemoryEditorDirty) {
            $script:MemoryHintLabel.Text = "后台刚更新了记忆，但你有未保存的修改。保存会覆盖后台更新；点「重新载入」可查看最新内容。"
            $script:MemoryHintLabel.ForeColor = $script:Theme.Accent
        }
        elseif ([bool]$script:MemoryEditorDirty) {
            $script:MemoryHintLabel.Text = "有未保存修改 · 改完点「保存修改」；点「重新载入」可放弃修改，回到已保存的内容。"
            $script:MemoryHintLabel.ForeColor = $script:Theme.Accent
        }
        elseif ($count -eq 0) {
            $script:MemoryHintLabel.Text = "现在还没有记忆。直接在这里写下想让蝶祈记住的事，一行一条，写完点「保存修改」。"
            $script:MemoryHintLabel.ForeColor = $script:Theme.TextFaint
        }
        else {
            $script:MemoryHintLabel.Text = "直接改上面的文字，改完点「保存修改」。一行一条，留空的行会被忽略；蝶祈会自动整理，把值得记住的事写进这里。"
            $script:MemoryHintLabel.ForeColor = $script:Theme.TextFaint
        }
    }
}

function Set-MemoryEditorTextSilently {
    param([string]$Text)
    if ($null -eq $script:MemoryTextBox -or $script:MemoryTextBox.IsDisposed) { return }
    $script:MemoryEditorLoading = $true
    try {
        $script:MemoryTextBox.Text = [string]$Text
        $script:MemoryEditorBaseline = [string]$script:MemoryTextBox.Text
        $script:MemoryEditorDirty = $false
        $script:MemoryBackgroundPending = $false
        $script:MemoryTextBox.SelectionStart = 0
        $script:MemoryTextBox.SelectionLength = 0
    }
    finally {
        $script:MemoryEditorLoading = $false
    }
    Update-MemoryEditorStatus
}

function Save-MemoryEditorText {
    if ($null -eq $script:MemoryTextBox -or $script:MemoryTextBox.IsDisposed) { return }
    $text = [string]$script:MemoryTextBox.Text
    $count = Set-MemoryFromText -Text $text -Source "manual"
    $script:MemoryEditorBaseline = [string]$script:MemoryTextBox.Text
    $script:MemoryEditorDirty = $false
    $script:MemoryBackgroundPending = $false
    Update-MemoryManagerList
    Write-MemoryTrace ("UI_SAVE count={0}" -f $count)
}

function Update-MemoryManagerList {
    if ($null -eq $script:MemoryManagerWindow -or $script:MemoryManagerWindow.IsDisposed) { return }
    if ($null -eq $script:MemoryTextBox -or $script:MemoryTextBox.IsDisposed) { return }
    $script:MemoryListUpdating = $true
    try {
        $savedText = Get-MemoryEditorText
        $currentText = [string]$script:MemoryTextBox.Text
        if ([bool]$script:MemoryEditorDirty) {
            # 用户正在改文字时绝不覆盖输入；只记录“后台已有更新”，提醒用户重新载入。
            if ($currentText -ne $savedText) { $script:MemoryBackgroundPending = $true }
        }
        else {
            if ($currentText -ne $savedText -or [bool]$script:MemoryBackgroundPending) {
                Set-MemoryEditorTextSilently -Text $savedText
            }
        }
        Update-MemoryEditorStatus
    }
    finally {
        $script:MemoryListUpdating = $false
    }
}

function Show-MemoryManagerWindow {
    if ($null -ne $script:MemoryManagerWindow -and -not $script:MemoryManagerWindow.IsDisposed) {
        $script:MemoryManagerWindow.Show()
        $script:MemoryManagerWindow.BringToFront()
        $script:MemoryManagerWindow.Activate()
        Update-MemoryManagerList
        return
    }
    if (-not [bool]$script:MemoryLoaded) { Load-Memory }

    $scaffold = New-FormScaffold -Title "记忆与习惯" -Subtitle "关于你的长期画像 · 只保存在本机，直接修改下面这段文字即可" -Width 900 -Height 680 -HeaderHeight 76 -FooterHeight 76
    $form = $scaffold.Form
    $content = $scaffold.Content
    $script:MemoryManagerWindow = $form

    $infoLabel = New-Label "长期记忆已开启"
    $infoLabel.AutoSize = $false
    $infoLabel.Dock = [System.Windows.Forms.DockStyle]::Top
    $infoLabel.Height = 32
    $infoLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $infoLabel.Padding = [System.Windows.Forms.Padding]::new(4, 0, 0, 2)
    $infoLabel.Font = [System.Drawing.Font]::new("Microsoft YaHei UI", 9.25)
    $infoLabel.AutoEllipsis = $true
    $script:MemoryInfoLabel = $infoLabel

    $hintLabel = New-Label ""
    $hintLabel.AutoSize = $false
    $hintLabel.Dock = [System.Windows.Forms.DockStyle]::Top
    $hintLabel.Height = 44
    $hintLabel.TextAlign = [System.Drawing.ContentAlignment]::TopLeft
    $hintLabel.Padding = [System.Windows.Forms.Padding]::new(4, 2, 0, 6)
    $hintLabel.Font = [System.Drawing.Font]::new("Microsoft YaHei UI", 8.75)
    $hintLabel.ForeColor = $script:Theme.TextFaint
    $script:MemoryHintLabel = $hintLabel

    # 一块大文字框 = 当前桌宠的全部长期记忆。没有分类列、没有自绘列表，也就不会再“只画出类别”。
    $editorResult = New-ModernTextBox -Multiline $true -Height 390
    $textBox = $editorResult.TextBox
    $textBox.Name = "MemoryTextBox"
    $textBox.AccessibleName = "长期记忆内容"
    $editorResult.Container.Dock = [System.Windows.Forms.DockStyle]::Fill
    $editorResult.Container.Margin = [System.Windows.Forms.Padding]::new(0)
    $script:MemoryTextBox = $textBox

    # 停靠顺序：Fill 先加，Top 后加（后加的先贴顶）。
    $content.Controls.Add($editorResult.Container)
    $content.Controls.Add($hintLabel)
    $content.Controls.Add($infoLabel)

    $closeButton = New-ThemeButton -Text "关闭" -Kind "Secondary" -Width 82 -Height 38
    $saveButton = New-ThemeButton -Text "保存修改" -Kind "Primary" -Width 108 -Height 38
    $reloadButton = New-ThemeButton -Text "重新载入" -Kind "Ghost" -Width 100 -Height 38
    $clearButton = New-ThemeButton -Text "清空全部…" -Kind "Danger" -Width 108 -Height 38
    $script:MemorySaveButton = $saveButton
    $script:MemoryReloadButton = $reloadButton
    $script:MemoryClearButton = $clearButton
    $script:MemoryCloseButton = $closeButton
    $form.Tag = @{ Save = $saveButton; Reload = $reloadButton; Clear = $clearButton; Close = $closeButton }
    # RightToLeft：先加的靠右 → 视觉顺序 清空 / 重新载入 / 保存修改 / 关闭
    $scaffold.Footer.Controls.AddRange(@($closeButton, $saveButton, $reloadButton, $clearButton))

    $script:MemoryEditorDirty = $false
    $script:MemoryBackgroundPending = $false
    $script:MemoryEditorLoading = $true
    try { $textBox.Text = Get-MemoryEditorText } finally { $script:MemoryEditorLoading = $false }
    $script:MemoryEditorBaseline = [string]$textBox.Text
    Update-MemoryEditorStatus

    $textBox.Add_TextChanged({
        if ([bool]$script:MemoryEditorLoading -or [bool]$script:MemoryListUpdating) { return }
        if ($null -eq $script:MemoryTextBox -or $script:MemoryTextBox.IsDisposed) { return }
        $nowText = [string]$script:MemoryTextBox.Text
        $wasDirty = [bool]$script:MemoryEditorDirty
        $script:MemoryEditorDirty = ($nowText -ne [string]$script:MemoryEditorBaseline)
        if (-not $script:MemoryEditorDirty) { $script:MemoryBackgroundPending = $false }
        if ($script:MemoryEditorDirty -ne $wasDirty -or $script:MemoryEditorDirty) { Update-MemoryEditorStatus }
    })

    $saveButton.Add_Click({
        try { Save-MemoryEditorText }
        catch {
            [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "保存失败", "OK", "Error") | Out-Null
        }
    })
    $reloadButton.Add_Click({
        if ([bool]$script:MemoryEditorDirty) {
            $answer = [System.Windows.Forms.MessageBox]::Show(
                "放弃未保存的修改，重新载入已保存的记忆吗？",
                "重新载入",
                [System.Windows.Forms.MessageBoxButtons]::YesNo,
                [System.Windows.Forms.MessageBoxIcon]::Question
            )
            if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
        }
        Set-MemoryEditorTextSilently -Text (Get-MemoryEditorText)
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
        $script:MemoryEditorDirty = $false
        $script:MemoryBackgroundPending = $false
        Update-MemoryManagerList
        Write-MemoryTrace "UI_CLEAR"
    })
    $closeButton.Add_Click({ $script:MemoryManagerWindow.Close() })

    $form.KeyPreview = $true
    $form.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.Control -and $eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::S) {
            $eventArgs.SuppressKeyPress = $true
            $save = $script:MemorySaveButton
            if ($null -ne $save -and -not $save.IsDisposed) { $save.PerformClick() }
        }
    })
    $form.Add_FormClosing({
        param($sender, $eventArgs)
        if (-not [bool]$script:MemoryEditorDirty) { return }
        $answer = [System.Windows.Forms.MessageBox]::Show(
            "记忆有未保存的修改，关闭前要保存吗？",
            "记忆与习惯",
            [System.Windows.Forms.MessageBoxButtons]::YesNoCancel,
            [System.Windows.Forms.MessageBoxIcon]::Question
        )
        if ($answer -eq [System.Windows.Forms.DialogResult]::Cancel) {
            $eventArgs.Cancel = $true
            return
        }
        if ($answer -eq [System.Windows.Forms.DialogResult]::Yes) {
            try { Save-MemoryEditorText }
            catch {
                [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "保存失败", "OK", "Error") | Out-Null
                $eventArgs.Cancel = $true
            }
        }
    })
    $form.Add_FormClosed({
        $script:MemoryManagerWindow = $null
        $script:MemoryTextBox = $null
        $script:MemoryInfoLabel = $null
        $script:MemoryHintLabel = $null
        $script:MemorySaveButton = $null
        $script:MemoryReloadButton = $null
        $script:MemoryClearButton = $null
        $script:MemoryCloseButton = $null
        $script:MemoryEditorDirty = $false
        $script:MemoryBackgroundPending = $false
        $script:MemoryEditorLoading = $false
    })

    Update-MemoryManagerList
    $form.Show()
    $form.BringToFront()
    try {
        [void]$textBox.Focus()
        # 多行 TextBox 首次获得焦点时可能自动全选（出现大片蓝色选中）；延迟一拍把光标放到开头并取消选区。
        $clearSelect = [System.Action]{
            try {
                $box = $script:MemoryTextBox
                if ($null -ne $box -and -not $box.IsDisposed) {
                    $box.SelectionStart = 0
                    $box.SelectionLength = 0
                }
            }
            catch { }
        }
        $textBox.BeginInvoke($clearSelect) | Out-Null
    }
    catch { }
}
