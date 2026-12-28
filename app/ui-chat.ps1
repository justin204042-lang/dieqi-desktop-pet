# =====================================================================
# 蝶祈桌宠 · 新版 S2 聊天窗口（440×720，气泡对话）+ 聊天记录追加（覆盖旧实现）
# =====================================================================
$script:ChatStack = $null
$script:ChatScrollHost = $null
$script:ChatBubbleRows = @()
$script:ChatBubbleNextY = 0
$script:ChatVoiceButton = $null
$script:ChatStatusLabel = $null

function Get-ChatBubbleTimeText {
    param([object]$Timestamp = $null)
    if ($null -eq $Timestamp) { return [DateTime]::Now.ToString("HH:mm") }
    try {
        $text = [string]$Timestamp
        if ([string]::IsNullOrWhiteSpace($text)) { return "" }
        $dt = [DateTime]::Parse($text)
        if ($dt.Kind -eq [System.DateTimeKind]::Utc) { $dt = $dt.ToLocalTime() }
        return $dt.ToString("HH:mm")
    }
    catch { return "" }
}

function Split-UiHistoryContent {
    param([string]$Content)
    $result = @{ Foreign = ""; Chinese = "" }
    $text = [string]$Content
    $idx = $text.IndexOf("`n（")
    if ($idx -gt 0 -and $text.EndsWith("）")) {
        $result.Foreign = $text.Substring(0, $idx).Trim()
        $result.Chinese = $text.Substring($idx + 2, $text.Length - $idx - 3).Trim()
    }
    else {
        $result.Chinese = $text
    }
    return $result
}

