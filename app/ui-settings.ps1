# =====================================================================
# 蝶祈桌宠 · 新版：S6 偏好设置（560×1220，小屏可滚动） + S1 精简右键菜单
# =====================================================================

function New-PaperMenuItem {
    param([string]$Text, [scriptblock]$OnClick = $null)
    $item = [System.Windows.Forms.ToolStripMenuItem]::new($Text)
    $item.Font = Get-UiFont -Px 12.5 -Weight "Regular"
    $item.ForeColor = $script:UiPal.Ink
    $item.Padding = [System.Windows.Forms.Padding]::new(6, 5, 16, 5)
    if ($null -ne $OnClick) { $item.Add_Click($OnClick) }
    return $item
}

function Initialize-DieqiContextMenu {
    $surface = $script:UiPal.Surface
    $ink = $script:UiPal.Ink

    # ---- 隐藏的旧菜单项（不加入右键菜单；保留变量供设置读写 / 旧代码与测试同步状态）----
    $script:walkItem = New-MenuItem -Text "立即散步" -OnClick {
        Note-Interaction
        if ($script:IsWalking) { Stop-Walking } else { Start-Walking }
    }
    $script:autoWalkItem = New-MenuItem -Text "空闲时自动散步" -Checkable $true -Checked $true -OnClick {
        $script:AutoWalkEnabled = $script:autoWalkItem.Checked
        Note-Interaction
        Save-Settings
        Show-TransientSpeechBubble -Text $(if ($script:AutoWalkEnabled) { "散步已开启，空闲时我会四处走走" } else { "散步已关闭，我会安静待着" })
    }
    $script:idleSpeechItem = New-MenuItem -Text "空闲时主动说话" -Checkable $true -Checked $false -OnClick {
        $script:IdleSpeechEnabled = $script:idleSpeechItem.Checked
        Note-Interaction
        Save-Settings
        if (-not $script:IdleSpeechEnabled) { $script:ScreenAwarenessStableIdleTriggered = $false }
        if ($script:ScreenAwarenessTimer -and -not $script:ScreenAwarenessTimer.Enabled) {
            if ($script:ScreenAwarenessEnabled -or $script:IdleSpeechEnabled) {
                Restart-ScreenAwarenessFromSettings -ResetSchedule $true
            }
        }
    }
    $script:screenAwareItem = New-MenuItem -Text "识屏主动聊天" -Checkable $true -Checked $false -OnClick {
        $script:ScreenAwarenessEnabled = $script:screenAwareItem.Checked
        Note-Interaction
        Save-Settings
        Restart-ScreenAwarenessFromSettings -ResetSchedule $true
    }
    $script:webSearchItem = New-MenuItem -Text "联网搜索" -Checkable $true -Checked $true -OnClick {
        $script:WebSearchEnabled = $script:webSearchItem.Checked
        Note-Interaction
        Save-Settings
    }
    $script:idleActionItem = New-MenuItem -Text "空闲时随机播放动作" -Checkable $true -Checked $true -OnClick {
        $script:IdleActionRandomEnabled = $script:idleActionItem.Checked
        Note-Interaction
        Schedule-NextIdleAction
        Save-Settings
    }
    $script:topmostItem = New-MenuItem -Text "始终置顶" -Checkable $true -Checked $true -OnClick {
        $script:Form.TopMost = $script:topmostItem.Checked
        Save-Settings
    }

    # ---- 右键菜单（精简用户版，8 项）----
    $script:chatItem = New-PaperMenuItem -Text "和我说话…" -OnClick {
        Note-Interaction
        Open-ChatWindow
    }
    $script:todoItem = New-PaperMenuItem -Text "待办事项…" -OnClick {
        Note-Interaction
        Show-TodoManagerWindow
    }
    $script:reminderItem = New-PaperMenuItem -Text "提醒与倒计时…" -OnClick {
        Note-Interaction
        Show-ReminderManagerWindow
    }
    $script:memoryItem = New-PaperMenuItem -Text "记忆与习惯…" -OnClick {
        Note-Interaction
        Show-MemoryManagerWindow
    }
    $script:actionMenuItem = New-PaperMenuItem -Text "动作" -OnClick {
        Note-Interaction
        Show-ActionPickerWindow
    }
    $script:voiceToggleItem = New-PaperMenuItem -Text "声音：开" -OnClick {
        Note-Interaction
        $newState = -not [bool]$script:VoiceEnabled
        $script:VoiceEnabled = $newState
        if ($newState) {
            try { Ensure-VoiceApi } catch { }
        }
        if ($null -ne $script:voiceToggleItem) {
            $script:voiceToggleItem.Checked = $newState
            $script:voiceToggleItem.Text = "声音：$(Get-OnOffWord $newState)"
        }
        Save-Settings
        Show-TransientSpeechBubble -Text $(if ($newState) { "声音已开启" } else { "声音已关闭" })
    }
    $script:aiSettingsItem = New-PaperMenuItem -Text "设置…" -OnClick {
        Note-Interaction
        Show-AiSettingsDialog -Page "ai"
    }
    $script:exitItem = New-PaperMenuItem -Text "退出桌宠" -OnClick {
        Save-Settings
        $script:Form.Close()
    }

    $contextMenu = [System.Windows.Forms.ContextMenuStrip]::new()
    $contextMenu.BackColor = $surface
    $contextMenu.ForeColor = $ink
    $contextMenu.Font = Get-UiFont -Px 12.5 -Weight "Regular"
    $contextMenu.ShowImageMargin = $false
    $contextMenu.ShowCheckMargin = $false
    $contextMenu.Padding = [System.Windows.Forms.Padding]::new(6, 6, 6, 6)
    $contextMenu.Renderer = [DieqiUi.PaperMenuRenderer]::new()
    $contextMenu.Items.Add($script:chatItem) | Out-Null
    $contextMenu.Items.Add($script:todoItem) | Out-Null
    $contextMenu.Items.Add($script:reminderItem) | Out-Null
    $contextMenu.Items.Add($script:memoryItem) | Out-Null
    $contextMenu.Items.Add($script:actionMenuItem) | Out-Null
    $contextMenu.Items.Add([System.Windows.Forms.ToolStripSeparator]::new()) | Out-Null
    $contextMenu.Items.Add($script:voiceToggleItem) | Out-Null
    $contextMenu.Items.Add($script:aiSettingsItem) | Out-Null
    $contextMenu.Items.Add([System.Windows.Forms.ToolStripSeparator]::new()) | Out-Null
    $contextMenu.Items.Add($script:exitItem) | Out-Null

    # 不再用 Region 裁剪（颗粒状元凶），交给 Windows 11 DWM 给菜单做抗锯齿圆角 + 墨色描边。
    $contextMenu.Add_HandleCreated({
        param($sender, $eventArgs)
        try { [void][Hujisheng.DwmCorners]::Apply($sender.Handle) } catch { }
    })
    $contextMenu.Add_Opening({
        Note-Interaction
        if ($null -ne $script:voiceToggleItem) {
            $script:voiceToggleItem.Checked = [bool]$script:VoiceEnabled
            $script:voiceToggleItem.Text = "声音：$(Get-OnOffWord ([bool]$script:VoiceEnabled))"
        }
        Update-UpdateMenuLabel
    })
    $script:contextMenu = $contextMenu
}

