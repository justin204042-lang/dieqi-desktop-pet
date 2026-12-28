# =====================================================================
# 蝶祈桌宠 · 新版悬浮层：S1 双语气泡 / 快捷输入条 / 倒计时常驻气泡 / 待办气泡
# 说明：覆盖 dieqi-pet.ps1 里的同名旧实现（旧版为深绿底）。
# 气泡/倒计时/待办气泡全部走逐像素分层窗口（DieqiUi.UiLayeredOverlay）：
#   整张带 alpha 的位图一次性提交给 DWM 合成 → 圆角与尖角真正抗锯齿、没有白边，
#   逐字刷新只替换位图，不重设 Region/不移动窗口 → 不再闪烁。
# =====================================================================

if ($null -eq $script:SpeechBubbleShowName) { $script:SpeechBubbleShowName = $true }
if ($null -eq $script:SpeechBubblePanel) { $script:SpeechBubblePanel = $null }

# ---------- 气泡几何：圆角矩形 + 底边偏右的尖角（一体闭合轮廓） ----------
function Get-UiBubblePath {
    param([single]$W, [single]$H, [single]$Radius = 16, [single]$TailHeight = 12)
    $bodyH = [single]($H - $TailHeight)
    if ($bodyH -lt 20) { $bodyH = [single]($H - 6) }
    $d = [single]([Math]::Min($Radius * 2, [Math]::Min($W - 4, $bodyH - 2)))
    if ($d -lt 4) { $d = 4 }
    $r = [single]($d / 2)
    $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddArc([single]0, [single]0, $d, $d, 180, 90)
    $path.AddArc([single]($W - $d), [single]0, $d, $d, 270, 90)
    $path.AddArc([single]($W - $d), [single]($bodyH - $d), $d, $d, 0, 90)
    $tailRightX = [single]([Math]::Max($r + 24, $W - 44))
    $tailLeftX = [single]([Math]::Max($r + 4, $W - 78))
    $apexX = [single]([Math]::Max($r + 10, $W - 34))
    if ($tailLeftX -lt $r + 2) { $tailLeftX = [single]($r + 2) }
    if ($tailRightX -lt $tailLeftX + 8) { $tailRightX = [single]($tailLeftX + 8) }
    if ($tailRightX -gt $W - $r - 2) { $tailRightX = [single]($W - $r - 2) }
    if ($apexX -gt $tailRightX + 8) { $apexX = [single]($tailRightX + 8) }
    $path.AddLine([single]($W - $r), $bodyH, $tailRightX, $bodyH)
    $path.AddLine($tailRightX, $bodyH, $apexX, $H)
    $path.AddLine($apexX, $H, $tailLeftX, $bodyH)
    $path.AddLine($tailLeftX, $bodyH, $r, $bodyH)
    $path.AddArc([single]0, [single]($bodyH - $d), $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Get-UiBubbleParts {
    param([string]$Text)
    $parts = @{ Name = ""; Foreign = ""; Chinese = ""; Thinking = $false }
    if ([string]::IsNullOrWhiteSpace($Text) -or $Text -eq "..." -or $Text -eq "…") {
        $parts.Thinking = $true
        return $parts
    }
    if ($Text.StartsWith("原文`r`n")) {
        $rest = $Text.Substring(4)
        $marker = "`r`n`r`n中文`r`n"
        $idx = $rest.IndexOf($marker)
        if ($idx -ge 0) {
            $parts.Foreign = $rest.Substring(0, $idx)
            $parts.Chinese = $rest.Substring($idx + $marker.Length)
        }
        else {
            $parts.Foreign = $rest
        }
    }
    else {
        $parts.Chinese = $Text
    }
    return $parts
}

function Get-UiBubbleModel {
    param([string]$Text, [bool]$ShowName = $true)
    $scale = Get-OverlayScale
    $fs = [Math]::Max(0.9, [Math]::Min(1.25, [double]$scale))
    $parts = Get-UiBubbleParts -Text $Text
    $nameFont = Get-UiFont -Px (11 * $fs) -Weight "Bold"
    $foreignFont = Get-UiFont -Px (14 * $fs) -Weight "Medium"
    $chineseFont = Get-UiFont -Px (13 * $fs) -Weight "Regular"
    $padX = [int](16 * $fs)
    $padTop = [int](12 * $fs)
    $padBottom = [int](14 * $fs)
    $tail = 12
    $maxTextW = [int](286 * $fs)
    $nameH = 0
    $nameW = 0
    if ($ShowName) {
        $nameH = 18
        $nameW = Measure-UiTextWidth -Text ([string]$script:PetName) -Font $nameFont
    }
    $foreign = [string]$parts.Foreign
    $chinese = [string]$parts.Chinese
    $thinking = [bool]$parts.Thinking
    $foreignH = 0
    $chineseH = 0
    $contentW = 0
    $dotsH = 0
    if ($thinking) {
        # 三个圆点：固定占位 34px 宽、16px 行高（之前漏算了这一行的高度，导致省略号掉出气泡）。
        $dotsH = 16
        $contentW = 34
    }
    else {
        if (-not [string]::IsNullOrWhiteSpace($foreign)) {
            $single = Measure-UiTextWidth -Text ($foreign -replace '\s+', ' ') -Font $foreignFont
            $contentW = [Math]::Max($contentW, [Math]::Min($maxTextW, $single))
            if ($single -gt $maxTextW) {
                $contentW = $maxTextW
                $foreignH = Measure-UiTextHeight -Text $foreign -Font $foreignFont -Width $maxTextW
            }
            else {
                $foreignH = Measure-UiTextHeight -Text $foreign -Font $foreignFont -Width ([Math]::Max(40, $single))
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($chinese)) {
            $singleZh = Measure-UiTextWidth -Text ($chinese -replace '\s+', ' ') -Font $chineseFont
            $contentW = [Math]::Max($contentW, [Math]::Min($maxTextW, $singleZh))
            if ($singleZh -gt $maxTextW) {
                $contentW = $maxTextW
                $chineseH = Measure-UiTextHeight -Text $chinese -Font $chineseFont -Width $maxTextW
            }
            else {
                $chineseH = Measure-UiTextHeight -Text $chinese -Font $chineseFont -Width ([Math]::Max(40, $singleZh))
            }
        }
    }
    $contentW = [Math]::Max($contentW, $nameW)
    $textW = [Math]::Max(60, $contentW)
    $W = [int]($textW + 2 * $padX + 4)
    $gapName = 3
    $gapLines = 4
    $contentH = 0
    if ($nameH -gt 0) { $contentH += $nameH }
    if ($thinking) {
        if ($contentH -gt 0) { $contentH += $gapName }
        $contentH += $dotsH
    }
    else {
        if ($foreignH -gt 0) {
            if ($contentH -gt 0) { $contentH += $gapName }
            $contentH += $foreignH
        }
        if ($chineseH -gt 0) {
            if ($contentH -gt 0) { $contentH += $gapLines }
            $contentH += $chineseH
        }
    }
    $H = [int]($padTop + $contentH + $padBottom + $tail)
    return [pscustomobject]@{
        Width = [Math]::Max(132, $W)
        Height = [Math]::Max([int](58 * $scale), $H)
        Parts = $parts
        ShowName = $ShowName
        Scale = $scale
        FontScale = $fs
        PadX = $padX
        PadTop = $padTop
        PadBottom = $padBottom
        TailHeight = $tail
        NameH = $nameH
        GapName = $gapName
        GapLines = $gapLines
        ForeignH = $foreignH
        ChineseH = $chineseH
        DotsH = $dotsH
        Thinking = $thinking
    }
}

function Measure-SpeechBubble {
    param([string]$Text)
    $model = Get-UiBubbleModel -Text $Text -ShowName ([bool]$script:SpeechBubbleShowName)
    return [System.Drawing.Size]::new([int]$model.Width, [int]$model.Height)
}

# ---------- 气泡绘制：整张 ARGB 位图交给分层窗口 ----------
function Get-SpeechBubbleIsThinking {
    $phase = [string]$script:SpeechBubblePhase
    $full = [string]$script:SpeechBubbleFullText
    if ($phase -eq "waiting" -or [string]::IsNullOrWhiteSpace($full) -or $full -eq "..." -or $full -eq "…") { return $true }
    return $false
}

function Get-SpeechBubbleRenderText {
    $full = [string]$script:SpeechBubbleFullText
    if (Get-SpeechBubbleIsThinking) { return "..." }
    return $full
}

function Render-SpeechBubble {
    $form = $script:SpeechBubbleForm
    if ($null -eq $form -or $form.IsDisposed) { return }
    $thinking = Get-SpeechBubbleIsThinking
    $renderText = Get-SpeechBubbleRenderText
    $showName = [bool]$script:SpeechBubbleShowName
    $model = Get-UiBubbleModel -Text $renderText -ShowName $showName
    $w = [int]$model.Width
    $h = [int]$model.Height
    $bmp = [System.Drawing.Bitmap]::new($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $fs = [double]$model.FontScale
        # 轮廓内缩 1px，保证 2px 描边完整落在位图内
        $g.TranslateTransform(1, 1)
        $path = Get-UiBubblePath -W ([single]($w - 2)) -H ([single]($h - 2)) -Radius 16 -TailHeight 12
        $fill = [System.Drawing.SolidBrush]::new($script:UiPal.Surface)
        $stroke = [System.Drawing.Pen]::new($script:UiPal.Ink, 2)
        try {
            $stroke.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            $g.FillPath($fill, $path)
            $g.DrawPath($stroke, $path)
        }
        finally { $fill.Dispose(); $stroke.Dispose(); $path.Dispose() }
        $g.ResetTransform()

        $padX = [single]$model.PadX
        $y = [single]$model.PadTop
        $innerW = [single]($w - 2 * [int]$model.PadX)
        $fmt = [System.Drawing.StringFormat]::new()
        $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
        $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
        try {
            if ($showName) {
                $nameBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Accent)
                try {
                    $g.DrawString([string]$script:PetName, (Get-UiFont -Px (11 * $fs) -Weight "Bold"), $nameBrush, [System.Drawing.RectangleF]::new($padX, $y, $innerW, 20), $fmt)
                }
                finally { $nameBrush.Dispose() }
                $y += [single]($model.NameH + $model.GapName)
            }
            if ($thinking) {
                # 三个小圆点（落在圆点行高内），不会溢出气泡
                $dotD = [single](5 * $fs)
                $dotGap = [single](4.5 * $fs)
                $dotBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
                try {
                    for ($i = 0; $i -lt 3; $i++) {
                        $dx = $padX + 2 + $i * ($dotD + $dotGap)
                        $dy = $y + ([single]$model.DotsH - $dotD) / 2
                        $g.FillEllipse($dotBrush, $dx, $dy, $dotD, $dotD)
                    }
                }
                finally { $dotBrush.Dispose() }
                $form.SetSurface($bmp)
                return
            }
            $revealed = [string]$script:SpeechBubbleRevealedText
            $parts = Get-UiBubbleParts -Text $revealed
            $foreign = [string]$parts.Foreign
            $chinese = [string]$parts.Chinese
            $wrapFmt = [System.Drawing.StringFormat]::new()
            $wrapFmt.FormatFlags = [System.Drawing.StringFormatFlags]::LineLimit
            $wrapFmt.Trimming = [System.Drawing.StringTrimming]::None
            try {
                if (-not [string]::IsNullOrWhiteSpace($foreign)) {
                    $ffont = Get-UiFont -Px (14 * $fs) -Weight "Medium"
                    $fh = Measure-UiTextHeight -Text $foreign -Font $ffont -Width ([int]$innerW)
                    $fb = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
                    try { $g.DrawString($foreign, $ffont, $fb, [System.Drawing.RectangleF]::new($padX, $y, $innerW, $fh + 4), $wrapFmt) }
                    finally { $fb.Dispose() }
                    $y += $fh + 4
                }
                if (-not [string]::IsNullOrWhiteSpace($chinese)) {
                    $cfont = Get-UiFont -Px (13 * $fs) -Weight "Regular"
                    $ch = Measure-UiTextHeight -Text $chinese -Font $cfont -Width ([int]$innerW)
                    $zhColor = if (-not [string]::IsNullOrWhiteSpace($foreign)) { $script:UiPal.Muted } else { $script:UiPal.Ink }
                    $cb = [System.Drawing.SolidBrush]::new($zhColor)
                    try { $g.DrawString($chinese, $cfont, $cb, [System.Drawing.RectangleF]::new($padX, $y, $innerW, $ch + 4), $wrapFmt) }
                    finally { $cb.Dispose() }
                }
            }
            finally { $wrapFmt.Dispose() }
        }
        finally { $fmt.Dispose() }
        $form.SetSurface($bmp)
    }
    finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

function Ensure-SpeechBubbleForm {
    if ($null -ne $script:SpeechBubbleForm -and -not $script:SpeechBubbleForm.IsDisposed) { return }
    $form = [DieqiUi.UiLayeredOverlay]::new()
    $form.ShowInTaskbar = $false
    $form.TopMost = $true
    # 兼容旧代码/测试读取的占位 Label（不加入窗体，因为分层窗口不支持子控件）
    $label = New-UiLabel -Text "..." -Px 12 -Weight "Regular"
    $label.Visible = $false
    $script:SpeechBubbleForm = $form
    $script:SpeechBubblePanel = $null
    $script:SpeechBubbleMessageLabel = $label
}

function Set-SpeechBubbleSize {
    param([string]$MeasurementText)
    if ($null -eq $script:SpeechBubbleForm -or $script:SpeechBubbleForm.IsDisposed) { return }
    Render-SpeechBubble
    Update-OverlayPositions
}

function Show-SpeechBubbleThinking {
    param([string]$Kind = "chat")
    $script:ActiveBubbleKind = $Kind
    Hide-TodoBubble
    Ensure-SpeechBubbleForm

    $script:SpeechBubbleRevealTimer.Stop()
    $script:SpeechBubbleHideTimer.Stop()
    $script:SpeechPlaybackTimer.Stop()
    $script:SpeechBubblePhase = "waiting"
    $script:SpeechBubbleFullText = ""
    $script:SpeechBubbleRevealedText = ""
    if ($null -ne $script:SpeechBubbleMessageLabel) { $script:SpeechBubbleMessageLabel.Text = "..." }
    Render-SpeechBubble
    Update-OverlayPositions
    $script:SpeechBubbleForm.Show()
    $script:SpeechBubbleForm.BringToFront()
    Update-OverlayPositions
}

function Set-SpeechBubbleMessage {
    param([string]$Text)
    if ($null -ne $script:SpeechBubbleMessageLabel) { $script:SpeechBubbleMessageLabel.Text = $Text }
    Render-SpeechBubble
}

function Hide-SpeechBubble {
    $script:SpeechBubbleRevealTimer.Stop()
    $script:SpeechBubbleHideTimer.Stop()
    $script:SpeechPlaybackTimer.Stop()
    $script:ActiveBubbleKind = ""
    $script:SpeechBubbleFullText = ""
    $script:SpeechBubbleRevealedText = ""
    if ($null -ne $script:SpeechBubbleForm -and -not $script:SpeechBubbleForm.IsDisposed) {
        $script:SpeechBubbleForm.Hide()
    }
}

function Start-SpeechReveal {
    param(
        [string]$English,
        [string]$Chinese,
        [int]$DurationMilliseconds = 0,
        [string]$Kind = "chat",
        [switch]$ChineseOnly
    )

    $script:SpeechPlaybackTimer.Stop()
    $script:SpeechBubbleHideTimer.Stop()
    $script:SpeechPlaybackCompleted = $false
    $script:SpeechBubbleShowName = $true
    Show-SpeechBubbleThinking -Kind $Kind
    $script:SpeechBubbleChineseTokens = @(
        $Chinese.ToCharArray() | ForEach-Object { [string]$_ }
    )
    if ($ChineseOnly) {
        $script:SpeechBubbleEnglishTokens = @()
        $script:SpeechBubbleEnglishIndex = 0
        $script:SpeechBubbleChineseIndex = 0
        $script:SpeechBubblePhase = "chineseOnly"
        $script:SpeechBubbleRevealedText = ""
        $script:SpeechBubbleFullText = $Chinese
        Set-SpeechBubbleSize -MeasurementText $script:SpeechBubbleFullText
        Set-SpeechBubbleMessage -Text $script:SpeechBubbleRevealedText
    }
    else {
        $script:SpeechBubbleEnglishTokens = @(
            [regex]::Matches($English, '\S+\s*') | ForEach-Object { $_.Value }
        )
        $script:SpeechBubbleEnglishIndex = 0
        $script:SpeechBubbleChineseIndex = 0
        $script:SpeechBubblePhase = "english"
        $script:SpeechBubbleRevealedText = "原文`r`n"
        $script:SpeechBubbleFullText = "原文`r`n$English`r`n`r`n中文`r`n$Chinese"
        Set-SpeechBubbleSize -MeasurementText $script:SpeechBubbleFullText
        Set-SpeechBubbleMessage -Text $script:SpeechBubbleRevealedText
    }
    $tokenCount = $script:SpeechBubbleEnglishTokens.Count + $script:SpeechBubbleChineseTokens.Count
    if ($tokenCount -eq 0) {
        Complete-SpeechBubbleReveal
        Invoke-PendingSpeechAction
        return
    }
    $script:SpeechBubbleRevealTimer.Interval = if ($DurationMilliseconds -gt 0) {
        [Math]::Max(45, [Math]::Min(500, [int][Math]::Floor($DurationMilliseconds / $tokenCount)))
    }
    else {
        120
    }
    if ($DurationMilliseconds -gt 0) {
        $script:SpeechPlaybackTimer.Interval = [Math]::Max(300, $DurationMilliseconds)
        $script:SpeechPlaybackTimer.Start()
    }
    $script:SpeechBubbleRevealTimer.Start()
    Invoke-PendingSpeechAction
}

function Show-TransientSpeechBubble {
    param([string]$Text)
    $script:SpeechBubbleShowName = $false
    $script:SpeechBubbleRevealedText = ""
    Show-SpeechBubbleThinking
    $script:SpeechBubbleFullText = $Text
    $script:SpeechBubbleRevealedText = $Text
    $script:SpeechBubblePhase = "complete"
    Set-SpeechBubbleSize -MeasurementText $Text
    Set-SpeechBubbleMessage -Text $Text
    $script:SpeechBubbleHideTimer.Stop()
    $script:SpeechBubbleHideTimer.Start()
}

# ================= 倒计时常驻气泡（分层窗口 · 抗锯齿圆角） =================
function Render-CountdownBubble {
    $form = $script:CountdownBubbleForm
    if ($null -eq $form -or $form.IsDisposed) { return }
    $name = "..."
    if ($null -ne $script:CountdownBubbleNameLabel) { $name = [string]$script:CountdownBubbleNameLabel.Text }
    if ([string]::IsNullOrWhiteSpace($name)) { $name = "倒计时" }
    $time = "25:00"
    if ($null -ne $script:CountdownBubbleTimeLabel) { $time = [string]$script:CountdownBubbleTimeLabel.Text }
    $w = 168; $h = 68
    $bmp = [System.Drawing.Bitmap]::new($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $g.TranslateTransform(1, 1)
        $path = Get-UiRoundPath -X 0 -Y 0 -W ($w - 2) -H ($h - 2) -Radius 16
        $fill = [System.Drawing.SolidBrush]::new($script:UiPal.Surface)
        $pen = [System.Drawing.Pen]::new($script:UiPal.Ink, 2)
        try {
            $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            $g.FillPath($fill, $path)
            $g.DrawPath($pen, $path)
        }
        finally { $fill.Dispose(); $pen.Dispose(); $path.Dispose() }
        $g.ResetTransform()
        $fmt = [System.Drawing.StringFormat]::new()
        $fmt.Alignment = [System.Drawing.StringAlignment]::Center
        $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
        $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
        $nameBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Muted)
        $timeBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Accent)
        try {
            $g.DrawString($name, (Get-UiFont -Px 10 -Weight "Medium"), $nameBrush, [System.Drawing.RectangleF]::new(0, 9, $w, 18), $fmt)
            $g.DrawString($time, (Get-UiFont -Px 22 -Weight "Bold"), $timeBrush, [System.Drawing.RectangleF]::new(0, 27, $w, 32), $fmt)
        }
        finally { $nameBrush.Dispose(); $timeBrush.Dispose(); $fmt.Dispose() }
        $form.SetSurface($bmp)
    }
    finally { $g.Dispose(); $bmp.Dispose() }
}

function Show-CountdownBubble {
    if ($null -eq $script:CountdownBubbleForm -or $script:CountdownBubbleForm.IsDisposed) {
        $form = [DieqiUi.UiLayeredOverlay]::new()
        $nameLabel = [System.Windows.Forms.Label]::new()
        $nameLabel.Text = "倒计时"
        $timeLabel = [System.Windows.Forms.Label]::new()
        $timeLabel.Text = "25:00"
        $script:CountdownBubbleForm = $form
        $script:CountdownBubbleNameLabel = $nameLabel
        $script:CountdownBubbleTimeLabel = $timeLabel

        $timer = [System.Windows.Forms.Timer]::new()
        $timer.Interval = 500
        $timer.Add_Tick({ Update-CountdownBubble })
        $script:CountdownBubbleTimer = $timer
    }

    if (-not [string]::IsNullOrWhiteSpace($script:CountdownLabel)) {
        $script:CountdownBubbleNameLabel.Text = $script:CountdownLabel
    }
    else {
        $script:CountdownBubbleNameLabel.Text = "倒计时"
    }
    Update-CountdownBubble
    $script:CountdownBubbleTimer.Start()
    $script:CountdownBubbleForm.Show()
    $script:CountdownBubbleForm.BringToFront()
    Update-OverlayPositions
}

function Update-CountdownBubble {
    if ($null -eq $script:CountdownBubbleForm -or $script:CountdownBubbleForm.IsDisposed) { return }
    if ($null -eq $script:CountdownEndsAt) { Hide-CountdownBubble; return }
    $remaining = $script:CountdownEndsAt - [DateTime]::Now
    if ($remaining.TotalSeconds -le 0) {
        $script:CountdownBubbleTimeLabel.Text = "00:00"
        Hide-CountdownBubble
        return
    }
    $whole = [int][Math]::Floor([Math]::Max(0.0, $remaining.TotalSeconds))
    $script:CountdownBubbleTimeLabel.Text = [string]::Format("{0:00}:{1:00}", [Math]::Floor($whole / 60), ($whole % 60))
    Render-CountdownBubble
    Update-OverlayPositions
}

function Hide-CountdownBubble {
    if ($null -ne $script:CountdownBubbleTimer) { $script:CountdownBubbleTimer.Stop() }
    if ($null -ne $script:CountdownBubbleForm -and -not $script:CountdownBubbleForm.IsDisposed) {
        $script:CountdownBubbleForm.Hide()
    }
}

# ================= 待办气泡（分层窗口 · 抗锯齿圆角） =================
function Render-TodoBubble {
    $form = $script:TodoBubbleForm
    if ($null -eq $form -or $form.IsDisposed) { return }
    $pending = @($script:Todos | Where-Object { -not [bool]$_.done })
    if ($pending.Count -eq 0) { return }
    $scale = Get-OverlayScale
    $w = [int][Math]::Round(300 * $scale)
    $itemsText = (@($pending | ForEach-Object { "· $($_.text)" }) -join "`n")
    $itemsFont = Get-UiFont -Px 11.5 -Weight "Regular"
    $titleFont = Get-UiFont -Px 12 -Weight "Bold"
    $innerW = [single]($w - 30)
    $measured = [DieqiUi.UiText]::Measure($itemsText, $itemsFont, $innerW)
    $itemsH = [int][Math]::Ceiling([double]$measured.Height) + 2
    $titleH = 18
    $h = [int][Math]::Max([int][Math]::Round(54 * $scale), (11 + $titleH + 4 + $itemsH + 12 + 2))
    $bmp = [System.Drawing.Bitmap]::new($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $g.TranslateTransform(1, 1)
        $path = Get-UiRoundPath -X 0 -Y 0 -W ($w - 2) -H ($h - 2) -Radius 16
        $fill = [System.Drawing.SolidBrush]::new($script:UiPal.Surface)
        $pen = [System.Drawing.Pen]::new($script:UiPal.Ink, 2)
        try {
            $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            $g.FillPath($fill, $path)
            $g.DrawPath($pen, $path)
        }
        finally { $fill.Dispose(); $pen.Dispose(); $path.Dispose() }
        $g.ResetTransform()
        $fmt = [System.Drawing.StringFormat]::new()
        $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::LineLimit
        $fmt.Trimming = [System.Drawing.StringTrimming]::None
        $titleBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Accent)
        $textBrush = [System.Drawing.SolidBrush]::new($script:UiPal.Ink)
        try {
            $g.DrawString("待办", $titleFont, $titleBrush, [System.Drawing.RectangleF]::new(15, 10, $innerW, 20))
            $g.DrawString($itemsText, $itemsFont, $textBrush, [System.Drawing.RectangleF]::new(15, 32, $innerW, $itemsH + 4), $fmt)
        }
        finally { $titleBrush.Dispose(); $textBrush.Dispose(); $fmt.Dispose() }
        $form.SetSurface($bmp)
    }
    finally { $g.Dispose(); $bmp.Dispose() }
}