function New-UiChatBubbleModel {
    param(
        [ValidateSet("user", "assistant")]
        [string]$Role,
        [string]$Text,
        [string]$Foreign = "",
        [object[]]$Sources = @(),
        [string]$TimeText = "",
        [int]$MaxContentWidth = 400
    )
    $isUser = ($Role -eq "user")
    $padX = 14
    $padY = 10
    $contentBase = [Math]::Max(280, [int]$MaxContentWidth)
    $maxW = if ($isUser) { [int][Math]::Round($contentBase * 0.68) } else { [int][Math]::Round($contentBase * 0.795) }
    $innerMax = $maxW - 2 * $padX
    $text = [string]$Text
    $foreign = [string]$Foreign

    $bodyFont = $(if ($isUser) { Get-UiFont -Px 13 -Weight "Regular" } else { Get-UiFont -Px 13 -Weight "Regular" })
    $foreignFont = Get-UiFont -Px 14 -Weight "Medium"
    $timeFont = Get-UiFont -Px 10.5 -Weight "Regular"
    $srcTitleFont = Get-UiFont -Px 10.5 -Weight "Medium"
    $srcUrlFont = Get-UiFont -Px 10 -Weight "Regular"
    $srcHeadFont = Get-UiFont -Px 10.5 -Weight "Regular"

    $singleW = 0
    if (-not [string]::IsNullOrWhiteSpace($foreign)) { $singleW = [Math]::Max($singleW, (Measure-UiTextWidth -Text ($foreign -replace '\s+', ' ') -Font $foreignFont)) }
    if (-not [string]::IsNullOrWhiteSpace($text)) { $singleW = [Math]::Max($singleW, (Measure-UiTextWidth -Text ($text -replace '\s+', ' ') -Font $bodyFont)) }
    if ($singleW -lt 1) { $singleW = 40 }
    $contentW = [Math]::Min($innerMax, $singleW)

    $srcList = @()
    foreach ($source in @($Sources | Select-Object -First 3)) {
        if ($null -eq $source) { continue }
        $url = [string]$source.url
        if ([string]::IsNullOrWhiteSpace($url)) { continue }
        $title = [string]$source.title
        if ([string]::IsNullOrWhiteSpace($title)) { $title = $url }
        $title = ($title -replace '\s+', ' ').Trim()
        if ($title.Length -gt 64) { $title = $title.Substring(0, 64) + "…" }
        $srcList += [pscustomobject]@{ Title = $title; Url = $url }
    }

    $bubbleW = [Math]::Min($maxW, [Math]::Max(64, ($contentW + 2 * $padX)))
    if ($srcList.Count -gt 0) { $bubbleW = $maxW }
    $innerW = $bubbleW - 2 * $padX

    $foreignH = 0
    $textH = 0
    if (-not [string]::IsNullOrWhiteSpace($foreign)) {
        $foreignH = Measure-UiTextHeight -Text $foreign -Font $foreignFont -Width $innerW
    }
    if (-not [string]::IsNullOrWhiteSpace($text)) {
        $textH = Measure-UiTextHeight -Text $text -Font $bodyFont -Width $innerW
    }
    $timeH = 0
    if (-not $isUser -and -not [string]::IsNullOrWhiteSpace($TimeText)) { $timeH = 17 }

    $sourceEntries = @()
    $sourcesH = 0
    if ($srcList.Count -gt 0) {
        $srcInnerW = $innerW - 20
        $headH = 17
        $acc = 8 + $headH + 2
        $index = 1
        foreach ($src in $srcList) {
            $titleH = Measure-UiTextHeight -Text ("[$index] $($src.Title)") -Font $srcTitleFont -Width $srcInnerW
            $urlH = Measure-UiTextHeight -Text ([string]$src.Url) -Font $srcUrlFont -Width $srcInnerW
            $sourceEntries += [pscustomobject]@{ Index = $index; Title = $src.Title; Url = $src.Url; TitleH = $titleH; UrlH = $urlH; Y = $acc }
            $acc += $titleH + $urlH + 3
            $index++
        }
        $sourcesH = $acc + 6
    }

    $contentH = 0
    if ($foreignH -gt 0) { $contentH += $foreignH }
    if ($textH -gt 0) {
        if ($contentH -gt 0) { $contentH += 4 }
        $contentH += $textH
    }
    if ($timeH -gt 0) {
        if ($contentH -gt 0) { $contentH += 4 }
        $contentH += $timeH
    }
    if ($sourcesH -gt 0) {
        if ($contentH -gt 0) { $contentH += 8 }
        $contentH += $sourcesH
    }
    $bubbleH = $padY + $contentH + $padY
    if ($bubbleH -lt 36) { $bubbleH = 36 }

    return [pscustomobject]@{
        Role = $Role
        Text = $text
        Foreign = $foreign
        TimeText = $TimeText
        BubbleW = [int]$bubbleW
        BubbleH = [int]$bubbleH
        PadX = $padX
        PadY = $padY
        InnerW = $innerW
        ForeignH = $foreignH
        TextH = $textH
        TimeH = $timeH
        SourcesH = $sourcesH
        SourceEntries = @($sourceEntries)
        SourceCount = $srcList.Count
    }
}