# =====================================================================
# S6 · 偏好设置（用户版，560×1220；小屏时窗口限高、卡片区滚动，底部按钮固定）
# =====================================================================
function Get-UiVersionBadgeText {
    $ver = ""
    try { $ver = [string](Get-AppVersion) } catch { $ver = "" }
    $ver = ($ver -replace '^v', '').Trim()
    $parts = @($ver.Split('.'))
    if ($parts.Count -ge 2) {
        return "$($script:PetName) v$($parts[0]).$($parts[1])"
    }
    try { return "$($script:PetName) $(Get-AppVersionLabel)" } catch { return [string]$script:PetName }
}

function Set-UiSettingsPage {
    param([string]$Key = "ai")
    $ui = $script:SettingsUi
    if ($null -eq $ui) { return }
    if ([string]::IsNullOrWhiteSpace($Key)) { $Key = "ai" }
    if ($null -ne $ui.Pages -and -not $ui.Pages.ContainsKey($Key)) { $Key = "ai" }
    $script:SettingsActivePage = $Key
    foreach ($k in @($ui.Pages.Keys)) {
        $page = $ui.Pages[$k]
        if ($null -ne $page -and -not $page.IsDisposed) { $page.Visible = ($k -eq $Key) }
    }
    foreach ($k in @($ui.NavButtons.Keys)) {
        $btn = $ui.NavButtons[$k]
        if ($null -ne $btn -and -not $btn.IsDisposed) {
            $btn.Selected = ($k -eq $Key)
            try { $btn.AccessibleName = "$($btn.Text)$(if ($k -eq $Key) { '，当前页面' } else { '' })" } catch { }
        }
    }
    $ui.ActivePage = $Key
}