function Show-TodoBubble {
    if ($null -ne $script:SpeechBubbleForm -and -not $script:SpeechBubbleForm.IsDisposed -and $script:SpeechBubbleForm.Visible) { return }
    $pending = @($script:Todos | Where-Object { -not [bool]$_.done })
    if ($pending.Count -eq 0) { return }
    if ($null -eq $script:TodoBubbleForm -or $script:TodoBubbleForm.IsDisposed) {
        $form = [DieqiUi.UiLayeredOverlay]::new()
        $label = [System.Windows.Forms.Label]::new()
        $script:TodoBubbleForm = $form
        $script:TodoBubbleLabel = $label
    }
    $lines = @("待办")
    foreach ($item in $pending) { $lines += "· $($item.text)" }
    $script:TodoBubbleLabel.Text = $lines -join "`r`n"
    Render-TodoBubble
    Update-OverlayPositions
    $script:TodoBubbleForm.Show()
    $script:TodoBubbleForm.BringToFront()
    Update-OverlayPositions
}

function Hide-TodoBubble {
    if ($null -ne $script:TodoBubbleForm -and -not $script:TodoBubbleForm.IsDisposed) {
        $script:TodoBubbleForm.Hide()
    }
}

# ================= 悬停快捷输入条（DWM 圆角无白边） =================
function Resize-QuickInputForPet {
    if ($null -eq $script:QuickInputForm -or $script:QuickInputForm.IsDisposed) { return }
    $scale = Get-OverlayScale
    $width = [int][Math]::Round(310 * $scale)
    $height = [int][Math]::Round(46 * $scale)
    $script:QuickInputForm.ClientSize = [System.Drawing.Size]::new($width, $height)
    $hostPanel = $script:QuickInputForm.Controls[0]
    $hostPanel.Location = [System.Drawing.Point]::new(0, 0)
    $hostPanel.Size = [System.Drawing.Size]::new($width, $height)
    $hostPanel.PerformLayout()
}