function Add-ChatBubbleRow {
    param(
        [ValidateSet("user", "assistant", "system")]
        [string]$Role,
        [string]$Text,
        [string]$Foreign = "",
        [object[]]$Sources = @(),
        [string]$TimeText = ""
    )
    $stack = $script:ChatStack
    if ($null -eq $stack -or $stack.IsDisposed) { return }
    $contentW = 400
    if ($null -ne $script:ChatForm -and -not $script:ChatForm.IsDisposed) {
        $contentW = [Math]::Max(280, [int]$script:ChatForm.ClientSize.Width - 40)
    }
    $gap = 12
    $y = [int]$script:ChatBubbleNextY

    if ($Role -eq "system") {
        $font = Get-UiFont -Px 11 -Weight "Regular"
        $text = [string]$Text
        $h = (Measure-UiTextHeight -Text $text -Font $font -Width ($contentW - 20)) + 10
        $row = [DieqiUi.UiRoundPanel]::new()
        $row.Radius = 12
        $row.FillColor = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)
        $row.StrokeWidth = 0
        $row.BackColor = $script:UiPal.Surface
        $row.Location = [System.Drawing.Point]::new(0, $y)
        $row.Size = [System.Drawing.Size]::new($contentW, $h)
        $row.Tag = [pscustomobject]@{ Role = "system"; Text = $text }
        $row.Add_Paint({
            param($sender, $eventArgs)
            $g = $eventArgs.Graphics
            $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
            $fmt = [System.Drawing.StringFormat]::new()
            $fmt.Alignment = [System.Drawing.StringAlignment]::Center
            $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
            $brush = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            try {
                $g.DrawString([string]$sender.Tag.Text, (Get-UiFont -Px 11 -Weight "Regular"), $brush, [System.Drawing.RectangleF]::new(10, 0, $sender.Width - 20, $sender.Height), $fmt)
            }
            finally { $brush.Dispose(); $fmt.Dispose() }
        })
        $stack.Controls.Add($row)
        $script:ChatBubbleRows += $row
        Enable-UiWheelScroll -Root $row
        $script:ChatBubbleNextY = $y + $h + $gap
        return
    }

    $isUser = ($Role -eq "user")
    $model = New-UiChatBubbleModel -Role $Role -Text $Text -Foreign $Foreign -Sources $Sources -TimeText $TimeText -MaxContentWidth $contentW
    $row = [DieqiUi.UiRoundPanel]::new()
    $row.Radius = 14
    $row.FillColor = $(if ($isUser) { $script:UiPal.AccentSoft } else { $script:UiPal.Soft })
    $row.StrokeColor = $script:UiPal.Ink
    $row.StrokeWidth = 2
    $row.BackColor = $script:UiPal.Surface
    $left = if ($isUser) { $contentW - [int]$model.BubbleW } else { 0 }
    $row.Location = [System.Drawing.Point]::new($left, $y)
    $row.Size = [System.Drawing.Size]::new([int]$model.BubbleW, [int]$model.BubbleH)
    $row.Tag = $model
    $row.Add_Paint({
        param($sender, $eventArgs)
        $m = $sender.Tag
        $g = $eventArgs.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
        $padX = [int]$m.PadX
        $y2 = [single]$m.PadY
        $innerW = [int]$m.InnerW
        $wrapFmt = [System.Drawing.StringFormat]::new()
        $isUserBubble = ([string]$m.Role -eq "user")
        if (-not [string]::IsNullOrWhiteSpace([string]$m.Foreign)) {
            $ff = Get-UiFont -Px 14 -Weight "Medium"
            $fh = [int]$m.ForeignH
            $fb = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
            try { $g.DrawString([string]$m.Foreign, $ff, $fb, [System.Drawing.RectangleF]::new($padX, $y2, $innerW, $fh + 4)) }
            finally { $fb.Dispose() }
            $y2 += $fh + 4
        }
        if (-not [string]::IsNullOrWhiteSpace([string]$m.Text)) {
            $tf = Get-UiFont -Px 13 -Weight "Regular"
            $th = [int]$m.TextH
            $zhColor = if ($isUserBubble) { $script:UiPal.Ink } elseif (-not [string]::IsNullOrWhiteSpace([string]$m.Foreign)) { $script:UiPal.Muted } else { $script:UiPal.Ink }
            $tb = [System.Drawing.SolidBrush]::new($zhColor)
            try { $g.DrawString([string]$m.Text, $tf, $tb, [System.Drawing.RectangleF]::new($padX, $y2, $innerW, $th + 4)) }
            finally { $tb.Dispose() }
            $y2 += $th + 4
        }
        if ([int]$m.TimeH -gt 0) {
            $tmB = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            $tmFmt = [System.Drawing.StringFormat]::new()
            $tmFmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            try { $g.DrawString([string]$m.TimeText, (Get-UiFont -Px 10.5 -Weight "Regular"), $tmB, [System.Drawing.RectangleF]::new($padX, $y2, $innerW, 16), $tmFmt) }
            finally { $tmB.Dispose(); $tmFmt.Dispose() }
            $y2 += [int]$m.TimeH + 4
        }
        if ([int]$m.SourceCount -gt 0) {
            $y2 += 4
            $boxRect = [System.Drawing.RectangleF]::new($padX, $y2, $innerW, [int]$m.SourcesH)
            $sp = Get-UiRoundPath -X $boxRect.X -Y $boxRect.Y -W $boxRect.Width -H $boxRect.Height -Radius 8
            $sFill = [System.Drawing.SolidBrush]::new($script:UiPal.Surface)
            $sPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(150, $script:UiPal.Ink), 1.2)
            try {
                $g.FillPath($sFill, $sp)
                $g.DrawPath($sPen, $sp)
            }
            finally { $sFill.Dispose(); $sPen.Dispose(); $sp.Dispose() }
            $headBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
            $headFmt = [System.Drawing.StringFormat]::new()
            $headFmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
            try {
                $g.DrawString("参考来源 · 联网搜索", (Get-UiFont -Px 10.5 -Weight "Regular"), $headBrush, [System.Drawing.RectangleF]::new($padX + 10, $y2 + 6, $innerW - 20, 16), $headFmt)
            }
            finally { $headBrush.Dispose(); $headFmt.Dispose() }
            foreach ($entry in @($m.SourceEntries)) {
                $entryY = $y2 + [int]$entry.Y
                $tb2 = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
                $ub = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
                try {
                    $g.DrawString(("[{0}] {1}" -f [int]$entry.Index, [string]$entry.Title), (Get-UiFont -Px 10.5 -Weight "Medium"), $tb2, [System.Drawing.RectangleF]::new($padX + 10, $entryY, $innerW - 20, [int]$entry.TitleH + 2))
                    $g.DrawString([string]$entry.Url, (Get-UiFont -Px 10 -Weight "Regular"), $ub, [System.Drawing.RectangleF]::new($padX + 10, $entryY + [int]$entry.TitleH, $innerW - 20, [int]$entry.UrlH + 2))
                }
                finally { $tb2.Dispose(); $ub.Dispose() }
            }
        }
        $wrapFmt.Dispose()
    })
    $stack.Controls.Add($row)
    $script:ChatBubbleRows += $row
    Enable-UiWheelScroll -Root $row
    $script:ChatBubbleNextY = $y + [int]$model.BubbleH + $gap
}