function Show-AiSettingsDialog {
    param([string]$Page = "ai")
    if ($null -ne $script:ActiveSettingsDialog -and -not $script:ActiveSettingsDialog.IsDisposed) {
        $script:ActiveSettingsDialog.Show()
        $script:ActiveSettingsDialog.BringToFront()
        $script:ActiveSettingsDialog.Activate()
        Set-UiSettingsPage -Key $Page
        return
    }
    $config = Load-AiConfig
    if ($null -eq $script:ActiveVoiceModel) {
        $script:ActiveVoiceModel = Get-VoiceModels | Select-Object -First 1
    }
    $currentUrl = ""
    if (-not [string]::IsNullOrWhiteSpace([string]$config.apiUrl)) { $currentUrl = [string]$config.apiUrl }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$config.baseUrl)) {
        $currentUrl = "$($config.baseUrl.TrimEnd('/'))/$(([string]$config.chatPath).TrimStart('/'))"
    }

    $paper = $script:UiPal.Paper
    $surface = $script:UiPal.Surface
    $muted = $script:UiPal.Muted
    $ink = $script:UiPal.Ink

    $winW = 500
    $winH = 520
    $form = New-UiWindow -Width $winW -Height $winH -Radius 22 -Paper -MinWidth 470 -MinHeight 480
    $form.Text = "$($script:PetName) 偏好设置"
    $form.Tag.ScrollHost = $null
    $script:ActiveSettingsDialog = $form

    # ---------- 顶部标题行 ----------
    $title = New-UiLabel -Text "偏好设置" -Px 19 -Weight "Bold" -Back $paper
    $title.Location = [System.Drawing.Point]::new(20, 20)
    $form.Controls.Add($title)

    $badgeText = Get-UiVersionBadgeText
    $badgeFont = Get-UiFont -Px 11 -Weight "Medium"
    $badgeW = (Measure-UiTextWidth -Text $badgeText -Font $badgeFont) + 18
    $badge = [DieqiUi.UiRoundPanel]::new()
    $badge.Radius = 10
    $badge.FillColor = $script:UiPal.AccentSoft
    $badge.StrokeColor = [System.Drawing.Color]::FromArgb(210, $script:UiPal.Accent)
    $badge.StrokeWidth = 1.2
    $badge.BackColor = $paper
    $badge.Location = [System.Drawing.Point]::new((20 + $title.Width + 12), 25)
    $badge.Size = [System.Drawing.Size]::new([int]$badgeW, 22)
    $badgeLabel = New-UiLabel -Text $badgeText -Px 11 -Weight "Medium" -Color $script:UiPal.Accent -Back $badge.FillColor
    $badgeLabel.AutoSize = $false
    $badgeLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
    $badgeLabel.Size = [System.Drawing.Size]::new([int]$badgeW, 22)
    $badgeLabel.Location = [System.Drawing.Point]::new(0, 0)
    $badge.Controls.Add($badgeLabel)
    $form.Controls.Add($badge)

    $closeButton = New-UiButton -Text "×" -Kind Secondary -X ($winW - 20 - 30) -Y 16 -W 30 -H 30 -Radius 10 -Px 17 -Weight "Regular" -Back $paper
    $closeButton.Add_Click({ param($sender, $eventArgs) $sender.FindForm().Close() })
    $form.Controls.Add($closeButton)

    # ---------- 左侧导航（切换不同设置页面） ----------
    $navSpecs = @(
        @{ Key = "ai"; Text = "AI 接口" },
        @{ Key = "persona"; Text = "角色设定" },
        @{ Key = "companion"; Text = "陪伴与互动" },
        @{ Key = "voice"; Text = "声音与形象" },
        @{ Key = "routine"; Text = "作息与提醒" }
    )
    $navButtons = @{}
    $navTop = 66
    for ($i = 0; $i -lt $navSpecs.Count; $i++) {
        $spec = $navSpecs[$i]
        $navBtn = New-UiButton -Text ([string]$spec.Text) -Kind Ghost -X 16 -Y ($navTop + $i * 42) -W 104 -H 36 -Radius 10 -Px 12 -Weight "Medium" -Back $paper -TextColor $ink
        $navBtn.Tag = [string]$spec.Key
        $navBtn.Add_Click({
            param($sender, $eventArgs)
            Set-UiSettingsPage -Key ([string]$sender.Tag)
        })
        $form.Controls.Add($navBtn)
        $navButtons[[string]$spec.Key] = $navBtn
    }

    # ---------- 底部按钮 ----------
    $cancelButton = New-UiButton -Text "取消" -Kind Secondary -X 134 -Y 504 -W 180 -H 40 -Radius 12 -Px 13 -Weight "Bold" -Back $paper
    $saveButton = New-UiButton -Text "保存设置" -Kind Primary -X 324 -Y 504 -W 180 -H 40 -Radius 12 -Px 13 -Weight "Bold" -Back $paper
    $form.Controls.Add($cancelButton)
    $form.Controls.Add($saveButton)

    # ---------- 页面宿主 ----------
    $hostPanel = [System.Windows.Forms.Panel]::new()
    $hostPanel.Location = [System.Drawing.Point]::new(134, 62)
    $hostPanel.Size = [System.Drawing.Size]::new(370, 432)
    $hostPanel.BackColor = $paper
    $form.Controls.Add($hostPanel)

    $pages = @{}
    $makePage = {
        param([string]$Key, [string]$PageTitle, [string]$PageSub)
        $page = [System.Windows.Forms.Panel]::new()
        $page.Location = [System.Drawing.Point]::new(0, 0)
        $page.Size = [System.Drawing.Size]::new(370, 432)
        $page.BackColor = $paper
        $pt = New-UiLabel -Text $PageTitle -Px 15 -Weight "Bold" -Back $paper
        $pt.Location = [System.Drawing.Point]::new(0, 0)
        $page.Controls.Add($pt)
        $ps = New-UiLabel -Text $PageSub -Px 10.5 -Weight "Regular" -Color $muted -Back $paper
        $ps.Location = [System.Drawing.Point]::new(0, 24)
        $page.Controls.Add($ps)
        $hostPanel.Controls.Add($page)
        $pages[$Key] = $page
        return $page
    }

    # ===== 页面 1 · AI 接口 =====
    $pageAi = & $makePage "ai" "AI 接口" "填写兼容 OpenAI 格式的接口信息"
    $cardW = 370
    $card1 = New-UiCard -X 0 -Y 44 -W $cardW -H 250 -Radius 16 -Fill $surface -Stroke $ink -StrokeWidth 2 -Back $paper
    $pageAi.Controls.Add($card1)

    $urlLabel = New-UiLabel -Text "API 地址" -Px 12 -Weight "Medium" -Back $surface
    $urlLabel.Location = [System.Drawing.Point]::new(16, 12)
    $card1.Controls.Add($urlLabel)
    $urlResult = New-UiInput -Text $currentUrl -X 16 -Y 32 -W ($cardW - 32) -H 34 -Radius 9 -Px 12 -Back $surface
    $card1.Controls.Add($urlResult.Container)
    $urlBox = $urlResult.TextBox

    $keyLabel = New-UiLabel -Text "API Key" -Px 12 -Weight "Medium" -Back $surface
    $keyLabel.Location = [System.Drawing.Point]::new(16, 74)
    $card1.Controls.Add($keyLabel)
    $keyResult = New-UiInput -Text (Get-ApiKey) -Password $true -X 16 -Y 94 -W ($cardW - 32) -H 34 -Radius 9 -Px 12 -Back $surface
    $card1.Controls.Add($keyResult.Container)
    $keyBox = $keyResult.TextBox

    $modelLabel = New-UiLabel -Text "模型名称" -Px 12 -Weight "Medium" -Back $surface
    $modelLabel.Location = [System.Drawing.Point]::new(16, 136)
    $card1.Controls.Add($modelLabel)
    $modelResult = New-UiInput -Text ([string]$config.model) -X 16 -Y 156 -W ($cardW - 32) -H 34 -Radius 9 -Px 12 -Back $surface
    $card1.Controls.Add($modelResult.Container)
    $modelBox = $modelResult.TextBox

    $testButton = New-UiButton -Text "测试连接" -Kind Secondary -X ($cardW - 16 - 92) -Y 202 -W 92 -H 30 -Radius 8 -Px 11.5 -Weight "Bold" -Back $surface
    $card1.Controls.Add($testButton)
    $testHint = New-UiLabel -Text "保存前可以先测试连接是否可用" -Px 10.5 -Weight "Regular" -Color $muted -Back $surface
    $testHint.Location = [System.Drawing.Point]::new(16, 209)
    $card1.Controls.Add($testHint)

    # ===== 页面 2 · 角色设定 =====
    $pagePersona = & $makePage "persona" "角色设定" "蝶祈的性格、说话方式与行为边界，会随每次对话一起发送"
    $cardPersona = New-UiCard -X 0 -Y 44 -W $cardW -H 388 -Radius 16 -Fill $surface -Stroke $ink -StrokeWidth 2 -Back $paper
    $pagePersona.Controls.Add($cardPersona)
    $personaResult = New-UiInput -Text ([string]$config.personaPrompt) -Multiline $true -X 14 -Y 14 -W ($cardW - 28) -H 360 -Radius 10 -Px 12 -Fill $surface -Back $surface
    $cardPersona.Controls.Add($personaResult.Container)
    $personaBox = $personaResult.TextBox
    $personaBox.Name = "PersonaBox"
    $personaBox.AccessibleName = "角色设定"

    # ===== 页面 3 · 陪伴与互动 =====
    $pageCompanion = & $makePage "companion" "陪伴与互动" "控制蝶祈什么时候主动开口、是否联网搜索与随机动作"
    $card2 = New-UiCard -X 0 -Y 44 -W $cardW -H 220 -Radius 16 -Fill $surface -Stroke $ink -StrokeWidth 2 -Back $paper
    $pageCompanion.Controls.Add($card2)
    $companionRows = @(
        @{ Label = "空闲主动说话"; Sub = "画面连续 3 次没变化时轻声搭话"; Key = "IdleSpeechCheck"; Checked = [bool]$script:IdleSpeechEnabled },
        @{ Label = "识屏主动聊天"; Sub = "发现屏幕上有趣的内容才开口"; Key = "ScreenCheck"; Checked = [bool]$script:ScreenAwarenessEnabled },
        @{ Label = "联网搜索"; Sub = "遇到实时信息时先查再答"; Key = "WebSearchCheck"; Checked = [bool]$script:WebSearchEnabled },
        @{ Label = "空闲随机动作"; Sub = "待机时随机换一个小动作"; Key = "IdleActionRandomCheck"; Checked = [bool]$script:IdleActionRandomEnabled }
    )
    $companionToggles = @{}
    for ($i = 0; $i -lt $companionRows.Count; $i++) {
        $spec = $companionRows[$i]
        $rowY = 12 + $i * 48
        $rowLabel = New-UiLabel -Text ([string]$spec.Label) -Px 12.5 -Weight "Medium" -Back $surface
        $rowLabel.Location = [System.Drawing.Point]::new(16, $rowY + 3)
        $card2.Controls.Add($rowLabel)
        $rowSub = New-UiLabel -Text ([string]$spec.Sub) -Px 10.5 -Weight "Regular" -Color $muted -Back $surface
        $rowSub.Location = [System.Drawing.Point]::new(16, $rowY + 22)
        $card2.Controls.Add($rowSub)
        $toggle = New-UiToggle -Checked ([bool]$spec.Checked) -Name ([string]$spec.Label) -X ($cardW - 16 - 44) -Y ($rowY + 11) -Back $surface
        $card2.Controls.Add($toggle)
        $companionToggles[[string]$spec.Key] = $toggle
    }

    # ===== 页面 4 · 声音与形象 =====
    $pageVoice = & $makePage "voice" "声音与形象" "语音、桌宠大小、置顶与回到右下角"
    $card3 = New-UiCard -X 0 -Y 44 -W $cardW -H 190 -Radius 16 -Fill $surface -Stroke $ink -StrokeWidth 2 -Back $paper
    $pageVoice.Controls.Add($card3)

    $voiceLabel = New-UiLabel -Text "语音" -Px 12.5 -Weight "Medium" -Back $surface
    $voiceLabel.Location = [System.Drawing.Point]::new(16, 12)
    $card3.Controls.Add($voiceLabel)
    $voiceSub = New-UiLabel -Text "本地离线日语语音，无需联网" -Px 10.5 -Weight "Regular" -Color $muted -Back $surface
    $voiceSub.Location = [System.Drawing.Point]::new(16, 31)
    $card3.Controls.Add($voiceSub)
    $voiceCheck = New-UiToggle -Checked ([bool]$script:VoiceEnabled) -Name "语音" -X ($cardW - 16 - 44) -Y 18 -Back $surface
    $card3.Controls.Add($voiceCheck)

    $sizeLabel = New-UiLabel -Text "蝶祈大小" -Px 12.5 -Weight "Medium" -Back $surface
    $sizeLabel.Location = [System.Drawing.Point]::new(16, 60)
    $card3.Controls.Add($sizeLabel)
    $pSmall = [int]$script:MinimumWidth
    $pMedium = [int]$script:DefaultWidth
    $pLarge = [Math]::Min([int]$script:MaximumWidth, [int][Math]::Round([double]$script:DefaultWidth * 1.5))
    if ($pLarge -le $pMedium) { $pLarge = [int]$script:MaximumWidth }
    $currentPetWidth = [int]$script:Form.Width
    $sizeIndex = 1
    $dSmall = [Math]::Abs($currentPetWidth - $pSmall)
    $dMedium = [Math]::Abs($currentPetWidth - $pMedium)
    $dLarge = [Math]::Abs($currentPetWidth - $pLarge)
    if ($dSmall -le $dMedium -and $dSmall -le $dLarge) { $sizeIndex = 0 }
    elseif ($dLarge -lt $dMedium -and $dLarge -lt $dSmall) { $sizeIndex = 2 }
    $sizeSeg = New-UiSegmented -Items @("小", "中", "大") -SelectedIndex $sizeIndex -X ($cardW - 16 - 138) -Y 54 -W 138 -H 30 -Radius 9 -SelectedFill $surface -Back $surface
    $sizeSeg.Tag | Add-Member -NotePropertyName SizeValues -NotePropertyValue @($pSmall, $pMedium, $pLarge) -Force
    $card3.Controls.Add($sizeSeg)

    $topmostLabel = New-UiLabel -Text "始终置顶" -Px 12.5 -Weight "Medium" -Back $surface
    $topmostLabel.Location = [System.Drawing.Point]::new(16, 100)
    $card3.Controls.Add($topmostLabel)
    $topmostCheck = New-UiToggle -Checked ([bool]$script:Form.TopMost) -Name "始终置顶" -X ($cardW - 16 - 44) -Y 94 -Back $surface
    $card3.Controls.Add($topmostCheck)

    $resetLabel = New-UiLabel -Text "回到右下角" -Px 12.5 -Weight "Medium" -Back $surface
    $resetLabel.Location = [System.Drawing.Point]::new(16, 142)
    $card3.Controls.Add($resetLabel)
    $resetButton = New-UiButton -Text "归位" -Kind Secondary -X ($cardW - 16 - 64) -Y 136 -W 64 -H 28 -Radius 8 -Px 11.5 -Weight "Bold" -Back $surface
    $resetButton.Add_Click({
        param($sender, $eventArgs)
        try { Reset-PetPosition } catch { }
    })
    $card3.Controls.Add($resetButton)

    # ===== 页面 5 · 作息与提醒 =====
    $pageRoutine = & $makePage "routine" "作息与提醒" "早晚问候与免打扰时段"
    $card4 = New-UiCard -X 0 -Y 44 -W $cardW -H 182 -Radius 16 -Fill $surface -Stroke $ink -StrokeWidth 2 -Back $paper
    $pageRoutine.Controls.Add($card4)

    $morningLabel = New-UiLabel -Text "早晨问候" -Px 12.5 -Weight "Medium" -Back $surface
    $morningLabel.Location = [System.Drawing.Point]::new(16, 27)
    $card4.Controls.Add($morningLabel)
    $morningResult = New-UiInput -Text ([string]$script:MorningReminderTime) -X 96 -Y 20 -W 80 -H 28 -Radius 8 -Px 11.5 -Align "Center" -Back $surface
    $card4.Controls.Add($morningResult.Container)
    $morningTimeBox = $morningResult.TextBox
    $morningTimeBox.MaxLength = 5
    $morningCheck = New-UiToggle -Checked ([bool]$script:MorningReminderEnabled) -Name "早晨问候" -X ($cardW - 16 - 44) -Y 22 -Back $surface
    $card4.Controls.Add($morningCheck)

    $nightLabel = New-UiLabel -Text "深夜提醒" -Px 12.5 -Weight "Medium" -Back $surface
    $nightLabel.Location = [System.Drawing.Point]::new(16, 73)
    $card4.Controls.Add($nightLabel)
    $nightResult = New-UiInput -Text ([string]$script:NightReminderTime) -X 96 -Y 66 -W 80 -H 28 -Radius 8 -Px 11.5 -Align "Center" -Back $surface
    $card4.Controls.Add($nightResult.Container)
    $nightTimeBox = $nightResult.TextBox
    $nightTimeBox.MaxLength = 5
    $nightCheck = New-UiToggle -Checked ([bool]$script:NightReminderEnabled) -Name "深夜提醒" -X ($cardW - 16 - 44) -Y 68 -Back $surface
    $card4.Controls.Add($nightCheck)

    $quietLabel = New-UiLabel -Text "免打扰" -Px 12.5 -Weight "Medium" -Back $surface
    $quietLabel.Location = [System.Drawing.Point]::new(16, 119)
    $card4.Controls.Add($quietLabel)
    $quietStart = [string]$script:QuietHoursStart
    if ([string]::IsNullOrWhiteSpace($quietStart)) { $quietStart = "23:00" }
    $quietEnd = [string]$script:QuietHoursEnd
    if ([string]::IsNullOrWhiteSpace($quietEnd)) { $quietEnd = "08:00" }
    $quietResult = New-UiInput -Text "$quietStart–$quietEnd" -X 96 -Y 112 -W 150 -H 28 -Radius 8 -Px 11.5 -Align "Center" -Back $surface
    $card4.Controls.Add($quietResult.Container)
    $quietRangeBox = $quietResult.TextBox
    $quietRangeBox.MaxLength = 13
    $quietCheck = New-UiToggle -Checked ([bool]$script:QuietHoursEnabled) -Name "免打扰" -X ($cardW - 16 - 44) -Y 114 -Back $surface
    $card4.Controls.Add($quietCheck)

    $script:SettingsUi = @{
        Dialog = $form
        Config = $config
        Title = $title
        Badge = $badge
        CloseButton = $closeButton
        Host = $hostPanel
        Content = $hostPanel
        Scroll = $null
        Pages = $pages
        NavButtons = $navButtons
        ActivePage = "ai"
        Card1 = $card1
        CardPersona = $cardPersona
        Card2 = $card2
        Card3 = $card3
        Card4 = $card4
        UrlBox = $urlBox
        KeyBox = $keyBox
        ModelBox = $modelBox
        PersonaBox = $personaBox
        UrlContainer = $urlResult.Container
        KeyContainer = $keyResult.Container
        ModelContainer = $modelResult.Container
        PersonaContainer = $personaResult.Container
        TestButton = $testButton
        IdleSpeechCheck = $companionToggles["IdleSpeechCheck"]
        ScreenCheck = $companionToggles["ScreenCheck"]
        WebSearchCheck = $companionToggles["WebSearchCheck"]
        IdleActionRandomCheck = $companionToggles["IdleActionRandomCheck"]
        VoiceCheck = $voiceCheck
        SizeSegmented = $sizeSeg
        TopMostCheck = $topmostCheck
        ResetPositionButton = $resetButton
        MorningCheck = $morningCheck
        MorningTimeBox = $morningTimeBox
        NightCheck = $nightCheck
        NightTimeBox = $nightTimeBox
        QuietCheck = $quietCheck
        QuietRangeBox = $quietRangeBox
        SaveButton = $saveButton
        CancelButton = $cancelButton
    }
    $script:SettingsNav = $null

    $testButton.Add_Click({
        try {
            $ui = $script:SettingsUi
            $config = $ui.Config
            $personaForTest = [string]$config.personaPrompt
            if ($null -ne $ui.PersonaBox -and -not $ui.PersonaBox.IsDisposed) { $personaForTest = ([string]$ui.PersonaBox.Text).Trim() }
            $tempConfig = [pscustomobject][ordered]@{
                provider = "自定义 API"
                apiUrl = $ui.UrlBox.Text.Trim()
                baseUrl = ""
                chatPath = ""
                model = $ui.ModelBox.Text.Trim()
                temperature = [double]$config.temperature
                timeoutSeconds = [int]$config.timeoutSeconds
                historyLimit = [int]$config.historyLimit
                extraHeaders = [string]$config.extraHeaders
                extraBody = [string]$config.extraBody
                personaPrompt = $personaForTest
            }
            $reply = Invoke-ChatApi -Config $tempConfig -ApiKey $ui.KeyBox.Text -Messages @(
                [pscustomobject]@{ role = "user"; content = "只回复 OK" }
            )
            [System.Windows.Forms.MessageBox]::Show("连接成功，模型回复：$reply", "测试连接") | Out-Null
        }
        catch {
            [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "连接失败", "OK", "Error") | Out-Null
        }
    })

    $cancelButton.Add_Click({
        $ui = $script:SettingsUi
        if ($null -ne $ui -and $null -ne $ui.Dialog -and -not $ui.Dialog.IsDisposed) { $ui.Dialog.Close() }
    })
    $closeButton.Add_Click({
        $ui = $script:SettingsUi
        if ($null -ne $ui -and $null -ne $ui.Dialog -and -not $ui.Dialog.IsDisposed) { $ui.Dialog.Close() }
    })

    $saveButton.Add_Click({
        try {
            $ui = $script:SettingsUi
            if ($null -eq $ui) { return }
            $config = $ui.Config
            $url = $ui.UrlBox.Text.Trim()
            if ([string]::IsNullOrWhiteSpace($url)) { throw "API 地址不能为空。" }
            $personaText = ""
            if ($null -ne $ui.PersonaBox -and -not $ui.PersonaBox.IsDisposed) { $personaText = ([string]$ui.PersonaBox.Text).Trim() }
            $morningTime = $ui.MorningTimeBox.Text.Trim()
            $nightTime = $ui.NightTimeBox.Text.Trim()
            if (-not (Test-ClockTimeValue $morningTime)) { throw "「早晨问候」时间格式应为 HH:mm，例如 08:30。" }
            if (-not (Test-ClockTimeValue $nightTime)) { throw "「深夜提醒」时间格式应为 HH:mm，例如 23:30。" }
            $quietRaw = ([string]$ui.QuietRangeBox.Text).Trim()
            $quietStartValue = ""
            $quietEndValue = ""
            if ($quietRaw -match '^(\d{1,2}:\d{2})\s*[–—\-~～至到]\s*(\d{1,2}:\d{2})$') {
                $quietStartValue = $Matches[1]
                $quietEndValue = $Matches[2]
                if (-not (Test-ClockTimeValue $quietStartValue) -or -not (Test-ClockTimeValue $quietEndValue)) {
                    throw "「免打扰」时间格式应为 HH:mm–HH:mm，例如 23:00–08:00。"
                }
            }
            else {
                throw "「免打扰」时间格式应为 HH:mm–HH:mm，例如 23:00–08:00。"
            }

            $script:AiConfig = [pscustomobject][ordered]@{
                provider = "自定义 API"
                apiUrl = $url
                baseUrl = ""
                chatPath = ""
                model = $ui.ModelBox.Text.Trim()
                temperature = [double]$config.temperature
                timeoutSeconds = [int]$config.timeoutSeconds
                historyLimit = [int]$config.historyLimit
                extraHeaders = [string]$config.extraHeaders
                extraBody = [string]$config.extraBody
                personaPrompt = $personaText
            }
            Save-ApiKey $ui.KeyBox.Text
            Save-AiConfig

            $script:IdleSpeechEnabled = Get-UiToggleChecked $ui.IdleSpeechCheck $false
            if (-not $script:IdleSpeechEnabled) { $script:ScreenAwarenessStableIdleTriggered = $false }
            $script:ScreenAwarenessEnabled = Get-UiToggleChecked $ui.ScreenCheck $false
            $script:IdleActionRandomEnabled = Get-UiToggleChecked $ui.IdleActionRandomCheck $false
            $script:WebSearchEnabled = Get-UiToggleChecked $ui.WebSearchCheck $false
            $wasVoiceEnabled = [bool]$script:VoiceEnabled
            $script:VoiceEnabled = Get-UiToggleChecked $ui.VoiceCheck $false
            if ($script:VoiceEnabled -and -not $wasVoiceEnabled) {
                try { Ensure-VoiceApi } catch { }
            }
            $script:MorningReminderEnabled = Get-UiToggleChecked $ui.MorningCheck $false
            $script:NightReminderEnabled = Get-UiToggleChecked $ui.NightCheck $false
            $script:MorningReminderTime = $morningTime
            $script:NightReminderTime = $nightTime
            $script:QuietHoursEnabled = Get-UiToggleChecked $ui.QuietCheck $false
            $script:QuietHoursStart = $quietStartValue
            $script:QuietHoursEnd = $quietEndValue

            $topmost = Get-UiToggleChecked $ui.TopMostCheck ([bool]$script:Form.TopMost)
            $script:Form.TopMost = $topmost

            $sizeIndex = 0
            try { $sizeIndex = [int]$ui.SizeSegmented.Tag.SelectedIndex } catch { $sizeIndex = 1 }
            $sizeValues = @($ui.SizeSegmented.Tag.SizeValues)
            $targetWidth = $script:DefaultWidth
            if ($sizeIndex -ge 0 -and $sizeIndex -lt $sizeValues.Count) { $targetWidth = [int]$sizeValues[$sizeIndex] }

            if ($null -ne $script:autoWalkItem) { $script:autoWalkItem.Checked = [bool]$script:AutoWalkEnabled }
            if ($null -ne $script:idleSpeechItem) { $script:idleSpeechItem.Checked = $script:IdleSpeechEnabled }
            if ($null -ne $script:idleActionItem) { $script:idleActionItem.Checked = $script:IdleActionRandomEnabled }
            if ($null -ne $script:screenAwareItem) { $script:screenAwareItem.Checked = $script:ScreenAwarenessEnabled }
            if ($null -ne $script:webSearchItem) { $script:webSearchItem.Checked = $script:WebSearchEnabled }
            if ($null -ne $script:topmostItem) { $script:topmostItem.Checked = $topmost }
            if ($null -ne $script:voiceToggleItem) {
                $script:voiceToggleItem.Checked = $script:VoiceEnabled
                $script:voiceToggleItem.Text = "声音：$(Get-OnOffWord ([bool]$script:VoiceEnabled))"
            }
            if ($null -ne $script:memoryManagerWindow -and -not $script:memoryManagerWindow.IsDisposed) {
                try { Update-MemoryEditorStatus } catch { }
            }

            Save-Settings
            if ([Math]::Abs([int]$script:Form.Width - $targetWidth) -gt 0) { Set-PetSize $targetWidth }
            Restart-ScreenAwarenessFromSettings -ResetSchedule $true
            Schedule-NextIdleAction
            Schedule-NextAutoWalk
            $ui.Dialog.Close()
        }
        catch {
            if ([bool]$script:IsTestMode) {
                Write-Host ("设置保存异常: " + $_.Exception.Message + " @ " + $_.InvocationInfo.ScriptLineNumber + " :: " + $_.ScriptStackTrace)
                return
            }
            [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, "保存失败", "OK", "Error") | Out-Null
        }
    })

    # 窗口可拖动 / 可缩放：左侧导航固定，右侧当前页卡片与底部按钮随宽度重排。
    $relayoutSettings = {
        $ui = $script:SettingsUi
        if ($null -eq $ui) { return }
        $dlg = $ui.Dialog
        if ($null -eq $dlg -or $dlg.IsDisposed) { return }
        $w = [int]$dlg.ClientSize.Width
        $h = [int]$dlg.ClientSize.Height
        if ($w -lt 300 -or $h -lt 300) { return }
        $footerH = 40
        $footerY = $h - 16 - $footerH
        $contentX = 134
        $contentW = [Math]::Max(260, $w - $contentX - 16)
        $contentTop = 62
        $pageH = [Math]::Max(240, $footerY - 10 - $contentTop)
        $ui.CloseButton.Left = $w - 20 - 30
        $ui.Host.Location = [System.Drawing.Point]::new($contentX, $contentTop)
        $ui.Host.Size = [System.Drawing.Size]::new($contentW, $pageH)
        foreach ($k in @($ui.Pages.Keys)) {
            $page = $ui.Pages[$k]
            if ($null -ne $page -and -not $page.IsDisposed) {
                $page.Location = [System.Drawing.Point]::new(0, 0)
                $page.Size = [System.Drawing.Size]::new($contentW, $pageH)
            }
        }
        # AI 接口页
        $fieldW = [Math]::Max(120, $contentW - 32)
        $ui.Card1.Width = $contentW
        $ui.UrlContainer.Width = $fieldW
        $ui.KeyContainer.Width = $fieldW
        $ui.ModelContainer.Width = $fieldW
        $ui.TestButton.Left = $contentW - 16 - 92
        # 角色设定页（卡片与编辑框吃满剩余高度）
        $ui.CardPersona.Width = $contentW
        $ui.CardPersona.Height = [Math]::Max(190, $pageH - 44)
        $ui.PersonaContainer.Location = [System.Drawing.Point]::new(14, 14)
        $ui.PersonaContainer.Size = [System.Drawing.Size]::new([Math]::Max(120, $contentW - 28), [Math]::Max(120, $ui.CardPersona.Height - 28))
        # 其余页
        $ui.Card2.Width = $contentW
        $ui.Card3.Width = $contentW
        $ui.Card4.Width = $contentW
        $toggleLeft = $contentW - 16 - 44
        foreach ($t in @($ui.IdleSpeechCheck, $ui.ScreenCheck, $ui.WebSearchCheck, $ui.IdleActionRandomCheck, $ui.VoiceCheck, $ui.TopMostCheck, $ui.MorningCheck, $ui.NightCheck, $ui.QuietCheck)) {
            if ($null -ne $t -and -not $t.IsDisposed) { $t.Left = $toggleLeft }
        }
        $ui.SizeSegmented.Left = $contentW - 16 - 138
        $ui.ResetPositionButton.Left = $contentW - 16 - 64
        # 底部按钮
        $btnW = [Math]::Max(92, [int](($contentW - 10) / 2))
        $ui.CancelButton.Location = [System.Drawing.Point]::new($contentX, $footerY)
        $ui.CancelButton.Size = [System.Drawing.Size]::new($btnW, $footerH)
        $ui.SaveButton.Location = [System.Drawing.Point]::new($contentX + $btnW + 10, $footerY)
        $ui.SaveButton.Size = [System.Drawing.Size]::new($btnW, $footerH)
    }
    $form.Add_Resize($relayoutSettings)

    $form.Add_FormClosed({
        $script:DialogOpen = $false
        $script:ActiveSettingsDialog = $null
        $script:SettingsUi = $null
    })

    & $relayoutSettings
    Set-UiSettingsPage -Key $Page
    $script:DialogOpen = $true
    $form.Show()
}