function Show-QuickInput {
    if (-not $script:QuickInputVisible) { $script:QuickInputPinned = $false }
    if ($null -eq $script:QuickInputForm -or $script:QuickInputForm.IsDisposed) {
        $surface = $script:UiPal.Surface
        $form = [PetOverlayForm]::new()
        $form.BackColor = $surface
        $form.ClientSize = [System.Drawing.Size]::new(310, 46)

        # 普通宿主面板（窗口圆角/墨色边由 DWM 抗锯齿绘制，不再自绘圆角、不再用 Region 裁剪）
        $hostPanel = [System.Windows.Forms.Panel]::new()
        $hostPanel.Dock = [System.Windows.Forms.DockStyle]::Fill
        $hostPanel.BackColor = $surface

        $box = [System.Windows.Forms.TextBox]::new()
        $box.BorderStyle = [System.Windows.Forms.BorderStyle]::None
        $box.BackColor = $surface
        $box.ForeColor = $script:UiPal.Ink
        $box.Font = Get-UiFont -Px 12.5 -Weight "Regular"
        $box.AutoSize = $false
        $placeholderText = "和$($script:PetName)说点什么…"
        $box.Tag = [pscustomobject]@{ Placeholder = $placeholderText; ShowingPlaceholder = $true }
        $box.Text = $placeholderText
        $box.ForeColor = [System.Drawing.Color]::FromArgb(160, 148, 143)
        $box.Add_MouseDown({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and $sender.Tag.ShowingPlaceholder) {
                $sender.Text = ""
                $sender.ForeColor = $script:UiPal.Ink
                $sender.Tag.ShowingPlaceholder = $false
            }
        })
        $box.Add_KeyDown({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and $sender.Tag.ShowingPlaceholder -and
                $eventArgs.KeyCode -notin @(
                    [System.Windows.Forms.Keys]::ShiftKey,
                    [System.Windows.Forms.Keys]::ControlKey,
                    [System.Windows.Forms.Keys]::Menu,
                    [System.Windows.Forms.Keys]::Enter,
                    [System.Windows.Forms.Keys]::Escape
                )) {
                $sender.Text = ""
                $sender.ForeColor = $script:UiPal.Ink
                $sender.Tag.ShowingPlaceholder = $false
            }
        })
        $box.Add_Leave({
            param($sender, $eventArgs)
            if ($null -ne $sender.Tag -and [string]::IsNullOrWhiteSpace($sender.Text)) {
                $sender.Tag.ShowingPlaceholder = $true
                $sender.Text = [string]$sender.Tag.Placeholder
                $sender.ForeColor = [System.Drawing.Color]::FromArgb(160, 148, 143)
            }
        })

        $sendButton = [DieqiUi.UiButton]::new()
        $sendButton.Text = "→"
        $sendButton.Kind = [DieqiUi.UiButtonKind]::Primary
        $sendButton.Font = Get-UiFont -Px 13.5 -Weight "Bold"
        $sendButton.Size = [System.Drawing.Size]::new(30, 30)
        $sendButton.Radius = 15
        $sendButton.Add_Click({
            param($sender, $eventArgs)
            $box = $script:QuickInputBox
            if ($null -eq $box -or $box.IsDisposed) { return }
            $text = Get-TextInputValue $box
            if ([string]::IsNullOrWhiteSpace($text)) { return }
            Clear-UiInput -Box $box
            Request-ChatSend -Text $text -Source "quick"
        })

        $hostPanel.Controls.Add($box)
        $hostPanel.Controls.Add($sendButton)
        $hostPanel.Tag = @{ Box = $box; Send = $sendButton }
        $hostPanel.Add_Resize({
            param($sender, $eventArgs)
            $m = $sender.Tag
            if ($null -eq $m) { return }
            $w = $sender.Width
            $h = $sender.Height
            $size = [Math]::Max(22, [Math]::Min(34, $h - 12))
            $m.Send.Size = [System.Drawing.Size]::new($size, $size)
            $m.Send.Radius = [int]($size / 2)
            $m.Send.Location = [System.Drawing.Point]::new($w - 8 - $size, [int](($h - $size) / 2))
            $m.Box.Location = [System.Drawing.Point]::new(15, [int](($h - 22) / 2))
            $m.Box.Size = [System.Drawing.Size]::new([Math]::Max(40, $w - 15 - $size - 18), 22)
        })

        $form.Controls.Add($hostPanel)
        # 系统 DWM 圆角 + 墨色 1px 描边（抗锯齿）；输入条不可缩放。
        Enable-UiDwmChrome -Form $form -Resizable $false
        $form.Add_MouseEnter({
            $script:QuickInputHideTimer.Stop()
            Note-Interaction
        })
        $form.Add_MouseLeave({
            if (-not $script:QuickInputPinned) { $script:QuickInputHideTimer.Start() }
        })
        $form.Add_Deactivate({
            if (-not $script:QuickInputForm.Bounds.Contains([System.Windows.Forms.Cursor]::Position)) {
                $script:QuickInputPinned = $false
                $script:QuickInputHideTimer.Stop()
                $script:QuickInputHideTimer.Start()
            }
        })
        $form.Add_MouseDown({
            $script:QuickInputPinned = $true
            $script:QuickInputHideTimer.Stop()
        })
        $box.Add_MouseDown({
            $script:QuickInputPinned = $true
            $script:QuickInputHideTimer.Stop()
        })
        $box.Add_KeyDown({
            param($sender, $eventArgs)
            if ($eventArgs.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
                $eventArgs.SuppressKeyPress = $true
                $eventArgs.Handled = $true
                $text = Get-TextInputValue $sender
                if ([string]::IsNullOrWhiteSpace($text)) { return }
                Clear-UiInput -Box $sender
                Request-ChatSend -Text $text -Source "quick"
            }
        })
        $hostPanel.Add_MouseEnter({
            $script:QuickInputHideTimer.Stop()
            Note-Interaction
        })
        $hostPanel.Add_MouseLeave({
            if (-not $script:QuickInputPinned) { $script:QuickInputHideTimer.Start() }
        })

        $script:QuickInputForm = $form
        $script:QuickInputBox = $box
        Resize-QuickInputForPet
    }

    $script:QuickInputVisible = $true
    Update-OverlayPositions
    $script:QuickInputForm.Show()
    $script:QuickInputForm.BringToFront()
    if (-not $script:QuickInputPinned) {
        $script:QuickInputForm.ActiveControl = $null
    }
}

function Get-PetTextOr {
    param([string]$Value, [string]$Fallback)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $Fallback }
    return $Value
}

function Hide-QuickInput {
    if ($null -eq $script:QuickInputForm -or $script:QuickInputForm.IsDisposed) {
        $script:QuickInputVisible = $false
        return
    }
    $script:QuickInputVisible = $false
    $script:QuickInputPinned = $false
    $script:QuickInputForm.Hide()
}