function Update-ChatScrollLayout {
    $stack = $script:ChatStack
    $host2 = $script:ChatScrollHost
    if ($null -eq $stack -or $stack.IsDisposed -or $null -eq $host2 -or $host2.IsDisposed) { return }
    $totalH = [Math]::Max(20, [int]$script:ChatBubbleNextY)
    $stackW = 400
    if ($null -ne $script:ChatForm -and -not $script:ChatForm.IsDisposed) {
        $stackW = [Math]::Max(280, [int]$script:ChatForm.ClientSize.Width - 40)
    }
    $stack.Size = [System.Drawing.Size]::new($stackW, $totalH)
    try { $host2.AutoScrollMinSize = [System.Drawing.Size]::new(0, $totalH + 8) } catch { }
    try {
        $max = [Math]::Max(0, $totalH + 8 - $host2.ClientSize.Height)
        $host2.AutoScrollPosition = [System.Drawing.Point]::new(0, $max)
    }
    catch { }
}

function Clear-ChatBubbleView {
    $stack = $script:ChatStack
    if ($null -ne $stack -and -not $stack.IsDisposed) {
        foreach ($row in @($script:ChatBubbleRows)) { try { $row.Dispose() } catch { } }
        $stack.Controls.Clear()
    }
    $script:ChatBubbleRows = @()
    $script:ChatBubbleNextY = 10
}

