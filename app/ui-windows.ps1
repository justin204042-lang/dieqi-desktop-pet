# =====================================================================
# 蝶祈桌宠 · 新版窗口：S3 待办 / S4 提醒与倒计时 / S5 记忆与习惯 / S7 动作选择
# 说明：这些同名函数覆盖 dieqi-pet.ps1 / memory-ui.ps1 的旧实现（旧版样式为深绿森林木调）。
# =====================================================================
function New-UiMiniMenu {
    param([string[]]$Texts, [scriptblock[]]$Handlers)
    $menu = [System.Windows.Forms.ContextMenuStrip]::new()
    $menu.BackColor = $script:UiPal.Surface
    $menu.ForeColor = $script:UiPal.Ink
    $menu.Font = Get-UiFont -Px 12.5 -Weight "Regular"
    $menu.ShowImageMargin = $false
    $menu.ShowCheckMargin = $false
    $menu.Renderer = [DieqiUi.PaperMenuRenderer]::new()
    $menu.Padding = [System.Windows.Forms.Padding]::new(6, 5, 6, 5)
    for ($i = 0; $i -lt $Texts.Count; $i++) {
        $item = [System.Windows.Forms.ToolStripMenuItem]::new([string]$Texts[$i])
        $item.Font = Get-UiFont -Px 12.5 -Weight "Regular"
        $item.ForeColor = $script:UiPal.Ink
        $item.Padding = [System.Windows.Forms.Padding]::new(8, 5, 8, 5)
        if ($i -lt $Handlers.Count -and $null -ne $Handlers[$i]) { $item.Add_Click($Handlers[$i]) }
        $menu.Items.Add($item) | Out-Null
    }
    # 不再用 Region 裁剪；由 DWM 负责抗锯齿圆角 + 墨色描边。
    $menu.Add_HandleCreated({
        param($sender, $eventArgs)
        try { [void][Hujisheng.DwmCorners]::Apply($sender.Handle) } catch { }
    })
    return $menu
}
# =====================================================================
# S3 · 待办事项（420×520）
# =====================================================================
$script:TodoManagerWindow = $null
$script:TodoStack = $null
$script:TodoScrollHost = $null
$script:TodoHeaderCountLabel = $null
$script:TodoRowPanels = @()
$script:TodoContextMenu = $null
$script:TodoMenuTargetId = ""
function Get-UiTodoStatusInfo {
    param([object]$Todo, [int]$PendingIndex)
    if ([bool]$Todo.done) { return [pscustomobject]@{ Text = "已完成"; Color = $script:UiPal.Muted } }
    if ($PendingIndex -eq 0) { return [pscustomobject]@{ Text = "进行中"; Color = $script:UiPal.Accent } }
    return [pscustomobject]@{ Text = "待开始"; Color = $script:UiPal.Muted }
}
function Update-TodoList {
    if ($null -eq $script:TodoManagerWindow -or $script:TodoManagerWindow.IsDisposed) { return }
    $all = @($script:Todos)
    $doneCount = @($all | Where-Object { [bool]$_.done }).Count
    $rowW = [Math]::Max(200, [int]$script:TodoManagerWindow.ClientSize.Width - 40)
    if ($null -ne $script:TodoHeaderCountLabel -and -not $script:TodoHeaderCountLabel.IsDisposed) {
        $script:TodoHeaderCountLabel.Text = "今天 $($all.Count) 项 · 已完成 $doneCount"
        $script:TodoHeaderCountLabel.Location = [System.Drawing.Point]::new(($rowW + 20) - 58 - $script:TodoHeaderCountLabel.Width, 28)
    }
    $stack = $script:TodoStack
    $host2 = $script:TodoScrollHost
    if ($null -eq $stack -or $stack.IsDisposed -or $null -eq $host2 -or $host2.IsDisposed) { return }
    try { $host2.AutoScrollPosition = [System.Drawing.Point]::new(0, 0) } catch { }
    foreach ($old in @($script:TodoRowPanels)) {
        try { $old.Dispose() } catch { }
    }
    $script:TodoRowPanels = @()
    $stack.Controls.Clear()
    $ordered = @($all | Sort-Object { [bool]$_.done })
    $y = 0
    $pendingSeen = 0
    $textFont = Get-UiFont -Px 12.5 -Weight "Medium"
    $statusFont = Get-UiFont -Px 11 -Weight "Regular"
    foreach ($todo in $ordered) {
        $isDone = [bool]$todo.done
        $pendingIndex = -1
        if (-not $isDone) { $pendingIndex = $pendingSeen; $pendingSeen++ }
        $info = Get-UiTodoStatusInfo -Todo $todo -PendingIndex $pendingIndex
        $row = [DieqiUi.UiRoundPanel]::new()
        $row.Radius = 12
        $row.FillColor = $script:UiPal.Soft
        $row.StrokeColor = $script:UiPal.Ink
        $row.StrokeWidth = 1.5
        $row.BackColor = $script:UiPal.Surface
        $row.Location = [System.Drawing.Point]::new(0, $y)
        $row.Size = [System.Drawing.Size]::new($rowW, 50)
        $row.Cursor = [System.Windows.Forms.Cursors]::Hand
        $row.Tag = [pscustomobject]@{ Todo = $todo; IsDone = $isDone; StatusText = [string]$info.Text; StatusColor = $info.Color }
        $row.Add_Paint({
            param($sender, $eventArgs)
            $state = $sender.Tag
            $g = $eventArgs.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $boxSize = 19
            $boxX = 14
            $boxY = [int](($sender.Height - $boxSize) / 2)
            $boxPath = Get-UiRoundPath -X $boxX -Y $boxY -W $boxSize -H $boxSize -Radius 5
            $boxFill = [System.Drawing.SolidBrush]::new($(if ($state.IsDone) { $script:UiPal.Accent } else { $script:UiPal.Surface }))
            $boxPen = [System.Drawing.Pen]::new($script:UiPal.Ink, 1.8)
            try {
                $g.FillPath($boxFill, $boxPath)
                $g.DrawPath($boxPen, $boxPath)
                if ($state.IsDone) {
                    $checkPen = [System.Drawing.Pen]::new([System.Drawing.Color]::White, 2.2)
                    try {
                        $checkPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                        $checkPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                        $pts = [System.Drawing.PointF[]]@(
                            [System.Drawing.PointF]::new($boxX + 4.5, $boxY + 9.5),
                            [System.Drawing.PointF]::new($boxX + 8.2, $boxY + 13),
                            [System.Drawing.PointF]::new($boxX + 14.5, $boxY + 6)
                        )
                        $g.DrawLines($checkPen, $pts)
                    }
                    finally { $checkPen.Dispose() }
                }
            }
            finally { $boxFill.Dispose(); $boxPen.Dispose(); $boxPath.Dispose() }
            $tFont = Get-UiFont -Px 12.5 -Weight "Medium"
            $sFont = Get-UiFont -Px 11 -Weight "Regular"
            $textX = 44
            $statusW = Measure-UiTextWidth -Text ([string]$state.StatusText) -Font $sFont
            $availW = [Math]::Max(20, $sender.Width - $textX - $statusW - 34)
            $textBrush = [System.Drawing.SolidBrush]::new($(if ($state.IsDone) { $script:UiPal.Muted } else { $script:UiPal.Ink }))
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
            try {
                $g.DrawString([string]$state.Todo.text, $tFont, $textBrush, [System.Drawing.RectangleF]::new($textX, 0, $availW, $sender.Height), $fmt)
            }
            finally { $textBrush.Dispose(); $fmt.Dispose() }
            if ($state.IsDone) {
                $shownW = [Math]::Min((Measure-UiTextWidth -Text ([string]$state.Todo.text) -Font $tFont), $availW)
                $strikePen = [System.Drawing.Pen]::new($script:UiPal.Muted, 1)
                try {
                    $midY = [single]($sender.Height / 2 + 1)
                    $g.DrawLine($strikePen, [single]($textX + 2), $midY, [single]($textX + $shownW + 2), $midY)
                }
                finally { $strikePen.Dispose() }
            }
            $statusBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]$state.StatusColor)
            $fmtS = [System.Drawing.StringFormat]::new()
            $fmtS.Alignment = [System.Drawing.StringAlignment]::Far
            $fmtS.LineAlignment = [System.Drawing.StringAlignment]::Center
            $fmtS.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            try {
                $g.DrawString([string]$state.StatusText, $sFont, $statusBrush, [System.Drawing.RectangleF]::new($sender.Width - $statusW - 16, 0, $statusW + 12, $sender.Height), $fmtS)
            }
            finally { $statusBrush.Dispose(); $fmtS.Dispose() }
        })
        $row.Add_MouseUp({
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
                $script:TodoMenuTargetId = [string]$sender.Tag.Todo.id
                if ($null -ne $script:TodoContextMenu) { $script:TodoContextMenu.Show([System.Windows.Forms.Cursor]::Position) }
                return
            }
            if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left -and $eventArgs.X -le 44) {
                $target = $sender.Tag.Todo
                $target.done = -not [bool]$target.done
                Save-Todos
                $win = $sender.FindForm()
                if ($null -ne $win -and -not $win.IsDisposed) {
                    $win.BeginInvoke([System.Windows.Forms.MethodInvoker]{ Update-TodoList }) | Out-Null
                }
            }
        })
        $row.Add_MouseDoubleClick({
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
                $target = $sender.Tag.Todo
                $target.done = -not [bool]$target.done
                Save-Todos
                $win = $sender.FindForm()
                if ($null -ne $win -and -not $win.IsDisposed) {
                    $win.BeginInvoke([System.Windows.Forms.MethodInvoker]{ Update-TodoList }) | Out-Null
                }
            }
        })
        $stack.Controls.Add($row)
        $script:TodoRowPanels += $row
        Enable-UiWheelScroll -Root $row
        $y += 58
    }
    if ($ordered.Count -eq 0) {
        $empty = [DieqiUi.UiRoundPanel]::new()
        $empty.Radius = 12
        $empty.FillColor = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)
        $empty.StrokeWidth = 0
        $empty.BackColor = $script:UiPal.Surface
        $empty.Location = [System.Drawing.Point]::new(0, 20)
        $empty.Size = [System.Drawing.Size]::new($rowW, 260)
        $empty.Tag = [pscustomobject]@{ Title = "清清爽爽"; Subtitle = "今天还没有待办，在下面写下第一件事吧" }
        $empty.Add_Paint({
            param($sender, $eventArgs)
            $g = $eventArgs.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $cx = [single]($sender.Width / 2)
            $cy = [single]($sender.Height / 2 - 34)
            $linePen = [System.Drawing.Pen]::new($script:UiPal.Ink, 2)
            try {
                $linePen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                $linePen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
                $g.DrawEllipse($linePen, $cx - 26, $cy - 26, 52, 52)
                $pts = [System.Drawing.PointF[]]@(
                    [System.Drawing.PointF]::new($cx - 12, $cy + 1),
                    [System.Drawing.PointF]::new($cx - 3, $cy + 10),
                    [System.Drawing.PointF]::new($cx + 14, $cy - 9)
                )
                $g.DrawLines($linePen, $pts)
            }
            finally { $linePen.Dispose() }
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.Alignment = [System.Drawing.StringAlignment]::Center
            $b1 = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
            $b2 = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            try {
                $g.DrawString([string]$sender.Tag.Title, (Get-UiFont -Px 14 -Weight "Bold"), $b1, [System.Drawing.RectangleF]::new(0, $cy + 42, $sender.Width, 26), $fmt)
                $g.DrawString([string]$sender.Tag.Subtitle, (Get-UiFont -Px 11.5 -Weight "Regular"), $b2, [System.Drawing.RectangleF]::new(0, $cy + 72, $sender.Width, 24), $fmt)
            }
            finally { $b1.Dispose(); $b2.Dispose(); $fmt.Dispose() }
        })
        $stack.Controls.Add($empty)
        Enable-UiWheelScroll -Root $empty
        $y = 290
    }
    $totalH = [Math]::Max(20, $(if ($ordered.Count -eq 0) { 290 } else { $y - 8 }))
    $stack.Location = [System.Drawing.Point]::new(20, 0)
    $stack.Size = [System.Drawing.Size]::new($rowW, $totalH)
    try { $host2.AutoScrollMinSize = [System.Drawing.Size]::new(0, $totalH) } catch { }
}
function Show-TodoManagerWindow {
    if ($null -ne $script:TodoManagerWindow -and -not $script:TodoManagerWindow.IsDisposed) {
        $script:TodoManagerWindow.Show()
        $script:TodoManagerWindow.BringToFront()
        $script:TodoManagerWindow.Activate()
        Update-TodoList
        return
    }
    $form = New-UiWindow -Width 420 -Height 520 -Radius 22 -MinWidth 380 -MinHeight 420
    $form.Text = "待办事项"
    $form.Tag.ScrollHost = $null
    $title = New-UiLabel -Text "待办事项" -Px 19 -Weight "Bold" -Back $script:UiPal.Surface
    $title.Location = [System.Drawing.Point]::new(20, 20)
    $form.Controls.Add($title)
    $countLabel = New-UiLabel -Text "" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted -Back $script:UiPal.Surface
    $countLabel.Location = [System.Drawing.Point]::new(280, 28)
    $form.Controls.Add($countLabel)
    $script:TodoHeaderCountLabel = $countLabel
    $todoHLine = New-UiHLine -X 20 -Y 64 -W 380
    $form.Controls.Add($todoHLine)
    $scrollHost = [System.Windows.Forms.Panel]::new()
    $scrollHost.Location = [System.Drawing.Point]::new(0, 72)
    $scrollHost.Size = [System.Drawing.Size]::new(420, 360)
    $scrollHost.BackColor = $script:UiPal.Surface
    $scrollHost.AutoScroll = $true
    $form.Controls.Add($scrollHost)
    $form.Tag.ScrollHost = $scrollHost
    $stack = [System.Windows.Forms.Panel]::new()
    $stack.BackColor = $script:UiPal.Surface
    $stack.Location = [System.Drawing.Point]::new(20, 0)
    $stack.Size = [System.Drawing.Size]::new(380, 20)
    $scrollHost.Controls.Add($stack)
    $script:TodoScrollHost = $scrollHost
    $script:TodoStack = $stack
    $inputResult = New-UiInput -Placeholder "添加一件待办…" -X 20 -Y 456 -W 380 -H 44 -Radius 12 -Px 12.5 -Back $script:UiPal.Surface
    $inputResult.Container.Padding = [System.Windows.Forms.Padding]::new(14, 5, 66, 5)
    $inputBox = $inputResult.TextBox
    $form.Controls.Add($inputResult.Container)
    $addButton = New-UiButton -Text "添加" -Kind Primary -X 320 -Y 463 -W 64 -H 30 -Radius 9 -Px 12.5 -Weight "Bold"
    $addButton.BackColor = $script:UiPal.Surface
    $form.Controls.Add($addButton)
    $addButton.BringToFront()
    $script:TodoInputBox = $inputBox
    $script:TodoAddButton = $addButton
    $menu = New-UiMiniMenu -Texts @("删除这条待办") -Handlers @({
        param($sender, $eventArgs)
        $targetId = [string]$script:TodoMenuTargetId
        if ([string]::IsNullOrWhiteSpace($targetId)) { return }
        $script:Todos = @($script:Todos | Where-Object { [string]$_.id -ne $targetId })
        Save-Todos
        Update-TodoList
    })
    $script:TodoContextMenu = $menu
    $addAction = {
        $box = $script:TodoInputBox
        $text = Get-TextInputValue $box
        if ([string]::IsNullOrWhiteSpace($text)) { return }
        $script:Todos += [pscustomobject]@{
            id = [Guid]::NewGuid().ToString("N")
            text = $text
            done = $false
            createdAt = [DateTime]::UtcNow.ToString("o")
        }
        Save-Todos
        Clear-UiInput -Box $box
        Update-TodoList
    }
    $addButton.Add_Click($addAction)
    $inputBox.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $eventArgs.SuppressKeyPress = $true
            $eventArgs.Handled = $true
            $script:TodoAddButton.PerformClick()
        }
    })
    $closeButton = New-UiCloseButton -X 374 -Y 18 -Size 26 -Back $script:UiPal.Surface
    $script:TodoManagerWindow = $form
    $script:TodoRowPanels = @()
    $closeButton.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
    $form.Controls.Add($closeButton)
    $closeButton.BringToFront()
    Enable-UiWheelScroll -Root $scrollHost
    $form.Tag.Layout = @{
        Title = $title; CountLabel = $countLabel; HLine = $todoHLine; Scroll = $scrollHost; Stack = $stack
        Input = $inputResult.Container; AddButton = $addButton; Close = $closeButton
    }
    $relayoutTodo = {
        param($sender, $eventArgs)
        $L = $sender.Tag.Layout
        if ($null -eq $L) { return }
        $w = [int]$sender.ClientSize.Width
        $h = [int]$sender.ClientSize.Height
        if ($w -lt 200 -or $h -lt 200) { return }
        $inputTop = $h - 20 - 44
        $L.HLine.Width = $w - 40
        $L.CountLabel.Location = [System.Drawing.Point]::new(($w - 58) - $L.CountLabel.Width, 28)
        $L.Close.Left = $w - 46
        $L.Scroll.Location = [System.Drawing.Point]::new(0, 72)
        $L.Scroll.Size = [System.Drawing.Size]::new($w, [Math]::Max(80, $inputTop - 8 - 72))
        $L.Input.Location = [System.Drawing.Point]::new(20, $inputTop)
        $L.Input.Width = $w - 40
        $L.AddButton.Location = [System.Drawing.Point]::new($w - 20 - 64, $inputTop + 7)
        $rowW = [Math]::Max(200, $w - 40)
        $L.Stack.Width = $rowW
        foreach ($row in @($L.Stack.Controls)) {
            if ($null -ne $row -and -not $row.IsDisposed) { $row.Width = $rowW }
        }
    }
    $form.Add_Resize($relayoutTodo)
    $form.Add_FormClosed({
        $script:TodoManagerWindow = $null
        $script:TodoStack = $null
        $script:TodoScrollHost = $null
        $script:TodoHeaderCountLabel = $null
        $script:TodoRowPanels = @()
        $script:TodoListView = $null
        $script:TodoEmptyState = $null
        $script:TodoCountLabel = $null
        if ($null -ne $script:TodoContextMenu) {
            try { $script:TodoContextMenu.Dispose() } catch { }
            $script:TodoContextMenu = $null
        }
    })
    Update-TodoList
    $form.Show()
    $form.BringToFront()
}
# =====================================================================
# S4 · 提醒与倒计时（440×680）
# =====================================================================
$script:ReminderManagerWindow = $null
$script:ReminderTabControl = $null
$script:ReminderTabRemind = $null
$script:ReminderTabCountdown = $null
$script:ReminderListScroll = $null
$script:ReminderListStack = $null
$script:ReminderFocusCard = $null
$script:ReminderBigCard = $null
$script:ReminderFocusButton = $null
$script:ReminderBigStartButton = $null
$script:ReminderBigCancelButton = $null
$script:ReminderDurationPanel = $null
$script:ReminderDurationBox = $null
$script:CountdownPresetMinutes = 25
$script:ReminderInputBox = $null
$script:ReminderUiTimer = $null
$script:ReminderRowPanels = @()
$script:ReminderMenuTargetId = ""
$script:ReminderListMenu = $null
$script:ReminderActiveTab = 0
function Test-UiCountdownActive {
    return ($null -ne $script:CountdownEndsAt -and $script:CountdownEndsAt -gt [DateTime]::Now)
}
function Get-UiCountdownSnapshot {
    $active = Test-UiCountdownActive
    $preset = 25
    if ($null -ne $script:CountdownPresetMinutes) { $preset = [int]$script:CountdownPresetMinutes }
    if ($preset -lt 1) { $preset = 1 }
    if ($preset -gt 180) { $preset = 180 }
    if (-not $active) {
        return [pscustomobject]@{ Active = $false; TimeText = ("{0:00}:00" -f $preset); Progress = 0.0; Title = "专注倒计时"; TotalMinutes = $preset }
    }
    $total = 1500.0
    if ($null -ne $script:CountdownTotalSeconds -and [int]$script:CountdownTotalSeconds -gt 0) { $total = [double]$script:CountdownTotalSeconds }
    $remaining = $script:CountdownEndsAt - [DateTime]::Now
    $remainingSeconds = [Math]::Max(0.0, $remaining.TotalSeconds)
    $wholeSeconds = [int][Math]::Floor($remainingSeconds)
    $mins = [int][Math]::Floor($wholeSeconds / 60)
    $secs = [int]($wholeSeconds % 60)
    $progress = 1.0 - ($remainingSeconds / [Math]::Max(1.0, $total))
    $label = [string]$script:CountdownLabel
    if ([string]::IsNullOrWhiteSpace($label)) { $label = "专注倒计时" }
    return [pscustomobject]@{
        Active = $true
        TimeText = ("{0:00}:{1:00}" -f $mins, $secs)
        Progress = [Math]::Max(0.0, [Math]::Min(1.0, $progress))
        Title = $label
        TotalMinutes = [int][Math]::Round($total / 60)
    }
}
function Draw-UiRing {
    param($Graphics, [single]$Cx, [single]$Cy, [single]$Radius, [double]$Progress, [string]$TimeText, [double]$TimePx = 20, [bool]$Muted = $false)
    $g = $Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $d = [single]($Radius * 2)
    $x = [single]($Cx - $Radius)
    $y = [single]($Cy - $Radius)
    $trackPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(90, $script:UiPal.Ink), 2)
    try { $g.DrawEllipse($trackPen, $x, $y, $d, $d) } finally { $trackPen.Dispose() }
    if ($Progress -gt 0.002) {
        $sweep = [single]([Math]::Min(359.9, 360.0 * [double]$Progress))
        $arcPen = [System.Drawing.Pen]::new($(if ($Muted) { $script:UiPal.Muted } else { $script:UiPal.Accent }), 4.2)
        try {
            $arcPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
            $arcPen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
            $g.DrawArc($arcPen, [single]($x + 1.6), [single]($y + 1.6), [single]($d - 3.2), [single]($d - 3.2), -90, $sweep)
        }
        finally { $arcPen.Dispose() }
    }
    $font = Get-UiFont -Px $TimePx -Weight "Bold"
    $brush = [System.Drawing.SolidBrush]::new($(if ($Muted) { $script:UiPal.Muted } else { $script:UiPal.Ink }))
    $fmt = [System.Drawing.StringFormat]::new()
    $fmt.Alignment = [System.Drawing.StringAlignment]::Center
    $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
    $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
    try {
        $g.DrawString($TimeText, $font, $brush, [System.Drawing.RectangleF]::new([single]($Cx - $Radius), [single]($Cy - $Radius - 2), $d, $d), $fmt)
    }
    finally { $brush.Dispose(); $fmt.Dispose() }
}
function Get-UiReminderStatusText {
    param([string]$Status)
    switch ($Status) {
        "pending" { return "待提醒" }
        "fired" { return "已提醒" }
        "expired" { return "已过期" }
        default { return "待提醒" }
    }
}
function Get-UiReminderTimeText {
    param([object]$Reminder)
    $fire = [DateTime]$Reminder.fireDate
    $status = Get-ReminderStatus -Reminder $Reminder
    $today = [DateTime]::Today
    $day = ""
    if ($fire.Date -eq $today) { $day = "今天" }
    elseif ($fire.Date -eq $today.AddDays(1)) { $day = "明天" }
    elseif ($fire.Date -eq $today.AddDays(-1)) { $day = "昨天" }
    else { $day = $fire.ToString("MM-dd") }
    if ($status -eq "pending" -and $fire.Date -eq $today) { return $fire.ToString("HH:mm") }
    return "$day $($fire.ToString('HH:mm'))"
}
function Set-UiCountdownPresetMinutes {
    param([int]$Minutes)
    $m = [int]$Minutes
    if ($m -lt 1) { $m = 1 }
    if ($m -gt 180) { $m = 180 }
    $script:CountdownPresetMinutes = $m
    if ($null -ne $script:ReminderDurationBox -and -not $script:ReminderDurationBox.IsDisposed) {
        if ([string]$script:ReminderDurationBox.Text -ne [string]$m) { $script:ReminderDurationBox.Text = [string]$m }
    }
    Update-ReminderUi
    return $m
}
function Set-UiCountdownDurationFromBox {
    $box = $script:ReminderDurationBox
    if ($null -eq $box -or $box.IsDisposed) { return }
    $txt = ([string]$box.Text).Trim()
    if ($txt -notmatch '^\d{1,3}$') {
        [void](Set-UiCountdownPresetMinutes ([int]$script:CountdownPresetMinutes))
        return
    }
    [void](Set-UiCountdownPresetMinutes ([int]$txt))
}
function Invoke-UiCountdownToggle {
    if (Test-UiCountdownActive) {
        $script:CountdownEndsAt = $null
        $script:CountdownLabel = ""
        $script:CountdownTotalSeconds = $null
        Save-Reminders
        Hide-CountdownBubble
    }
    else {
        $mins = [int]$script:CountdownPresetMinutes
        # 点开始前再读一次输入框，避免用户输入后直接点按钮（未触发 Leave）时用到旧值。
        $box = $script:ReminderDurationBox
        if ($null -ne $box -and -not $box.IsDisposed) {
            $txt = ([string]$box.Text).Trim()
            if ($txt -match '^\d{1,3}$') {
                $mins = [int]$txt
                if ($mins -lt 1) { $mins = 1 }
                if ($mins -gt 180) { $mins = 180 }
                $script:CountdownPresetMinutes = $mins
            }
        }
        if ($mins -lt 1) { $mins = 1 }
        if ($mins -gt 180) { $mins = 180 }
        Start-Countdown -Minutes $mins -Label "专注倒计时"
    }
    Update-ReminderUi
    Update-ReminderList
}
function Update-ReminderUi {
    $win = $script:ReminderManagerWindow
    if ($null -eq $win -or $win.IsDisposed) { return }
    $active = Test-UiCountdownActive
    $preset = 25
    if ($null -ne $script:CountdownPresetMinutes) { $preset = [int]$script:CountdownPresetMinutes }
    $bigStart = $script:ReminderBigStartButton
    $bigCancel = $script:ReminderBigCancelButton
    $durPanel = $script:ReminderDurationPanel
    if ($null -ne $bigStart -and -not $bigStart.IsDisposed) {
        $wantText = "开始 $preset 分钟专注"
        if ([string]$bigStart.Text -ne $wantText) { $bigStart.Text = $wantText }
        $bigStart.Visible = (-not $active)
    }
    if ($null -ne $bigCancel -and -not $bigCancel.IsDisposed) { $bigCancel.Visible = $active }
    if ($null -ne $durPanel -and -not $durPanel.IsDisposed) { $durPanel.Visible = (-not $active) }
    if ($null -ne $script:ReminderFocusCard -and -not $script:ReminderFocusCard.IsDisposed) { $script:ReminderFocusCard.Invalidate() }
    if ($null -ne $script:ReminderBigCard -and -not $script:ReminderBigCard.IsDisposed) { $script:ReminderBigCard.Invalidate() }
}
function Update-ReminderList {
    $win = $script:ReminderManagerWindow
    if ($null -eq $win -or $win.IsDisposed) { return }
    $stack = $script:ReminderListStack
    $scroll = $script:ReminderListScroll
    if ($null -eq $stack -or $stack.IsDisposed -or $null -eq $scroll -or $scroll.IsDisposed) { return }
    try { $scroll.AutoScrollPosition = [System.Drawing.Point]::new(0, 0) } catch { }
    $rowW = [Math]::Max(220, [int]$win.ClientSize.Width - 40)
    foreach ($old in @($script:ReminderRowPanels)) { try { $old.Dispose() } catch { } }
    $script:ReminderRowPanels = @()
    $stack.Controls.Clear()
    $all = @($script:Reminders)
    $pending = @($all | Where-Object { (Get-ReminderStatus -Reminder $_) -eq "pending" } | Sort-Object { [DateTime]$_.fireDate })
    $history = @($all | Where-Object { (Get-ReminderStatus -Reminder $_) -in @("fired", "expired") } | Sort-Object { [DateTime]$_.fireDate } -Descending)
    $ordered = @($pending) + @($history)
    $y = 0
    foreach ($reminder in $ordered) {
        $status = [string](Get-ReminderStatus -Reminder $reminder)
        $isHistory = ($status -ne "pending")
        $timeText = Get-UiReminderTimeText -Reminder $reminder
        $statusText = Get-UiReminderStatusText -Status $status
        $row = [DieqiUi.UiRoundPanel]::new()
        $row.Radius = 12
        $row.FillColor = $script:UiPal.Soft
        $row.StrokeColor = $script:UiPal.Ink
        $row.StrokeWidth = 1.5
        $row.BackColor = $script:UiPal.Surface
        $row.Location = [System.Drawing.Point]::new(0, $y)
        $row.Size = [System.Drawing.Size]::new($rowW, 54)
        $row.Tag = [pscustomobject]@{ Reminder = $reminder; IsHistory = $isHistory; TimeText = $timeText; StatusText = $statusText }
        $row.Add_Paint({
            param($sender, $eventArgs)
            $state = $sender.Tag
            $g = $eventArgs.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $tFont = Get-UiFont -Px 12.5 -Weight "Bold"
            $cFont = Get-UiFont -Px 12.5 -Weight "Medium"
            $sFont = Get-UiFont -Px 11 -Weight "Regular"
            $timeColor = if ($state.IsHistory) { $script:UiPal.Muted } else { $script:UiPal.Accent }
            $contentColor = if ($state.IsHistory) { $script:UiPal.Muted } else { $script:UiPal.Ink }
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
            $tb = [System.Drawing.SolidBrush]::new($timeColor)
            $cb = [System.Drawing.SolidBrush]::new($contentColor)
            $sb = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            try {
                $timeW = 92
                $g.DrawString([string]$state.TimeText, $tFont, $tb, [System.Drawing.RectangleF]::new(16, 0, $timeW, $sender.Height), $fmt)
                $statusW = Measure-UiTextWidth -Text ([string]$state.StatusText) -Font $sFont
                $contentX = 112
                $contentW = [Math]::Max(40, $sender.Width - $contentX - $statusW - 34)
                $g.DrawString([string]$state.Reminder.text, $cFont, $cb, [System.Drawing.RectangleF]::new($contentX, 0, $contentW, $sender.Height), $fmt)
                if ($state.IsHistory) {
                    $midY = [single]($sender.Height / 2 + 1)
                    $strikePen = [System.Drawing.Pen]::new($script:UiPal.Muted, 1)
                    try {
                        $timeShown = [Math]::Min((Measure-UiTextWidth -Text ([string]$state.TimeText) -Font $tFont), $timeW)
                        $g.DrawLine($strikePen, [single]18, $midY, [single](18 + $timeShown), $midY)
                        $contentShown = [Math]::Min((Measure-UiTextWidth -Text ([string]$state.Reminder.text) -Font $cFont), $contentW)
                        $g.DrawLine($strikePen, [single]($contentX + 1), $midY, [single]($contentX + $contentShown + 1), $midY)
                    }
                    finally { $strikePen.Dispose() }
                }
                $fmtS = [System.Drawing.StringFormat]::new()
                $fmtS.Alignment = [System.Drawing.StringAlignment]::Far
                $fmtS.LineAlignment = [System.Drawing.StringAlignment]::Center
                $fmtS.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
                try {
                    $g.DrawString([string]$state.StatusText, $sFont, $sb, [System.Drawing.RectangleF]::new($sender.Width - $statusW - 16, 0, $statusW + 10, $sender.Height), $fmtS)
                }
                finally { $fmtS.Dispose() }
            }
            finally { $tb.Dispose(); $cb.Dispose(); $sb.Dispose(); $fmt.Dispose() }
        })
        $row.Add_MouseUp({
            param($sender, $eventArgs)
            if ($eventArgs.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
                $script:ReminderMenuTargetId = [string]$sender.Tag.Reminder.id
                if ($null -ne $script:ReminderListMenu) { $script:ReminderListMenu.Show([System.Windows.Forms.Cursor]::Position) }
            }
        })
        $stack.Controls.Add($row)
        $script:ReminderRowPanels += $row
        Enable-UiWheelScroll -Root $row
        $y += 62
    }
    if ($ordered.Count -eq 0) {
        $empty = [DieqiUi.UiRoundPanel]::new()
        $empty.Radius = 12
        $empty.FillColor = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)
        $empty.StrokeWidth = 0
        $empty.BackColor = $script:UiPal.Surface
        $empty.Location = [System.Drawing.Point]::new(0, 10)
        $empty.Size = [System.Drawing.Size]::new($rowW, 180)
        $empty.Tag = [pscustomobject]@{ Title = "还没有任何提醒"; Subtitle = "在下面说一句，比如「20:30 提醒我喝水」" }
        $empty.Add_Paint({
            param($sender, $eventArgs)
            $g = $eventArgs.Graphics
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.Alignment = [System.Drawing.StringAlignment]::Center
            $b1 = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
            $b2 = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            try {
                $g.DrawString([string]$sender.Tag.Title, (Get-UiFont -Px 13.5 -Weight "Bold"), $b1, [System.Drawing.RectangleF]::new(0, 62, $sender.Width, 26), $fmt)
                $g.DrawString([string]$sender.Tag.Subtitle, (Get-UiFont -Px 11.5 -Weight "Regular"), $b2, [System.Drawing.RectangleF]::new(0, 92, $sender.Width, 24), $fmt)
            }
            finally { $b1.Dispose(); $b2.Dispose(); $fmt.Dispose() }
        })
        $stack.Controls.Add($empty)
        Enable-UiWheelScroll -Root $empty
        $y = 200
    }
    $totalH = [Math]::Max(20, $(if ($ordered.Count -eq 0) { 200 } else { $y - 8 }))
    $stack.Location = [System.Drawing.Point]::new(20, 0)
    $stack.Size = [System.Drawing.Size]::new($rowW, $totalH)
    try { $scroll.AutoScrollMinSize = [System.Drawing.Size]::new(0, $totalH) } catch { }
    Update-ReminderUi
}
function Submit-UiReminderInput {
    $box = $script:ReminderInputBox
    $text = Get-TextInputValue $box
    if ([string]::IsNullOrWhiteSpace($text)) { return }
    Clear-UiInput -Box $box
    if ($null -eq $script:ChatSendQueue) { $script:ChatSendQueue = [System.Collections.Queue]::new() }
    $script:ChatSendQueue.Enqueue([pscustomobject]@{ Text = $text; Source = "window" })
    $win = $script:ReminderManagerWindow
    if ($null -ne $win -and -not $win.IsDisposed -and $win.IsHandleCreated) {
        $win.BeginInvoke([System.Windows.Forms.MethodInvoker]{ Invoke-ChatSendQueue }) | Out-Null
    }
    else {
        Invoke-ChatSendQueue
    }
}
function Show-ReminderManagerWindow {
    if ($null -ne $script:ReminderManagerWindow -and -not $script:ReminderManagerWindow.IsDisposed) {
        $script:ReminderManagerWindow.Show()
        $script:ReminderManagerWindow.BringToFront()
        $script:ReminderManagerWindow.Activate()
        Update-ReminderList
        return
    }
    $surface = $script:UiPal.Surface
    $form = New-UiWindow -Width 440 -Height 680 -Radius 22 -MinWidth 400 -MinHeight 540
    $form.Text = "提醒与倒计时"
    $form.Tag.ScrollHost = $null
    $title = New-UiLabel -Text "提醒与倒计时" -Px 19 -Weight "Bold" -Back $surface
    $title.Location = [System.Drawing.Point]::new(20, 22)
    $form.Controls.Add($title)
    $tabs = New-UiSegmented -Items @("提醒", "倒计时") -SelectedIndex 0 -X 250 -Y 18 -W 136 -H 32 -Radius 9 -SelectedFill $script:UiPal.AccentSoft -Back $surface
    $tabs.Tag.OnSelect = {
        param($idx)
        $script:ReminderActiveTab = [int]$idx
        if ($null -ne $script:ReminderTabRemind) { $script:ReminderTabRemind.Visible = ([int]$idx -eq 0) }
        if ($null -ne $script:ReminderTabCountdown) { $script:ReminderTabCountdown.Visible = ([int]$idx -eq 1) }
        Update-ReminderUi
    }
    $form.Controls.Add($tabs)
    $script:ReminderTabControl = $tabs
    $headerLine = New-UiHLine -X 20 -Y 62 -W 400
    $form.Controls.Add($headerLine)
    # ---------- 提醒页（只有提醒列表 + 输入框；专注倒计时挪到「倒计时」页） ----------
    $pageRemind = [System.Windows.Forms.Panel]::new()
    $pageRemind.Location = [System.Drawing.Point]::new(0, 70)
    $pageRemind.Size = [System.Drawing.Size]::new(440, 610)
    $pageRemind.BackColor = $surface
    $form.Controls.Add($pageRemind)
    $script:ReminderTabRemind = $pageRemind
    $myTitle = New-UiLabel -Text "我的提醒" -Px 14 -Weight "Bold" -Back $surface
    $myTitle.Location = [System.Drawing.Point]::new(20, 2)
    $pageRemind.Controls.Add($myTitle)
    $listScroll = [System.Windows.Forms.Panel]::new()
    $listScroll.Location = [System.Drawing.Point]::new(0, 30)
    $listScroll.Size = [System.Drawing.Size]::new(440, 512)
    $listScroll.BackColor = $surface
    $listScroll.AutoScroll = $true
    $pageRemind.Controls.Add($listScroll)
    $form.Tag.ScrollHost = $listScroll
    $script:ReminderListScroll = $listScroll
    $listStack = [System.Windows.Forms.Panel]::new()
    $listStack.Location = [System.Drawing.Point]::new(20, 0)
    $listStack.Size = [System.Drawing.Size]::new(400, 20)
    $listStack.BackColor = $surface
    $listScroll.Controls.Add($listStack)
    $script:ReminderListStack = $listStack
    $inputResult = New-UiInput -Placeholder "一句话设置提醒，或「取消提醒…」" -X 20 -Y 550 -W 400 -H 44 -Radius 12 -Px 12.5 -Back $surface
    $inputResult.Container.Padding = [System.Windows.Forms.Padding]::new(14, 5, 58, 5)
    $pageRemind.Controls.Add($inputResult.Container)
    $inputBox = $inputResult.TextBox
    $script:ReminderInputBox = $inputBox
    $sendButton = New-UiButton -Text "→" -Kind Primary -X 382 -Y 557 -W 30 -H 30 -Radius 15 -Px 14 -Weight "Bold"
    $pageRemind.Controls.Add($sendButton)
    $sendButton.BringToFront()
    $sendButton.Add_Click({ param($sender, $eventArgs) Submit-UiReminderInput })
    $inputBox.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $eventArgs.SuppressKeyPress = $true
            $eventArgs.Handled = $true
            Submit-UiReminderInput
        }
    })
    Enable-UiWheelScroll -Root $listScroll
    # ---------- 倒计时页（专注倒计时只在这里；可调时长；开始按钮居中） ----------
    $pageCountdown = [System.Windows.Forms.Panel]::new()
    $pageCountdown.Location = [System.Drawing.Point]::new(0, 70)
    $pageCountdown.Size = [System.Drawing.Size]::new(440, 610)
    $pageCountdown.BackColor = $surface
    $pageCountdown.Visible = $false
    $form.Controls.Add($pageCountdown)
    $script:ReminderTabCountdown = $pageCountdown
    $bigCard = New-UiCard -X 20 -Y 20 -W 400 -H 326 -Radius 16 -Fill $surface -Stroke $script:UiPal.Ink -StrokeWidth 2 -Back $surface
    $bigCard.Add_Paint({
        param($sender, $eventArgs)
        $g = $eventArgs.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $snap = Get-UiCountdownSnapshot
        $cw = [single]$sender.Width
        Draw-UiRing -Graphics $g -Cx ($cw / 2) -Cy 96 -Radius 64 -Progress ([double]$snap.Progress) -TimeText ([string]$snap.TimeText) -TimePx 30 -Muted (-not [bool]$snap.Active)
        $fmt = [System.Drawing.StringFormat]::new()
        $fmt.Alignment = [System.Drawing.StringAlignment]::Center
        $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
        $tb = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
        $mb = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
        try {
            if ($snap.Active) {
                $g.DrawString([string]$snap.Title, (Get-UiFont -Px 14 -Weight "Bold"), $tb, [System.Drawing.RectangleF]::new(0, 170, $cw, 24), $fmt)
                $g.DrawString("到点蝶祈会轻声提醒你", (Get-UiFont -Px 11 -Weight "Regular"), $mb, [System.Drawing.RectangleF]::new(0, 196, $cw, 18), $fmt)
            }
            else {
                $g.DrawString("当前没有进行中的倒计时", (Get-UiFont -Px 13 -Weight "Medium"), $mb, [System.Drawing.RectangleF]::new(0, 170, $cw, 24), $fmt)
                $g.DrawString("设置时长后点下方按钮开始一段专注", (Get-UiFont -Px 11 -Weight "Regular"), $mb, [System.Drawing.RectangleF]::new(0, 196, $cw, 18), $fmt)
            }
        }
        finally { $tb.Dispose(); $mb.Dispose(); $fmt.Dispose() }
    })
    $pageCountdown.Controls.Add($bigCard)
    $script:ReminderBigCard = $bigCard
    # 时长调节：− [ 25 ] + 分钟
    $durPanel = [System.Windows.Forms.Panel]::new()
    $durPanel.Size = [System.Drawing.Size]::new(196, 34)
    $durPanel.BackColor = $surface
    $durMinus = New-UiButton -Text "−" -Kind Secondary -X 0 -Y 1 -W 32 -H 32 -Radius 16 -Px 15 -Weight "Bold" -Back $surface
    $durResult = New-UiInput -Text ([string]$script:CountdownPresetMinutes) -X 40 -Y 1 -W 64 -H 32 -Radius 8 -Px 12.5 -Align "Center" -Back $surface
    $durBox = $durResult.TextBox
    $durBox.MaxLength = 3
    $durPlus = New-UiButton -Text "+" -Kind Secondary -X 112 -Y 1 -W 32 -H 32 -Radius 16 -Px 15 -Weight "Bold" -Back $surface
    $durUnit = New-UiLabel -Text "分钟" -Px 11.5 -Weight "Regular" -Color $script:UiPal.Muted -Back $surface
    $durUnit.Location = [System.Drawing.Point]::new(152, 9)
    $durPanel.Controls.Add($durMinus)
    $durPanel.Controls.Add($durResult.Container)
    $durPanel.Controls.Add($durPlus)
    $durPanel.Controls.Add($durUnit)
    $bigCard.Controls.Add($durPanel)
    $script:ReminderDurationPanel = $durPanel
    $script:ReminderDurationBox = $durBox
    $durMinus.Add_Click({
        param($sender, $eventArgs)
        $m = [int]$script:CountdownPresetMinutes - 5
        [void](Set-UiCountdownPresetMinutes $m)
    })
    $durPlus.Add_Click({
        param($sender, $eventArgs)
        $m = [int]$script:CountdownPresetMinutes + 5
        [void](Set-UiCountdownPresetMinutes $m)
    })
    $durBox.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $eventArgs.SuppressKeyPress = $true
            $eventArgs.Handled = $true
            Set-UiCountdownDurationFromBox
        }
    })
    $durBox.Add_Leave({ param($sender, $eventArgs) Set-UiCountdownDurationFromBox })
    # 输入框里的占位/提示逻辑不需要；纯数字过滤
    $durBox.Add_KeyPress({
        param($sender, $eventArgs)
        if (-not [char]::IsDigit($eventArgs.KeyChar) -and -not [char]::IsControl($eventArgs.KeyChar)) { $eventArgs.Handled = $true }
    })
    $bigStart = New-UiButton -Text "开始 25 分钟专注" -Kind Primary -X 118 -Y 272 -W 164 -H 36 -Radius 10 -Px 12.5 -Weight "Bold" -Back $surface
    $bigStart.Add_Click({ param($sender, $eventArgs) Invoke-UiCountdownToggle })
    $bigCard.Controls.Add($bigStart)
    $script:ReminderBigStartButton = $bigStart
    $bigCancel = New-UiButton -Text "取消倒计时" -Kind Secondary -X 136 -Y 272 -W 128 -H 36 -Radius 10 -Px 12.5 -Weight "Bold" -Back $surface
    $bigCancel.Visible = $false
    $bigCancel.Add_Click({ param($sender, $eventArgs) Invoke-UiCountdownToggle })
    $bigCard.Controls.Add($bigCancel)
    $script:ReminderBigCancelButton = $bigCancel
    $tip = New-UiLabel -Text "点 − / ＋ 或直接输入分钟数（1–180），再开始专注" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted -NoAutoSize -Back $surface
    $tip.Location = [System.Drawing.Point]::new(24, 360)
    $tip.Size = [System.Drawing.Size]::new(392, 22)
    $tip.TextAlign = [System.Drawing.ContentAlignment]::MiddleLeft
    $pageCountdown.Controls.Add($tip)
    $menu = New-UiMiniMenu -Texts @("取消这条提醒") -Handlers @({
        param($sender, $eventArgs)
        $targetId = [string]$script:ReminderMenuTargetId
        if ([string]::IsNullOrWhiteSpace($targetId)) { return }
        $script:Reminders = @($script:Reminders | Where-Object { [string]$_.id -ne $targetId })
        Save-Reminders
        Update-ReminderList
    })
    $script:ReminderListMenu = $menu
    $closeButton = New-UiCloseButton -X 398 -Y 16 -Size 26 -Back $surface
    $closeButton.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
    $form.Controls.Add($closeButton)
    $closeButton.BringToFront()
    # 窗口尺寸可调：两页与内部元素跟随重排
    $form.Tag.Layout = @{
        Title = $title; Tabs = $tabs; HLine = $headerLine; Close = $closeButton
        Remind = $pageRemind; Countdown = $pageCountdown; MyTitle = $myTitle
        ListScroll = $listScroll; ListStack = $listStack; Input = $inputResult.Container; Send = $sendButton
        BigCard = $bigCard; BigStart = $bigStart; BigCancel = $bigCancel; DurationPanel = $durPanel; Tip = $tip
    }
    $relayoutReminder = {
        param($sender, $eventArgs)
        $L = $sender.Tag.Layout
        if ($null -eq $L) { return }
        $w = [int]$sender.ClientSize.Width
        $h = [int]$sender.ClientSize.Height
        if ($w -lt 200 -or $h -lt 200) { return }
        $pageH = [Math]::Max(160, $h - 70)
        $L.Title.Left = 20
        $L.Close.Left = $w - 42
        $L.Tabs.Left = $w - 20 - 26 - 12 - 136
        $L.HLine.Width = $w - 40
        $L.Remind.Size = [System.Drawing.Size]::new($w, $pageH)
        $L.Countdown.Size = [System.Drawing.Size]::new($w, $pageH)
        $L.MyTitle.Location = [System.Drawing.Point]::new(20, 2)
        $L.ListScroll.Location = [System.Drawing.Point]::new(0, 30)
        $inputTop = $pageH - 16 - 44
        $L.ListScroll.Size = [System.Drawing.Size]::new($w, [Math]::Max(70, $inputTop - 8 - 30))
        $L.Input.Location = [System.Drawing.Point]::new(20, $inputTop)
        $L.Input.Width = $w - 40
        $L.Send.Location = [System.Drawing.Point]::new($w - 20 - 8 - 30, $inputTop + 7)
        $rowW = [Math]::Max(220, $w - 40)
        $L.ListStack.Left = 20
        $L.ListStack.Width = $rowW
        foreach ($row in @($L.ListStack.Controls)) {
            if ($null -ne $row -and -not $row.IsDisposed) { $row.Width = $rowW }
        }
        $cardW = [Math]::Max(260, $w - 40)
        $L.BigCard.Location = [System.Drawing.Point]::new(20, 20)
        $L.BigCard.Size = [System.Drawing.Size]::new($cardW, 326)
        if ($null -ne $L.BigStart -and -not $L.BigStart.IsDisposed) { $L.BigStart.Location = [System.Drawing.Point]::new([int](($cardW - $L.BigStart.Width) / 2), 272) }
        if ($null -ne $L.BigCancel -and -not $L.BigCancel.IsDisposed) { $L.BigCancel.Location = [System.Drawing.Point]::new([int](($cardW - $L.BigCancel.Width) / 2), 272) }
        if ($null -ne $L.DurationPanel -and -not $L.DurationPanel.IsDisposed) { $L.DurationPanel.Location = [System.Drawing.Point]::new([int](($cardW - $L.DurationPanel.Width) / 2), 228) }
        $L.Tip.Location = [System.Drawing.Point]::new(24, 20 + 326 + 14)
        $L.Tip.Width = [Math]::Max(200, $w - 48)
    }
    $form.Add_Resize($relayoutReminder)
    $timer = [System.Windows.Forms.Timer]::new()
    $timer.Interval = 500
    $timer.Add_Tick({
        try { Update-ReminderUi } catch { }
    })
    $script:ReminderUiTimer = $timer
    $script:ReminderManagerWindow = $form
    $script:ReminderRowPanels = @()
    $script:ReminderActiveTab = 0
    $script:ReminderFocusCard = $null
    $timer.Start()
    $form.Add_FormClosed({
        if ($null -ne $script:ReminderUiTimer) {
            try { $script:ReminderUiTimer.Stop(); $script:ReminderUiTimer.Dispose() } catch { }
            $script:ReminderUiTimer = $null
        }
        $script:ReminderManagerWindow = $null
        $script:ReminderListScroll = $null
        $script:ReminderListStack = $null
        $script:ReminderFocusCard = $null
        $script:ReminderBigCard = $null
        $script:ReminderFocusButton = $null
        $script:ReminderBigStartButton = $null
        $script:ReminderBigCancelButton = $null
        $script:ReminderDurationPanel = $null
        $script:ReminderDurationBox = $null
        $script:ReminderInputBox = $null
        $script:ReminderTabControl = $null
        $script:ReminderTabRemind = $null
        $script:ReminderTabCountdown = $null
        $script:ReminderRowPanels = @()
        $script:ReminderListView = $null
        $script:ReminderEmptyState = $null
        $script:ReminderStatusLabel = $null
        if ($null -ne $script:ReminderListMenu) {
            try { $script:ReminderListMenu.Dispose() } catch { }
            $script:ReminderListMenu = $null
        }
    })
    & $relayoutReminder $form $null
    Update-ReminderList
    $form.Show()
    $form.BringToFront()
}
# =====================================================================
# S5 · 记忆与习惯（440×520）
# =====================================================================
$script:MemoryNoteLabel = $null
function Update-MemoryEditorStatus {
    $count = @($script:Memory).Count
    $dirty = [bool]$script:MemoryEditorDirty
    $pending = [bool]$script:MemoryBackgroundPending
    if ($null -ne $script:MemoryInfoLabel -and -not $script:MemoryInfoLabel.IsDisposed) {
        if ([bool]$script:MemoryEnabled) { $info = "长期记忆已开启 · 共 $count 条 · 聊天/识屏搭话后自动整理" }
        else { $info = "长期记忆已关闭 · 共 $count 条 · 仍可手动查看、修改；可在「偏好设置 → 陪伴与互动」重新开启" }
        if ($dirty) { $info += " · 有未保存修改" }
        $script:MemoryInfoLabel.Text = $info
    }
    $hint = $script:MemoryHintLabel
    if ($null -ne $hint -and -not $hint.IsDisposed) {
        if ($pending -and $dirty) {
            $hint.Text = "后台刚更新了记忆，但你有未保存的修改 · 保存会覆盖，点「重新载入」查看最新"
            $hint.ForeColor = $script:UiPal.Accent
        }
        elseif ($dirty) {
            $hint.Text = "有未保存修改 · 点「保存修改」保存，或点「重新载入」放弃修改"
            $hint.ForeColor = $script:UiPal.Accent
        }
        elseif ($count -eq 0) {
            $hint.Text = "还没有记忆 · 直接写下想让蝶祈记住的事，一行一条"
            $hint.ForeColor = $script:UiPal.Muted
        }
        else {
            $hint.Text = ""
            $hint.ForeColor = $script:UiPal.Muted
        }
    }
}
function Update-MemoryManagerList {
    if ($null -eq $script:MemoryManagerWindow -or $script:MemoryManagerWindow.IsDisposed) { return }
    if ($null -eq $script:MemoryTextBox -or $script:MemoryTextBox.IsDisposed) { return }
    $script:MemoryListUpdating = $true
    try {
        $savedText = Get-MemoryEditorText
        $currentText = [string]$script:MemoryTextBox.Text
        if ([bool]$script:MemoryEditorDirty) {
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
    $surface = $script:UiPal.Surface
    $form = New-UiWindow -Width 440 -Height 520 -Radius 22 -MinWidth 380 -MinHeight 440
    $form.Text = "记忆与习惯"
    $script:MemoryManagerWindow = $form
    $title = New-UiLabel -Text "记忆与习惯" -Px 19 -Weight "Bold" -Back $surface
    $title.Location = [System.Drawing.Point]::new(20, 18)
    $form.Controls.Add($title)
    $sub = New-UiLabel -Text "一行一条，直接改" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted -Back $surface
    $sub.Location = [System.Drawing.Point]::new(300, 28)
    $form.Controls.Add($sub)
    $sub.Location = [System.Drawing.Point]::new(386 - $sub.Width, 28)
    $editor = New-UiInput -Multiline $true -X 20 -Y 64 -W 400 -H 250 -Radius 14 -Fill $script:UiPal.Soft -Px 12.5 -Back $surface
    $textBox = $editor.TextBox
    $textBox.Name = "MemoryTextBox"
    $textBox.AccessibleName = "长期记忆内容"
    $form.Controls.Add($editor.Container)
    $script:MemoryTextBox = $textBox
    $saveButton = New-UiButton -Text "保存修改" -Kind Primary -X 20 -Y 330 -W 162 -H 40 -Radius 12 -Px 13 -Weight "Bold" -Back $surface
    $reloadButton = New-UiButton -Text "重新载入" -Kind Secondary -X 194 -Y 330 -W 138 -H 40 -Radius 12 -Px 13 -Weight "Bold" -Back $surface
    $clearButton = New-UiButton -Text "清空全部" -Kind Ghost -X 342 -Y 330 -W 78 -H 40 -Radius 10 -Px 12.5 -Weight "Regular" -Back $surface -TextColor $script:UiPal.Muted
    $form.Controls.Add($saveButton)
    $form.Controls.Add($reloadButton)
    $form.Controls.Add($clearButton)
    $hintLabel = New-UiLabel -Text "" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted -NoAutoSize -Back $surface
    $hintLabel.Location = [System.Drawing.Point]::new(20, 382)
    $hintLabel.Size = [System.Drawing.Size]::new(400, 20)
    $hintLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $form.Controls.Add($hintLabel)
    $script:MemoryHintLabel = $hintLabel
    $noteLabel = New-UiLabel -Text "仅保存在本机，不上传；也可以直接对蝶祈说「记住：…」「忘掉…」" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted -NoAutoSize -Back $surface
    $noteLabel.Location = [System.Drawing.Point]::new(20, 414)
    $noteLabel.Size = [System.Drawing.Size]::new(400, 20)
    $noteLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $form.Controls.Add($noteLabel)
    $script:MemoryNoteLabel = $noteLabel
    # 旧的条数/状态标签保留为不可见状态载体（供测试与兼容读取），界面按设计不显示条数小字。
    $infoLabel = New-UiLabel -Text "" -Px 11 -Weight "Regular" -Color $script:UiPal.Muted
    $script:MemoryInfoLabel = $infoLabel
    $closeButton = New-UiCloseButton -X 398 -Y 14 -Size 26 -Back $surface
    $form.Controls.Add($closeButton)
    $closeButton.BringToFront()
    $script:MemorySaveButton = $saveButton
    $script:MemoryReloadButton = $reloadButton
    $script:MemoryClearButton = $clearButton
    $script:MemoryCloseButton = $closeButton
    $form.Tag.Save = $saveButton
    $form.Tag.Reload = $reloadButton
    $form.Tag.Clear = $clearButton
    $form.Tag.Close = $closeButton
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
    $form.Tag.Layout = @{
        Editor = $editor.Container; Save = $saveButton; Reload = $reloadButton; Clear = $clearButton
        Hint = $hintLabel; Note = $noteLabel; Sub = $sub; Close = $closeButton
    }
    $relayoutMemory = {
        param($sender, $eventArgs)
        $L = $sender.Tag.Layout
        if ($null -eq $L) { return }
        $w = [int]$sender.ClientSize.Width
        $h = [int]$sender.ClientSize.Height
        if ($w -lt 200 -or $h -lt 200) { return }
        $L.Close.Left = $w - 42
        $L.Sub.Location = [System.Drawing.Point]::new(($w - 54) - $L.Sub.Width, 28)
        $L.Editor.Width = $w - 40
        $noteY = $h - 16 - 20
        $hintY = $noteY - 26
        $btnY = $hintY - 16 - 40
        $L.Editor.Height = [Math]::Max(110, $btnY - 12 - 64)
        foreach ($lbl in @($L.Hint, $L.Note)) {
            $lbl.Left = 20
            $lbl.Top = $(if ($lbl -eq $L.Hint) { $hintY } else { $noteY })
            $lbl.Width = $w - 40
        }
        # 三个按钮按可用宽度等比收缩（默认 440 宽时与原设计一致：162 / 138 / 78）
        $avail = [Math]::Max(240, $w - 40)
        $btnScale = [Math]::Min(1.0, ($avail - 20) / 378.0)
        $saveW = [int][Math]::Round(162 * $btnScale)
        $reloadW = [int][Math]::Round(138 * $btnScale)
        $clearW = [Math]::Max(56, $avail - 20 - $saveW - $reloadW)
        $L.Save.Location = [System.Drawing.Point]::new(20, $btnY)
        $L.Save.Width = $saveW
        $L.Reload.Location = [System.Drawing.Point]::new(20 + $saveW + 10, $btnY)
        $L.Reload.Width = $reloadW
        $L.Clear.Location = [System.Drawing.Point]::new(20 + $saveW + 10 + $reloadW + 10, $btnY)
        $L.Clear.Width = $clearW
    }
    $form.Add_Resize($relayoutMemory)
    $form.Add_FormClosed({
        $script:MemoryManagerWindow = $null
        $script:MemoryTextBox = $null
        $script:MemoryInfoLabel = $null
        $script:MemoryHintLabel = $null
        $script:MemoryNoteLabel = $null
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
# =====================================================================
# S7 · 动作选择（440×900）
# =====================================================================
$script:ActionPickerWindow = $null
function Get-UiActionPickerItems {
    $catalog = @(Get-ActionCatalog -Refresh | Where-Object { $_.Interactive })
    $orderIds = @()
    try {
        $metaPath = Get-ActionMetadataPath
        if (Test-Path -LiteralPath $metaPath) {
            $meta = Get-Content -Raw -Encoding UTF8 -LiteralPath $metaPath | ConvertFrom-Json
            foreach ($entry in @($meta.actions)) {
                if ($null -ne $entry -and -not [string]::IsNullOrWhiteSpace([string]$entry.id)) {
                    $orderIds += ([string]$entry.id).ToLowerInvariant()
                }
            }
        }
    }
    catch { }
    $ordered = @()
    if ($orderIds.Count -gt 0) {
        $used = @{}
        foreach ($id in $orderIds) {
            $match = $catalog | Where-Object { ([string]$_.Id).ToLowerInvariant() -eq $id } | Select-Object -First 1
            if ($null -ne $match -and -not $used.ContainsKey($id)) {
                $ordered += $match
                $used[$id] = $true
            }
        }
        foreach ($action in $catalog) {
            if (-not $used.ContainsKey(([string]$action.Id).ToLowerInvariant())) { $ordered += $action }
        }
    }
    else {
        $ordered = @($catalog | Sort-Object Name)
    }
    return $ordered
}
function Show-ActionPickerWindow {
    if ($null -ne $script:ActionPickerWindow -and -not $script:ActionPickerWindow.IsDisposed) {
        $script:ActionPickerWindow.Show()
        $script:ActionPickerWindow.BringToFront()
        $script:ActionPickerWindow.Activate()
        return
    }
    $paper = $script:UiPal.Paper
    $form = New-UiWindow -Width 440 -Height 900 -Radius 22 -Paper -MinWidth 360 -MinHeight 420
    $form.Text = "选一个动作"
    $script:ActionPickerWindow = $form
    $title = New-UiLabel -Text "选一个动作" -Px 19 -Weight "Bold" -Back $paper
    $title.Location = [System.Drawing.Point]::new(22, 18)
    $form.Controls.Add($title)
    $closeButton = New-UiCloseButton -X 398 -Y 16 -Size 26 -Back $paper
    $closeButton.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
    $form.Controls.Add($closeButton)
    $scroll = [System.Windows.Forms.Panel]::new()
    $scroll.Location = [System.Drawing.Point]::new(0, 56)
    $scroll.Size = [System.Drawing.Size]::new(440, 844)
    $scroll.BackColor = $paper
    $scroll.AutoScroll = $true
    $form.Controls.Add($scroll)
    $form.Tag.ScrollHost = $scroll
    $stack = [System.Windows.Forms.Panel]::new()
    $stack.Location = [System.Drawing.Point]::new(22, 0)
    $stack.BackColor = $paper
    $scroll.Controls.Add($stack)
    $actions = @(Get-UiActionPickerItems)
    $y = 0
    foreach ($action in $actions) {
        $actionId = [string]$action.Id
        $isSelected = ($actionId -eq [string]$script:BaseActionId)
        $row = [DieqiUi.UiRoundPanel]::new()
        $row.Radius = 10
        $row.FillColor = $(if ($isSelected) { $script:UiPal.AccentSoft } else { $script:UiPal.Soft })
        $row.StrokeColor = $script:UiPal.Ink
        $row.StrokeWidth = $(if ($isSelected) { 2 } else { 1.5 })
        $row.BackColor = $paper
        $row.Location = [System.Drawing.Point]::new(0, $y)
        $row.Size = [System.Drawing.Size]::new(396, 40)
        $row.Cursor = [System.Windows.Forms.Cursors]::Hand
        $row.Tag = [pscustomobject]@{ Id = $actionId; Name = [string]$action.Name }
        $row.Add_Paint({
            param($sender, $eventArgs)
            $g = $eventArgs.Graphics
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
            $brush = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
            try {
                $g.DrawString([string]$sender.Tag.Name, (Get-UiFont -Px 12.5 -Weight "Medium"), $brush, [System.Drawing.RectangleF]::new(16, 0, $sender.Width - 32, $sender.Height), $fmt)
            }
            finally { $brush.Dispose(); $fmt.Dispose() }
        })
        $row.Add_MouseUp({
            param($sender, $eventArgs)
            if ($eventArgs.Button -ne [System.Windows.Forms.MouseButtons]::Left) { return }
            $targetId = [string]$sender.Tag.Id
            Set-ActionBase -Id $targetId | Out-Null
            $picker = $sender.FindForm()
            if ($null -ne $picker -and -not $picker.IsDisposed) { $picker.Close() }
        })
        $stack.Controls.Add($row)
        Enable-UiWheelScroll -Root $row
        $y += 48
    }
    $stack.Location = [System.Drawing.Point]::new(22, 0)
    $stack.Size = [System.Drawing.Size]::new(396, [Math]::Max(20, $y - 8))
    $scroll.AutoScrollMinSize = [System.Drawing.Size]::new(0, [Math]::Max(20, $y - 8))
    Enable-UiWheelScroll -Root $scroll
    $form.Tag.Layout = @{ Scroll = $scroll; Stack = $stack }
    $relayoutAction = {
        param($sender, $eventArgs)
        $L = $sender.Tag.Layout
        if ($null -eq $L) { return }
        $w = [int]$sender.ClientSize.Width
        $h = [int]$sender.ClientSize.Height
        if ($w -lt 200 -or $h -lt 200) { return }
        $L.Scroll.Location = [System.Drawing.Point]::new(0, 56)
        $L.Scroll.Size = [System.Drawing.Size]::new($w, [Math]::Max(80, $h - 56))
        $rowW = [Math]::Max(200, $w - 44)
        $L.Stack.Left = 22
        $L.Stack.Width = $rowW
        foreach ($row in @($L.Stack.Controls)) {
            if ($null -ne $row -and -not $row.IsDisposed) { $row.Width = $rowW }
        }
    }
    $form.Add_Resize($relayoutAction)
    $form.Add_FormClosed({
        $script:ActionPickerWindow = $null
    })
    $form.Show()
    $form.BringToFront()
}