function Add-ChatMirrorLine {
    param([string]$Speaker, [string]$Text, [string]$Foreign = "", [object[]]$Sources = @())
    $box = $script:ChatHistoryBox
    if ($null -eq $box -or $box.IsDisposed) { return }
    $isSelf = ($Speaker -eq (Get-PetText "ui.speakerSelf") -or $Speaker -eq "你")
    $color = if ($isSelf) { [System.Drawing.Color]::FromArgb(91, 138, 110) } else { [System.Drawing.Color]::FromArgb(199, 167, 107) }
    $box.SelectionColor = $color
    $box.SelectionFont = Get-UiFont -Px 13 -Weight "Bold"
    $box.AppendText("$Speaker`r`n")
    $box.SelectionColor = $script:UiPal.Ink
    $box.SelectionFont = Get-UiFont -Px 13 -Weight "Regular"
    $body = [string]$Text
    if (-not [string]::IsNullOrWhiteSpace($Foreign)) { $body = "$Foreign`r`n$Text" }
    $box.AppendText("$body`r`n")
    if ($null -ne $Sources -and @($Sources).Count -gt 0) {
        $box.SelectionColor = $script:UiPal.Muted
        $box.SelectionFont = Get-UiFont -Px 11 -Weight "Regular"
        $box.AppendText("参考来源：`r`n")
        $sourceIndex = 1
        foreach ($source in @($Sources | Select-Object -First 5)) {
            $sourceTitle = [string]$source.title
            $sourceUrl = [string]$source.url
            if ([string]::IsNullOrWhiteSpace($sourceUrl)) { continue }
            if ([string]::IsNullOrWhiteSpace($sourceTitle)) { $sourceTitle = $sourceUrl }
            $sourceTitle = ($sourceTitle -replace '\s+', ' ').Trim()
            if ($sourceTitle.Length -gt 72) { $sourceTitle = $sourceTitle.Substring(0, 72) + "…" }
            $box.AppendText("[$sourceIndex] $sourceTitle`r`n    $sourceUrl`r`n")
            $sourceIndex++
        }
    }
    $box.SelectionColor = $script:UiPal.Line
    $box.AppendText("────────────────────────────────`r`n`r`n")
}

function Append-ChatLine {
    param(
        [string]$Speaker,
        [string]$Text,
        [object[]]$Sources = @(),
        [string]$Foreign = ""
    )
    $role = "assistant"
    $selfName = Get-PetText "ui.speakerSelf"
    if ($Speaker -eq $selfName -or $Speaker -eq "你") { $role = "user" }
    elseif ($Speaker -eq "系统") { $role = "system" }

    Add-ChatMirrorLine -Speaker $Speaker -Text $Text -Foreign $Foreign -Sources $Sources

    if ($role -eq "system") {
        Add-ChatBubbleRow -Role "system" -Text $Text
    }
    elseif ($role -eq "user") {
        Add-ChatBubbleRow -Role "user" -Text $Text -TimeText ""
    }
    else {
        $timeText = ""
        if ($null -ne $script:ChatStack -and -not $script:ChatStack.IsDisposed) { $timeText = [DateTime]::Now.ToString("HH:mm") }
        Add-ChatBubbleRow -Role "assistant" -Text $Text -Foreign $Foreign -Sources $Sources -TimeText $timeText
    }
    Update-ChatScrollLayout
}

function Update-ChatVoiceButton {
    $button = $script:ChatVoiceButton
    if ($null -eq $button -or $button.IsDisposed) { return }
    $on = [bool]$script:VoiceEnabled
    $button.FillColor = $(if ($on) { $script:UiPal.Accent } else { $script:UiPal.Surface })
    $button.StrokeColor = $script:UiPal.Ink
    $button.Tag.On = $on
    try { $button.AccessibleName = "语音，当前：$(Get-OnOffWord $on)" } catch { }
    $button.Invalidate()
}

function Submit-UiChatInput {
    $box = $script:ChatInputBox
    if ($null -eq $box -or $box.IsDisposed) { return }
    $text = [string]$box.Text
    if ($null -ne $box.Tag -and $box.Tag.ShowingPlaceholder) { $text = "" }
    $text = $text.Trim()
    if ([string]::IsNullOrWhiteSpace($text)) { return }
    Clear-UiInput -Box $box
    Request-ChatSend -Text $text -Source "window"
}

function Rebuild-ChatBubbleView {
    Clear-ChatBubbleView
    if ($null -ne $script:ChatHistoryBox -and -not $script:ChatHistoryBox.IsDisposed) { $script:ChatHistoryBox.Clear() }
    $selfName = Get-PetText "ui.speakerSelf"
    foreach ($message in @($script:ChatHistory | Select-Object -Last 40)) {
        $role = [string]$message.role
        $content = [string]$message.content
        $timeText = Get-ChatBubbleTimeText -Timestamp $message.timestamp
        if ($role -eq "user") {
            Add-ChatBubbleRow -Role "user" -Text $content
            Add-ChatMirrorLine -Speaker $selfName -Text $content
        }
        else {
            $parts = Split-UiHistoryContent -Content $content
            Add-ChatBubbleRow -Role "assistant" -Text ([string]$parts.Chinese) -Foreign ([string]$parts.Foreign) -TimeText $timeText
            Add-ChatMirrorLine -Speaker $script:PetName -Text ([string]$parts.Chinese) -Foreign ([string]$parts.Foreign)
        }
    }
    Update-ChatScrollLayout
}

function Open-ChatWindow {
    Note-Interaction
    if ($null -ne $script:ChatForm -and -not $script:ChatForm.IsDisposed) {
        $script:ChatForm.Show()
        $script:ChatForm.BringToFront()
        if ($null -ne $script:ChatInputBox -and -not $script:ChatInputBox.IsDisposed) { [void]$script:ChatInputBox.Focus() }
        return
    }
    $surface = $script:UiPal.Surface
    $form = New-UiWindow -Width 440 -Height 720 -Radius 22 -TopMost $true -MinWidth 360 -MinHeight 520
    $form.Text = "与$($script:PetName)对话"
    $script:ChatForm = $form

    # ---------- 顶栏 ----------
    $header = [System.Windows.Forms.Panel]::new()
    $header.Location = [System.Drawing.Point]::new(0, 0)
    $header.Size = [System.Drawing.Size]::new(440, 58)
    $header.BackColor = $surface
    $header.Add_Paint({
        param($sender, $eventArgs)
        $pen = [System.Drawing.Pen]::new($script:UiPal.Line, 1)
        try { $eventArgs.Graphics.DrawLine($pen, 20, $sender.Height - 1, $sender.Width - 20, $sender.Height - 1) }
        finally { $pen.Dispose() }
    })
    $form.Controls.Add($header)

    $avatar = [DieqiUi.UiRoundPanel]::new()
    $avatar.Radius = 10
    $avatar.FillColor = $script:UiPal.Soft
    $avatar.StrokeColor = $script:UiPal.Ink
    $avatar.StrokeWidth = 2
    $avatar.BackColor = $surface
    $avatar.Location = [System.Drawing.Point]::new(18, 12)
    $avatar.Size = [System.Drawing.Size]::new(34, 34)
    $avatarImage = $null
    foreach ($candidate in @("assets\frames\smile\000.png", "assets\frames\idle\000.png")) {
        $imgPath = Join-Path $PSScriptRoot $candidate
        if (Test-Path -LiteralPath $imgPath) {
            try { $avatarImage = [System.Drawing.Image]::FromFile($imgPath); break } catch { }
        }
    }
    $avatar.Tag = $avatarImage
    $avatar.Add_Paint({
        param($sender, $eventArgs)
        $img = $sender.Tag
        if ($null -eq $img) { return }
        $g = $eventArgs.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $rect = [System.Drawing.RectangleF]::new(4, 4, $sender.Width - 8, $sender.Height - 8)
        $g.DrawImage($img, $rect)
    })
    $header.Controls.Add($avatar)

    $title = New-UiLabel -Text $script:PetName -Px 17 -Weight "Bold" -Back $surface
    $title.Location = [System.Drawing.Point]::new(60, 17)
    $header.Controls.Add($title)

    $voiceButton = [DieqiUi.UiRoundPanel]::new()
    $voiceButton.Radius = 10
    $voiceButton.FillColor = $script:UiPal.Accent
    $voiceButton.StrokeColor = $script:UiPal.Ink
    $voiceButton.StrokeWidth = 2
    $voiceButton.BackColor = $surface
    $voiceButton.Location = [System.Drawing.Point]::new(350, 12)
    $voiceButton.Size = [System.Drawing.Size]::new(34, 34)
    $voiceButton.Cursor = [System.Windows.Forms.Cursors]::Hand
    $voiceButton.Tag = [pscustomobject]@{ On = [bool]$script:VoiceEnabled }
    $voiceButton.Add_Paint({
        param($sender, $eventArgs)
        $on = [bool]$sender.Tag.On
        $g = $eventArgs.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $color = if ($on) { [System.Drawing.Color]::White } else { $script:UiPal.Ink }
        $cx = [single]($sender.Width / 2)
        $cy = [single]($sender.Height / 2)
        $brush = [System.Drawing.SolidBrush]::new($color)
        $pen = [System.Drawing.Pen]::new($color, 1.7)
        try {
            $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
            $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
            $pts = [System.Drawing.PointF[]]@(
                [System.Drawing.PointF]::new($cx - 8, $cy - 3),
                [System.Drawing.PointF]::new($cx - 4, $cy - 3),
                [System.Drawing.PointF]::new($cx + 1, $cy - 7),
                [System.Drawing.PointF]::new($cx + 1, $cy + 7),
                [System.Drawing.PointF]::new($cx - 4, $cy + 3),
                [System.Drawing.PointF]::new($cx - 8, $cy + 3)
            )
            $g.FillPolygon($brush, $pts)
            $g.DrawArc($pen, [single]($cx + 1), [single]($cy - 4), 8, 8, -55, 110)
            if ($on) { $g.DrawArc($pen, [single]($cx + 2), [single]($cy - 7), 13, 14, -50, 100) }
        }
        finally { $brush.Dispose(); $pen.Dispose() }
    })
    $voiceButton.Add_Click({
        param($sender, $eventArgs)
        Note-Interaction
        $newState = -not [bool]$script:VoiceEnabled
        $script:VoiceEnabled = $newState
        if ($newState) { try { Ensure-VoiceApi } catch { } }
        if ($null -ne $script:voiceToggleItem) {
            $script:voiceToggleItem.Checked = $newState
            $script:voiceToggleItem.Text = "声音：$(Get-OnOffWord $newState)"
        }
        Save-Settings
        Update-ChatVoiceButton
        Show-TransientSpeechBubble -Text $(if ($newState) { "声音已开启" } else { "声音已关闭" })
    })
    $header.Controls.Add($voiceButton)
    $script:ChatVoiceButton = $voiceButton
    Update-ChatVoiceButton

    $headerClose = New-UiCloseButton -X 398 -Y 14 -Size 26 -Back $surface
    $headerClose.Add_Click({ param($sender, $eventArgs) $script:ChatForm.Close() })
    $header.Controls.Add($headerClose)
    $headerClose.BringToFront()

    Enable-UiDrag -Control $header

    # ---------- 消息区 ----------
    $scrollHost2 = [System.Windows.Forms.Panel]::new()
    $scrollHost2.Location = [System.Drawing.Point]::new(0, 58)
    $scrollHost2.Size = [System.Drawing.Size]::new(440, 720 - 58 - 86)
    $scrollHost2.BackColor = $surface
    $scrollHost2.AutoScroll = $true
    $form.Controls.Add($scrollHost2)
    $form.Tag.ScrollHost = $scrollHost2
    $script:ChatScrollHost = $scrollHost2

    $stack = [System.Windows.Forms.Panel]::new()
    $stack.Location = [System.Drawing.Point]::new(20, 0)
    $stack.Size = [System.Drawing.Size]::new(400, 20)
    $stack.BackColor = $surface
    $scrollHost2.Controls.Add($stack)
    $script:ChatStack = $stack
    Enable-UiWheelScroll -Root $scrollHost2

    # ---------- 底部输入 ----------
    $inputResult = New-UiInput -Placeholder "输入想说的话，或「记住：…」" -X 20 -Y (720 - 16 - 46) -W 400 -H 46 -Radius 12 -Px 12.5 -Back $surface
    $inputResult.Container.Padding = [System.Windows.Forms.Padding]::new(14, 6, 70, 6)
    $form.Controls.Add($inputResult.Container)
    $inputBox = $inputResult.TextBox
    $sendButton = New-UiButton -Text "发送" -Kind Primary -X (400 - 8 - 54) -Y 7 -W 54 -H 32 -Radius 9 -Px 12.5 -Weight "Bold" -Back $surface
    $inputResult.Container.Controls.Add($sendButton)
    $chatInputHost = $inputResult.Container
    $chatInputHost.Add_Resize({
        param($sender, $eventArgs)
        if ($null -ne $script:ChatSendButton -and -not $script:ChatSendButton.IsDisposed) {
            $script:ChatSendButton.Location = [System.Drawing.Point]::new($sender.Width - 8 - 54, 7)
        }
    })
    $sendButton.BringToFront()
    $sendButton.Add_Click({ param($sender, $eventArgs) Submit-UiChatInput })
    $inputBox.Add_KeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
            $eventArgs.SuppressKeyPress = $true
            $eventArgs.Handled = $true
            Submit-UiChatInput
        }
    })
    $script:ChatInputBox = $inputBox
    $script:ChatSendButton = $sendButton
    $script:ChatHeader = $header
    $script:ChatTitle = $title
    $script:ChatHeaderClose = $headerClose
    $script:ChatInputContainer = $chatInputHost

    # 隐藏文字镜像（供测试/旧逻辑读取纯文本），界面只显示气泡。
    $mirror = [System.Windows.Forms.RichTextBox]::new()
    $mirror.Visible = $false
    $mirror.Size = [System.Drawing.Size]::new(10, 10)
    $mirror.Location = [System.Drawing.Point]::new(0, 0)
    $mirror.BackColor = $surface
    $mirror.ForeColor = $script:UiPal.Ink
    $form.Controls.Add($mirror)
    $script:ChatHistoryBox = $mirror

    $statusLabel = New-UiLabel -Text "" -Px 10.5 -Weight "Regular"
    $statusLabel.Visible = $false
    $script:ChatStatusLabel = $statusLabel

    # 窗口可拖动 / 可拉伸：头部、消息区、输入区随尺寸重排，气泡按新宽度重新排版。
    $relayoutChat = {
        param($sender, $eventArgs)
        if ($null -eq $script:ChatForm -or $script:ChatForm.IsDisposed) { return }
        $w = [int]$script:ChatForm.ClientSize.Width
        $h = [int]$script:ChatForm.ClientSize.Height
        if ($w -lt 200 -or $h -lt 200) { return }
        if ($null -ne $script:ChatHeader -and -not $script:ChatHeader.IsDisposed) {
            $script:ChatHeader.Width = $w
            if ($null -ne $script:ChatVoiceButton -and -not $script:ChatVoiceButton.IsDisposed) { $script:ChatVoiceButton.Left = $w - 90 }
            if ($null -ne $script:ChatHeaderClose -and -not $script:ChatHeaderClose.IsDisposed) { $script:ChatHeaderClose.Left = $w - 42 }
        }
        if ($null -ne $script:ChatScrollHost -and -not $script:ChatScrollHost.IsDisposed) {
            $script:ChatScrollHost.Location = [System.Drawing.Point]::new(0, 58)
            $script:ChatScrollHost.Size = [System.Drawing.Size]::new($w, [Math]::Max(80, $h - 58 - 86))
        }
        if ($null -ne $script:ChatInputContainer -and -not $script:ChatInputContainer.IsDisposed) {
            $script:ChatInputContainer.Location = [System.Drawing.Point]::new(20, $h - 16 - 46)
            $script:ChatInputContainer.Width = $w - 40
        }
        try { Rebuild-ChatBubbleView } catch { }
    }
    $form.Add_Resize($relayoutChat)

    $form.Add_FormClosing({
        param($sender, $eventArgs)
        if ($eventArgs.CloseReason -eq [System.Windows.Forms.CloseReason]::UserClosing) {
            $eventArgs.Cancel = $true
            $sender.Hide()
        }
    })

    Rebuild-ChatBubbleView
    $form.Show()
    if ($null -ne $inputBox -and -not $inputBox.IsDisposed) {
        [void]$inputBox.Focus()
        try {
            $clearSelect = [System.Action]{
                if ($null -ne $script:ChatInputBox -and -not $script:ChatInputBox.IsDisposed) {
                    $script:ChatInputBox.SelectionStart = $script:ChatInputBox.TextLength
                    $script:ChatInputBox.SelectionLength = 0
                }
            }
            $inputBox.BeginInvoke($clearSelect) | Out-Null
        }
        catch { }
    }
}
