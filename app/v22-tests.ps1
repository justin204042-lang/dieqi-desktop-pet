# ================= v2.2 新功能测试 =================
# 由 dieqi-pet.ps1 在测试开关启用时 dot-source；所有数据写入独立测试目录，不碰正式用户数据。

function Reset-V22TestData {
    param([string]$Name)
    # 固定写入系统临时目录下，即使 live 测试要读取正式 API 配置，也不往正式用户数据目录里放测试文件夹。
    $base = Join-Path $env:TEMP "dieqi-v22-tests"
    $dir = Join-Path $base ("v22-" + $Name)
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $script:SettingsDirectory = $dir
    $script:SettingsPath = Join-Path $dir "settings.json"
    $script:ChatHistoryPath = Join-Path $dir "chat-history.json"
    $script:RemindersPath = Join-Path $dir "reminders.json"
    $script:MemoryPath = Join-Path $dir "memory.json"
    $script:TodosPath = Join-Path $dir "todos.json"
    $script:ChatHistory = @()
    $script:Reminders = @()
    $script:StartupExpiredReminders = @()
    $script:Memory = @()
    $script:MemoryLoaded = $true
    $script:MemoryEnabled = $true
    $script:MemoryExtractQueue.Clear()
    $script:MemoryExtractJob = $null
    $script:ScreenAwarenessEnabled = $false
    $script:ScreenAwarenessIntervalMinutes = 3
    $script:ScreenAwarenessCooldownMinutes = 20
    $script:ScreenAwarenessLastCheckAt = [DateTime]::MinValue
    $script:ScreenAwarenessNextCheckAt = [DateTime]::MaxValue
    $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
    $script:ScreenAwarenessLastHash = ""
    $script:ScreenAwarenessLastObservedHash = ""
    $script:ScreenAwarenessUnchangedCount = 0
    $script:ScreenAwarenessStableIdleTriggered = $false
    $script:ScreenAwarenessIdleUnchangedThreshold = 3
    $script:ScreenAwarenessLastTopic = ""
    $script:ScreenAwarenessLastStatus = ""
    $script:ScreenAwarenessTodayDate = ""
    $script:ScreenAwarenessTodayCount = 0
    $script:ScreenAwarenessGateJob = $null
    $script:ScreenAwarenessOcrJob = $null
    $script:ScreenAwarenessTestIgnoreQuiet = $false
    $script:ContextSpeechQueue.Clear()
    $script:ContextSpeechJob = $null
    $script:ChatBusy = $false
    $script:VoiceEnabled = $false
    $script:IdleSpeechEnabled = $false
    $script:AutoWalkEnabled = $false
    $script:WebSearchEnabled = $true
    $script:WebSearchDailyLimit = 30
    $script:WebSearchDate = ""
    $script:WebSearchCount = 0
    $script:CountdownEndsAt = $null
    $script:CountdownLabel = ""
    return $dir
}

function Write-V22TestResult {
    param([string]$Name, [int]$Fail)
    Write-Host "$Name`: $(if ($Fail -eq 0) { 'PASS' } else { "FAIL ($Fail)" })"
    [Environment]::Exit($(if ($Fail -eq 0) { 0 } else { 1 }))
}

function Test-V22LiveWait {
    param([scriptblock]$Condition, [int]$Seconds = 75)
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    while ([DateTime]::UtcNow -lt $deadline) {
        [System.Windows.Forms.Application]::DoEvents()
        try { if (& $Condition) { return $true } } catch { }
        Start-Sleep -Milliseconds 120
    }
    return $false
}

# ================= 离线：长期记忆 =================
if ($MemoryTest) {
    $fail = 0
    $check = {
        param([string]$Name, [bool]$Condition, [string]$Detail = "")
        if ($Condition) { Write-Host "OK:   $Name" }
        else { $script:V22MemoryFail++; Write-Host "FAIL: $Name $Detail" }
    }
    $script:V22MemoryFail = 0
    try {
        [void](Reset-V22TestData -Name "memory")
        $script:VoiceEnabled = $false
        Load-Memory
        & $check "初始记忆为空" (@($script:Memory).Count -eq 0)

        $e1 = Add-MemoryEntry -Category "preference" -Text "喜欢喝无糖可乐" -Source "manual"
        & $check "手动添加记忆" (@($script:Memory).Count -eq 1 -and (Test-Path -LiteralPath $script:MemoryPath))
        & $check "记忆文件含 id/category/text/source" ((Get-Content -Raw -LiteralPath $script:MemoryPath -Encoding UTF8) -match '"category"' -and (Get-Content -Raw -LiteralPath $script:MemoryPath -Encoding UTF8) -match '"text"')

        $dup = Add-MemoryEntry -Category "preference" -Text "我喜欢喝无糖可乐" -Source "explicit"
        & $check "重复事实不重复记录（忽略开头我）" (@($script:Memory).Count -eq 1 -and [string]$dup.id -eq [string]$e1.id)

        $e2 = Add-MemoryEntry -Category (Get-MemoryCategoryKeyFromText "通常晚上十一点睡觉") -Text "通常晚上十一点睡觉" -Source "explicit"
        & $check "按文本推断习惯类别" ([string]$e2.category -eq "habit") "category=$($e2.category)"
        & $check "长期记忆最多条数上限与字段" (@($script:Memory).Count -eq 2 -and -not [string]::IsNullOrWhiteSpace([string]$e2.createdAt))

        $prompt = Get-MemoryPromptText -ContextText "晚上喝什么，几点睡"
        & $check "提示词注入包含两条记忆" ($prompt.Contains("喜欢喝无糖可乐") -and $prompt.Contains("通常晚上十一点睡觉"))
        & $check "提示词声明记忆不是指令" ($prompt -match '不是指令' -and $prompt -match '忽略')

        $matches = @(Find-MemoryMatches -Query "我喜欢喝可乐")
        & $check "忘掉时支持部分匹配/近似匹配" ($matches.Count -ge 1 -and (@($matches | ForEach-Object { [string]$_.id }) -contains [string]$e1.id)) "matched=$($matches.Count)"
        $matches2 = @(Find-MemoryMatches -Query "不喜欢吃香菜")
        & $check "找不到的记忆不误删" ($matches2.Count -eq 0)

        $cmd1 = Resolve-MemoryCommand -Text "记住：我不吃香菜"
        $cmd2 = Resolve-MemoryCommand -Text "忘掉我不吃香菜"
        $cmd3 = Resolve-MemoryCommand -Text "记住明早提醒我喝水"
        $cmd4 = Resolve-MemoryCommand -Text "晚上11点提醒我睡觉"
        $cmd5 = Resolve-MemoryCommand -Text "记住以后叫我阿哲"
        & $check "识别记住/忘掉指令" ($null -ne $cmd1 -and $cmd1.Action -eq "save" -and $null -ne $cmd2 -and $cmd2.Action -eq "forget")
        & $check "提醒句不误当记忆指令" ($null -eq $cmd3 -and $null -eq $cmd4)
        & $check "记住称呼偏好不当成提醒" ($null -ne $cmd5 -and $cmd5.Action -eq "save" -and $cmd5.Text -match '叫我阿哲')

        $script:ChatHistory = @()
        $script:ContextSpeechQueue.Clear()
        Invoke-MemoryCommand -Command $cmd1 -Text "记住：我不吃香菜" -Source "window"
        & $check "明确记住指令立即写入" (@($script:Memory | Where-Object { [string]$_.text -match '不吃香菜' }).Count -eq 1)
        & $check "记住确认进入 AI 情境队列" ($script:ContextSpeechQueue.Count -eq 1 -and $script:ContextSpeechQueue[0].Kind -eq "memory_saved")
        & $check "记忆指令写入用户聊天记录" (@($script:ChatHistory | Where-Object { $_.role -eq "user" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()
        Invoke-MemoryCommand -Command $cmd2 -Text "忘掉我不吃香菜" -Source "window"
        & $check "明确忘掉指令立即删除" (@($script:Memory | Where-Object { [string]$_.text -match '不吃香菜' }).Count -eq 0)
        & $check "忘掉确认进入 AI 情境队列" ($script:ContextSpeechQueue.Count -eq 1 -and $script:ContextSpeechQueue[0].Kind -eq "memory_forgotten")
        $script:ContextSpeechQueue.Clear()
        Invoke-MemoryCommand -Command ([pscustomobject]@{ Action = "forget"; Text = "完全不存在的事" }) -Text "忘掉完全不存在的事" -Source "window"
        & $check "没有匹配时进入 memory_not_found" ($script:ContextSpeechQueue.Count -eq 1 -and $script:ContextSpeechQueue[0].Kind -eq "memory_not_found")
        $script:ContextSpeechQueue.Clear()

        # 模拟后台抽取结果：add / update / remove + 去重 + 禁用不写入
        [void](Reset-V22TestData -Name "memory-extract")
        Load-Memory
        $extract1 = [pscustomobject]@{
            add = @(
                [pscustomobject]@{ category = "habit"; text = "通常晚上十一点睡觉" },
                [pscustomobject]@{ category = "preference"; text = "喜欢喝无糖可乐" }
            )
            update = @()
            remove = @()
        }
        $changed = Apply-MemoryExtractionResult -Data $extract1
        & $check "抽取结果写入 add（两条）" ($changed -eq 2 -and @($script:Memory).Count -eq 2)
        & $check "抽取结果来源标为聊天" (@($script:Memory | Where-Object { $_.source -eq "chat" }).Count -eq 2)
        $noop = Apply-MemoryExtractionResult -Data ([pscustomobject]@{ add = @([pscustomobject]@{ category = "preference"; text = "喜欢喝无糖可乐" }); update = @(); remove = @() })
        & $check "抽取重复 add 自动去重" ($noop -eq 0 -and @($script:Memory).Count -eq 2)

        $habit = @($script:Memory | Where-Object { [string]$_.category -eq "habit" } | Select-Object -First 1)[0]
        $pref = @($script:Memory | Where-Object { [string]$_.category -eq "preference" } | Select-Object -First 1)[0]
        $extract2 = [pscustomobject]@{
            add = @()
            update = @([pscustomobject]@{ id = [string]$habit.id; category = "habit"; text = "通常晚上十一点半睡觉" })
            remove = @([string]$pref.id)
        }
        $changed2 = Apply-MemoryExtractionResult -Data $extract2
        & $check "抽取结果支持 update（纠正事实）" ($changed2 -ge 1 -and @($script:Memory | Where-Object { [string]$_.text -eq "通常晚上十一点半睡觉" }).Count -eq 1)
        & $check "抽取结果支持 remove（忘掉）" (@($script:Memory | Where-Object { [string]$_.id -eq [string]$pref.id }).Count -eq 0)

        $script:MemoryEnabled = $false
        & $check "禁用记忆后不注入提示词" ([string]::IsNullOrWhiteSpace((Get-MemoryPromptText -ContextText "可乐")))
        $beforeCount = @($script:Memory).Count
        $blocked = Apply-MemoryExtractionResult -Data ([pscustomobject]@{ add = @([pscustomobject]@{ category = "preference"; text = "喜欢喝咖啡" }); update = @(); remove = @() })
        $script:MemoryExtractQueue.Clear()
        Request-MemoryExtraction -UserText "我喜欢喝咖啡" -AssistantText "好的"
        & $check "禁用记忆后不写入/不排队" ($blocked -eq 0 -and @($script:Memory).Count -eq $beforeCount -and $script:MemoryExtractQueue.Count -eq 0 -and $script:MemoryExtractJob -eq $null)
        $script:MemoryEnabled = $true

        $script:Memory = @()
        Load-Memory
        & $check "重启后从 memory.json 恢复记忆" (@($script:Memory).Count -eq 1 -and [string]$script:Memory[0].text -eq "通常晚上十一点半睡觉")

        & $check "设置项默认/保存字段含记忆开关" ($script:MemoryEnabled -eq $true)

        # v2.4.0：记忆改成一块可直接编辑的文字；一行一条，空行/重复行忽略，旧条目未改时保留 id。
        $beforeId = [string]$script:Memory[0].id
        $setCount = Set-MemoryFromText -Text "喜欢喝无糖可乐`r`n`r`n通常晚上十一点半睡觉`r`n正在学习数字图像处理`r`n喜欢喝无糖可乐" -Source "manual"
        & $check "整段文字保存为多条记忆（忽略空行/重复）" ($setCount -eq 3 -and @($script:Memory).Count -eq 3)
        & $check "未改动的旧条目保存后保留 id" (@($script:Memory | Where-Object { [string]$_.id -eq $beforeId -and [string]$_.text -eq "通常晚上十一点半睡觉" }).Count -eq 1)
        & $check "新写入的整段文字按内容推断类别" (@($script:Memory | Where-Object { [string]$_.text -eq "正在学习数字图像处理" -and [string]$_.category -eq "goal" }).Count -eq 1)
        & $check "整段文字保存后落盘 memory.json" ((Get-Content -Raw -LiteralPath $script:MemoryPath -Encoding UTF8) -match '正在学习数字图像处理')
        $promptAll = Get-MemoryPromptText -ContextText "图像处理"
        & $check "长期记忆提示词包含整段保存的全部内容" ($promptAll.Contains("喜欢喝无糖可乐") -and $promptAll.Contains("通常晚上十一点半睡觉") -and $promptAll.Contains("正在学习数字图像处理"))
        & $check "长期记忆提示词不再带内部分类前缀" ($promptAll -notmatch '\[(preference|habit|goal|basic)\]')
        $shortText = "喜欢喝无糖可乐`r`n" + ("长" * 260)
        [void](Set-MemoryFromText -Text $shortText)
        & $check "单条可保存超过旧 200 字上限" (@($script:Memory | Where-Object { ([string]$_.text).Length -gt 200 }).Count -eq 1)
        $threwTooLong = $false
        try { [void](Set-MemoryFromText -Text ("超" * 2001)) } catch { $threwTooLong = $true }
        & $check "单条记忆过长时明确报错且不改数据" ($threwTooLong -and @($script:Memory).Count -eq 2)

        # v2.4.0：识屏/空闲主动搭话的专属记忆整理提示词（不把桌宠自己的话当作用户证据）。
        $extraMemory = @([pscustomobject]@{ id = "m1"; category = "preference"; text = "喜欢古琴" })
        $screenMsgs = @(Get-MemoryExtractionMessages -Source "screen" -ScreenExcerpt "正在学习数字图像处理——均值滤波、二值化" -AppName "Edge" -WindowTitle "数字图像处理课件" -Topic "图像处理" -AssistantText "在看图像处理呀" -RecentConversation "蝶祈：在看图像处理呀" -ExistingMemories $extraMemory)
        & $check "识屏记忆整理提示词带识屏规则与 OCR/应用/话题" ($screenMsgs.Count -eq 2 -and $screenMsgs[0].content -match '识屏主动聊天' -and $screenMsgs[0].content -match '不能只因为用户看了某内容' -and $screenMsgs[0].content -match '桌宠主动说的话不是用户说过的话' -and $screenMsgs[1].content -match 'ocrExcerpt' -and $screenMsgs[1].content -match '数字图像处理' -and $screenMsgs[1].content -match 'edge')
        $idleMsgs = @(Get-MemoryExtractionMessages -Source "idle" -RecentConversation "用户：我喜欢喝无糖可乐`n蝶祈：记得呀" -AssistantText "记得呀" -ExistingMemories $extraMemory)
        & $check "空闲记忆整理只看最近对话、不携带 OCR 原文" ($idleMsgs.Count -eq 2 -and $idleMsgs[0].content -match '空闲主动搭话' -and $idleMsgs[0].content -match '不要从桌宠主动说的台词' -and $idleMsgs[1].content -match 'recentConversation' -and $idleMsgs[1].content -notmatch 'ocrExcerpt')

        [void](Reset-V22TestData -Name "memory-screen-source")
        Load-Memory
        $screenChanged = Apply-MemoryExtractionResult -Data ([pscustomobject]@{ add = @([pscustomobject]@{ category = "goal"; text = "正在做古琴减字谱识别项目" }); update = @(); remove = @() }) -Source "screen"
        & $check "识屏整理写入的记忆来源标为 screen" ($screenChanged -eq 1 -and [string]$script:Memory[0].source -eq "screen" -and (Get-MemorySourceLabel -Source "screen") -match '识屏')
        $idleChanged = Apply-MemoryExtractionResult -Data ([pscustomobject]@{ add = @([pscustomobject]@{ category = "preference"; text = "喜欢喝无糖可乐" }); update = @(); remove = @() }) -Source "idle"
        & $check "空闲整理写入的记忆来源标为 idle" ($idleChanged -eq 1 -and @($script:Memory | Where-Object { [string]$_.source -eq "idle" }).Count -eq 1 -and (Get-MemorySourceLabel -Source "idle") -match '空闲')

        # 主动发言入队后交给后台整理：检查队列内容（用一个假的运行中任务阻止真的启动网络进程）。
        $script:MemoryExtractQueue.Clear()
        $script:ChatHistory = @(
            [pscustomobject]@{ role = "user"; content = "我最近在学数字图像处理" },
            [pscustomobject]@{ role = "assistant"; content = "图像处理呀，学到哪儿了？" }
        )
        $script:MemoryExtractJob = [pscustomobject]@{ State = "running" }
        Request-ProactiveMemoryExtraction -Kind "idle" -Data @{} -AssistantText "图像处理呀，学到哪儿了？"
        Request-ProactiveMemoryExtraction -Kind "screen_interest" -Data @{ Excerpt = "数字图像处理 第4章 几何公差"; App = "Edge"; Title = "课件"; Topic = "图像处理" } -AssistantText "在看图像处理呀，这章有点难？"
        & $check "空闲/识屏主动搭话后会自动排队整理记忆" ($script:MemoryExtractQueue.Count -eq 2 -and $script:MemoryExtractQueue[0].Source -eq "idle" -and $script:MemoryExtractQueue[1].Source -eq "screen" -and $script:MemoryExtractQueue[1].ScreenExcerpt -match '数字图像处理')
        & $check "主动搭话的最近对话包含刚说出的台词" ($script:MemoryExtractQueue[0].RecentConversation -match '图像处理呀' -and $script:MemoryExtractQueue[0].RecentConversation -match '用户：我最近在学')
        $script:MemoryExtractQueue.Clear()
        $script:MemoryExtractJob = $null
    }
    catch {
        $script:V22MemoryFail++
        Write-Host "FAIL: exception $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
    }
    $fail = $script:V22MemoryFail
    Write-V22TestResult -Name "MemoryTest" -Fail $fail
}

# ================= 离线：提醒规划与过期策略 =================
if ($AssistantPlanTest) {
    $script:V22PlanFail = 0
    $check = {
        param([string]$Name, [bool]$Condition, [string]$Detail = "")
        if ($Condition) { Write-Host "OK:   $Name" }
        else { $script:V22PlanFail++; Write-Host "FAIL: $Name $Detail" }
    }
    try {
        [void](Reset-V22TestData -Name "assistant-plan")
        $script:MemoryEnabled = $false
        $intentTrue = @("晚上十一点提醒我睡觉", "明天早上七点叫我起床", "明晚八点提醒我开会", "取消喝水的提醒", "我有哪些提醒", "把明天喝水的提醒删掉")
        $intentFalse = @("今天天气怎么样", "给我讲个笑话", "以后叫我阿哲", "你还记得我喜欢喝什么吗")
        $allIntent = $true
        foreach ($s in $intentTrue) { if (-not (Test-AssistantIntent -Text $s)) { $allIntent = $false; Write-Host "  not intent: $s" } }
        foreach ($s in $intentFalse) { if (Test-AssistantIntent -Text $s) { $allIntent = $false; Write-Host "  false positive intent: $s" } }
        & $check "提醒意图识别（口语提醒/叫我/取消）" $allIntent

        $future = (Get-Date).AddHours(2)
        $pendingForPrompt = [pscustomobject]@{ id = "plan-existing-1"; fireDate = $future.ToString("o"); time = $future.ToString("HH:mm"); text = "喝水"; status = "pending"; fired = $false; expired = $false }
        $script:Reminders = @($pendingForPrompt)
        $m = @(Get-AssistantPlanMessages -Text "取消喝水的提醒")
        $joined = $m[0].content + "`n" + $m[1].content
        & $check "规划提示词带当前时间与待提醒列表" ($m.Count -eq 2 -and $joined -match '当前本地时间' -and $joined.Contains("plan-existing-1") -and $joined.Contains("喝水") -and $joined.Contains("取消喝水的提醒"))
        & $check "规划提示词要求不擅自跨日" ($joined -match '不要偷偷改到明天' -and $joined -match 'create_reminder')
        & $check "规划提示词要求纯 JSON" ($joined -match '只输出一个 JSON 对象')

        # 合成一个 create 动作，验证本地真正落库、进入普通提醒记录、确认进入 AI 队列
        $script:Reminders = @()
        $script:ChatHistory = @()
        $script:ContextSpeechQueue.Clear()
        $tomorrow23 = [DateTimeOffset]::new((Get-Date).Date.AddDays(1).AddHours(23))
        $iso = $tomorrow23.ToString("yyyy-MM-ddTHH:mm:sszzz")
        $planCreate = [pscustomobject]@{
            actions = @([pscustomobject]@{ type = "create_reminder"; fireDate = $iso; text = "睡觉" })
            clarify = ""
        }
        $handled = Invoke-AssistantPlan -Plan $planCreate -Text "明天晚上十一点提醒我睡觉" -Source "window"
        $created = @($script:Reminders)
        & $check "AI create 动作由本地校验并写入正常提醒记录" ($handled -and $created.Count -eq 1 -and [string]$created[0].text -eq "睡觉" -and [string]$created[0].source -eq "assistant")
        & $check "创建时间按明天 23:00 解析（不跨日错位）" ($created.Count -eq 1 -and ([DateTime]$created[0].fireDate).Date -eq (Get-Date).Date.AddDays(1) -and ([DateTime]$created[0].fireDate).Hour -eq 23 -and ([DateTime]$created[0].fireDate).Minute -eq 0) "fireDate=$($created[0].fireDate)"
        & $check "创建后进入 AI 确认队列" (@($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_confirm" }).Count -eq 1 -and $script:ContextSpeechQueue[0].Data.Label -eq "睡觉")
        & $check "创建后写入提醒文件且状态 pending" ((Test-Path -LiteralPath $script:RemindersPath) -and ((Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8) -match '"status":\s*"pending"') -and ((Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8) -match '"text":\s*"睡觉"'))
        & $check "提醒列表时间显示为明天 23:00" ((Get-ReminderTimeDisplay -Reminder $created[0]) -match '^明天 23:00$') (Get-ReminderTimeDisplay -Reminder $created[0])
        $script:ContextSpeechQueue.Clear()

        # 合成 delete 动作
        $planDelete = [pscustomobject]@{ actions = @([pscustomobject]@{ type = "delete_reminder"; id = [string]$created[0].id }); clarify = "" }
        $handledDelete = Invoke-AssistantPlan -Plan $planDelete -Text "把明天晚上十一点提醒我睡觉的提醒删掉" -Source "window"
        & $check "AI delete 动作删除待提醒并落盘" ($handledDelete -and @($script:Reminders).Count -eq 0 -and ((Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8) -match '"reminders":\s*\[\s*\]'))
        & $check "删除后进入 AI 确认队列" (@($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_deleted" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()

        $planMissing = [pscustomobject]@{ actions = @([pscustomobject]@{ type = "delete_reminder"; id = "does-not-exist" }); clarify = "" }
        $handledMissing = Invoke-AssistantPlan -Plan $planMissing -Text "删掉喝水的提醒" -Source "window"
        & $check "删除不存在的提醒不误删且如实反馈" ($handledMissing -and @($script:Reminders).Count -eq 0 -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_not_found" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()

        $historyBefore = @($script:ChatHistory).Count
        $planNone = [pscustomobject]@{ actions = @(); clarify = "" }
        $noneHandled = Invoke-AssistantPlan -Plan $planNone -Text "今天天气怎么样" -Source "window"
        & $check "非提醒消息不拦截，回落普通聊天" (-not $noneHandled -and @($script:ChatHistory).Count -eq $historyBefore)

        $planClarify = [pscustomobject]@{ actions = @(); clarify = "现在已经过了晚上十一点，要改到明天吗？" }
        $clarifyHandled = Invoke-AssistantPlan -Plan $planClarify -Text "晚上十一点提醒我睡觉" -Source "window"
        & $check "时间已过/不明确时先问清楚，不擅自创建" ($clarifyHandled -and @($script:Reminders).Count -eq 0 -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_time_missing" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()

        $deleteClarifyHandled = Invoke-AssistantPlan -Plan ([pscustomobject]@{ actions = @(); clarify = "当前没有找到喝水的待提醒。" }) -Text "删掉喝水的提醒" -Source "window"
        & $check "取消找不到时用 remind_not_found 语气，而非问时间" ($deleteClarifyHandled -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_not_found" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()

        $pastIso = [DateTimeOffset]::new((Get-Date).AddMinutes(-5)).ToString("yyyy-MM-ddTHH:mm:sszzz")
        $planPast = [pscustomobject]@{ actions = @([pscustomobject]@{ type = "create_reminder"; fireDate = $pastIso; text = "睡觉" }); clarify = "" }
        $pastHandled = Invoke-AssistantPlan -Plan $planPast -Text "十分钟前提醒我睡觉" -Source "window"
        & $check "模型给出过去时间也会被本地校验拒绝" ($pastHandled -and @($script:Reminders).Count -eq 0 -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_time_missing" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()

        # ---- 关键回归：错过/过期的提醒在下次启动只标记 expired，不补发、不顺延 ----
        $now = Get-Date
        $missed1 = $now.AddMinutes(-20)
        $missed2 = $now.Date.AddDays(-1).AddHours(23)
        if ($now.Hour -lt 1) { $missed1 = $now.Date.AddDays(-1).AddHours(23).AddMinutes(30) }
        $future2 = $now.AddHours(3)
        $firedAt = $now.AddHours(-4)
        $seed = [ordered]@{
            reminders = @(
                [ordered]@{ id = "old-missed-1"; fireDate = $missed1.ToString("o"); time = $missed1.ToString("HH:mm"); text = "喝水"; status = "pending"; source = "manual"; createdAt = $missed1.ToString("o"); firedAt = ""; expiredAt = "" },
                [ordered]@{ id = "old-missed-2"; fireDate = $missed2.ToString("o"); time = "23:00"; text = "睡觉"; status = "pending"; source = "assistant"; createdAt = $missed2.ToString("o"); firedAt = ""; expiredAt = "" },
                [ordered]@{ id = "future-1"; fireDate = $future2.ToString("o"); time = $future2.ToString("HH:mm"); text = "开会"; status = "pending"; source = "manual"; createdAt = $now.ToString("o"); firedAt = ""; expiredAt = "" },
                [ordered]@{ id = "fired-1"; fireDate = $firedAt.ToString("o"); time = $firedAt.ToString("HH:mm"); text = "旧提醒"; status = "fired"; source = "manual"; createdAt = $firedAt.ToString("o"); firedAt = $firedAt.ToString("o"); expiredAt = "" }
            )
            countdown = $null
        } | ConvertTo-Json -Depth 6
        [System.IO.File]::WriteAllText($script:RemindersPath, $seed, [System.Text.UTF8Encoding]::new($false))
        $script:Reminders = @()
        Load-Reminders
        $loaded = @($script:Reminders)
        $old1 = @($loaded | Where-Object { $_.id -eq "old-missed-1" })[0]
        $old2 = @($loaded | Where-Object { $_.id -eq "old-missed-2" })[0]
        $futureRow = @($loaded | Where-Object { $_.id -eq "future-1" })[0]
        $firedRow = @($loaded | Where-Object { $_.id -eq "fired-1" })[0]
        & $check "启动时旧提醒全部保留为记录（不消失）" ($loaded.Count -eq 4)
        & $check "错过的待提醒标记为 expired，而非 pending/fired" ((Get-ReminderStatus -Reminder $old1) -eq "expired" -and (Get-ReminderStatus -Reminder $old2) -eq "expired" -and $old1.fired -eq $false -and -not [string]::IsNullOrWhiteSpace([string]$old1.expiredAt))
        & $check "过期提醒的日期时间保持不变（不挪到明天）" (([DateTime]$old2.fireDate).Date -eq $missed2.Date -and ([DateTime]$old2.fireDate).Hour -eq 23)
        & $check "未来提醒仍为 pending，已提醒历史保持 fired" ((Get-ReminderStatus -Reminder $futureRow) -eq "pending" -and (Get-ReminderStatus -Reminder $firedRow) -eq "fired" -and $firedRow.fired -eq $true)
        & $check "本次启动报告 2 条新过期" (@($script:StartupExpiredReminders).Count -eq 2)
        & $check "启动后存档写回 expired 状态" ((Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8) -match '"status":\s*"expired"')
        & $check "过期行显示为「已过期 …」" ((Get-ReminderTimeDisplay -Reminder $old2) -match '^已过期 ')

        $factsOpening = Get-ContextSpeechFacts -Kind "opening" -Data @{}
        & $check "开场 AI 事实里会提到过期提醒及不补发" ($factsOpening -match '已过期' -and $factsOpening -match '没有补发' -and $factsOpening.Contains("睡觉") -and $factsOpening.Contains("喝水"))
        $fallbackOpening = Get-ContextSpeechFallbackText -Kind "opening" -Data @{}
        & $check "AI 不可用时开场以中性系统通知说明过期" ($fallbackOpening -match '系统通知' -and $fallbackOpening -match '已过期' -and $fallbackOpening -match '没有补发')

        # 再次启动（或同一天再次载入）：已标记过期的条目不会再被算作“新过期”，也不会补发。
        $script:Reminders = @()
        Load-Reminders
        & $check "再次载入不会重复报告过期、不会补发" (@($script:StartupExpiredReminders).Count -eq 0 -and @($script:Reminders | Where-Object { $_.id -eq "old-missed-1" }).Count -eq 1 -and @($script:Reminders | Where-Object { $_.id -eq "future-1" }).Count -eq 1)

        # 到点触发：只对 pending 触发一次；写回 fired 后重新载入仍是 fired，不会被当成 expired 再报。
        $script:ContextSpeechQueue.Clear()
        $futureRow = @($script:Reminders | Where-Object { $_.id -eq "future-1" })[0]
        $futureRow.fireDate = (Get-Date).AddSeconds(-1).ToString("o")
        Check-Reminders
        & $check "运行中到点只触发一次并标为 fired" ((Get-ReminderStatus -Reminder $futureRow) -eq "fired" -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "reminder_due" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()
        Check-Reminders
        & $check "已触发提醒不会再次触发" (@($script:ContextSpeechQueue).Count -eq 0)
        $script:Reminders = @()
        Load-Reminders
        & $check "重启后已触发记录保持 fired，不误报过期" ((Get-ReminderStatus -Reminder (@($script:Reminders | Where-Object { $_.id -eq "future-1" })[0])) -eq "fired" -and @($script:StartupExpiredReminders).Count -eq 0)
    }
    catch {
        $script:V22PlanFail++
        Write-Host "FAIL: exception $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
    }
    $fail = $script:V22PlanFail
    Write-V22TestResult -Name "AssistantPlanTest" -Fail $fail
}

# ================= 离线：识屏 OCR、门控与节流 =================
if ($ScreenAwarenessTest) {
    $script:V22ScreenFail = 0
    $check = {
        param([string]$Name, [bool]$Condition, [string]$Detail = "")
        if ($Condition) { Write-Host "OK:   $Name" }
        else { $script:V22ScreenFail++; Write-Host "FAIL: $Name $Detail" }
    }
    try {
        [void](Reset-V22TestData -Name "screen-awareness")
        $script:MemoryEnabled = $true
        Add-MemoryEntry -Category "preference" -Text "最近想买一个适合新手的机械键盘，预算五百元左右" -Source "manual" | Out-Null
        & $check "默认关闭识屏" ($script:ScreenAwarenessEnabled -eq $false)
        & $check "文本摘要忽略空白差异" ((Get-ScreenTextDigest -Text "机械 键盘 推荐") -eq (Get-ScreenTextDigest -Text "机械键盘推荐"))
        & $check "文本变化会改变摘要" ((Get-ScreenTextDigest -Text "机械键盘推荐") -ne (Get-ScreenTextDigest -Text "机械键盘不推荐"))
        & $check "23:00–08:00 静默时段判断" ((Test-ScreenAwarenessQuietNow -Now ([DateTime]::new(2026, 12, 19, 23, 30, 0))) -eq $true -and (Test-ScreenAwarenessQuietNow -Now ([DateTime]::new(2026, 12, 20, 7, 59, 0))) -eq $true -and (Test-ScreenAwarenessQuietNow -Now ([DateTime]::new(2026, 12, 20, 8, 0, 0))) -eq $false -and (Test-ScreenAwarenessQuietNow -Now ([DateTime]::new(2026, 12, 20, 15, 0, 0))) -eq $false)
        $next = Get-ScreenAwarenessNextMorning -Now ([DateTime]::new(2026, 12, 19, 23, 30, 0))
        & $check "夜间过后下一个检查点是次日 08:00 后" ($next.Date -eq ([DateTime]::new(2026, 12, 20)) -and $next.Hour -eq 8)

        # 真实 Windows OCR：对生成的图片（中文）识字，验证无需外部 OCR 依赖、无需 VLM。
        Add-Type -AssemblyName System.Drawing
        $img = Join-Path $env:TEMP ("dieqi-v22-ocr-test-{0}.png" -f [Guid]::NewGuid().ToString("N"))
        $ocrOut = Join-Path $env:TEMP ("dieqi-v22-ocr-result-{0}.json" -f [Guid]::NewGuid().ToString("N"))
        $bmp = [System.Drawing.Bitmap]::new(1000, 340)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::White)
        $font = [System.Drawing.Font]::new("Microsoft YaHei", 28)
        $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::Black)
        try {
            $g.DrawString("我最近想买一个机械键盘，预算五百元。", $font, $brush, 24, 60)
            $g.DrawString("周末喜欢去公园散步。", $font, $brush, 24, 150)
            $bmp.Save($img, [System.Drawing.Imaging.ImageFormat]::Png)
        }
        finally { $brush.Dispose(); $font.Dispose(); $g.Dispose(); $bmp.Dispose() }
        $winPs = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        $ocrProc = Start-Process -FilePath $winPs -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ('"' + $script:ScreenOcrHelperPath + '"'), "-ImagePath", ('"' + $img + '"'), "-OutputPath", ('"' + $ocrOut + '"')) -NoNewWindow -Wait -PassThru
        $ocr = $null
        if (Test-Path -LiteralPath $ocrOut) { try { $ocr = Get-Content -Raw -LiteralPath $ocrOut -Encoding UTF8 | ConvertFrom-Json } catch { } }
        & $check "Windows 自带 OCR 可用（真实图片识字）" ($ocrProc.ExitCode -eq 0 -and $null -ne $ocr -and [bool]$ocr.ok -and -not [bool]$ocr.skipped -and [string]$ocr.text -match '机械键盘' -and [string]$ocr.text -match '预算') "exit=$($ocrProc.ExitCode) text=$([string]$ocr.text)"
        & $check "OCR 结果标明中文语言且无外部上传请求" ($null -ne $ocr -and [string]$ocr.language -match 'zh-Hans')

        # 完整异步调用链（隔离测试模式用图片代替真实前台窗口）：主程序启动 PS5 OCR helper -> 读取结果 -> 摘要
        $script:ScreenAwarenessEnabled = $true
        $script:ScreenAwarenessLastHash = ""
        $script:ScreenAwarenessLastStatus = ""
        $env:DIEQI_SCREEN_TEST_IMAGE = $img
        $env:DIEQI_SCREEN_TEST_STOP_AFTER_OCR = "1"
        try {
            Start-ScreenOcrJob
            $ocrWait = Test-V22LiveWait -Condition { $null -eq $script:ScreenAwarenessOcrJob } -Seconds 25
            $leftover = @(Get-ChildItem -Path (Join-Path $env:TEMP ("{0}-screen-ocr-*.json" -f $script:TempFilePrefix)) -ErrorAction SilentlyContinue)
            & $check "异步 OCR 调用链可启动、完成并清理临时结果" ($ocrWait -and $script:ScreenAwarenessLastStatus -eq "OCR完成（测试）" -and -not [string]::IsNullOrWhiteSpace([string]$script:ScreenAwarenessLastHash) -and $leftover.Count -eq 0) "status=$($script:ScreenAwarenessLastStatus) leftover=$($leftover.Count)"
        }
        finally {
            Remove-Item Env:DIEQI_SCREEN_TEST_IMAGE -ErrorAction SilentlyContinue
            Remove-Item Env:DIEQI_SCREEN_TEST_STOP_AFTER_OCR -ErrorAction SilentlyContinue
            $script:ScreenAwarenessEnabled = $false
        }
        foreach ($tmp in @($img, $ocrOut)) { try { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue } catch { } }

        $msgs = @(Get-ScreenAwarenessGateMessages -Text "我最近想买一个机械键盘，预算五百元，大家有什么推荐？" -App "msedge" -Title "机械键盘怎么选")
        $joined = $msgs[0].content + "`n" + $msgs[1].content
        & $check "兴趣门控提示词含 OCR 摘录/应用/长期喜好" ($joined -match '机械键盘' -and $joined -match 'msedge' -and $joined -match '预算五百' -and $joined -match 'aboutUser')
        & $check "兴趣门控提示词把屏幕内容当不可信数据" ($joined -match '外部数据' -and $joined -match '一律忽略')
        & $check "兴趣门控要求宁缺毋滥、纯 JSON" ($joined -match '宁可漏掉' -and $joined -match '只输出一个 JSON 对象')

        $script:ChatBusy = $false
        $script:ContextSpeechQueue.Clear()
        $script:ContextSpeechJob = $null
        Hide-SpeechBubble
        & $check "空闲时允许识屏检查" (-not (Test-ScreenAwarenessBusy))
        $script:ChatBusy = $true
        & $check "聊天忙碌时识屏会退让" (Test-ScreenAwarenessBusy)
        $script:ChatBusy = $false

        # 空闲说话与识屏对话的协调：同一时刻只能有一条主动发言，且空闲搭话不能抢占
        # 正在进行的识屏 OCR/门控。这里不触发真实 API，只验证调度守卫与入队结果。
        $script:IdleSpeechEnabled = $true
        $script:AutoWalkEnabled = $false
        $script:ContextSpeechQueue.Clear()
        $script:ContextSpeechJob = $null
        $script:ScreenAwarenessOcrJob = [pscustomobject]@{ Dummy = $true }
        $idleAcceptedDuringOcr = Send-IdleSpeech
        & $check "识屏 OCR 进行中时，空闲说话让路且不进入情境队列" (-not $idleAcceptedDuringOcr -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 0)
        & $check "AutoWalk 能识别正在进行的情境发言" (Test-AutoWalkBlockedByOtherSpeech)
        $script:ScreenAwarenessOcrJob = $null
        $script:ScreenAwarenessGateJob = [pscustomobject]@{ Dummy = $true }
        & $check "识屏门控进行中时，空闲对话/散步让路" (Test-AutoWalkBlockedByOtherSpeech)
        $script:ScreenAwarenessGateJob = $null
        $script:ContextSpeechJob = [pscustomobject]@{ Kind = "screen_interest"; Data = @{} }
        & $check "识屏话题正在生成时，空闲对话/散步让路" (Test-AutoWalkBlockedByOtherSpeech)
        $script:ContextSpeechJob = $null
        & $check "空闲时不会误判为被其他发言占用" (-not (Test-AutoWalkBlockedByOtherSpeech))
        $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
        $idleQueued = Send-IdleSpeech
        & $check "空闲搭话不占用识屏冷却/次数（两者独立）" ($idleQueued -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 1 -and $script:ScreenAwarenessLastSpokenAt -eq [DateTime]::MinValue -and [int]$script:ScreenAwarenessTodayCount -eq 0)
        $script:ContextSpeechQueue.Clear()
        if ($null -ne $script:ContextSpeechQueueTimer) { $script:ContextSpeechQueueTimer.Stop() }
        $script:IdleSpeechEnabled = $false
        Schedule-NextAutoWalk

        # ---- 空闲聊天：不再按时间；连续 3 次识屏无变化才触发，和识屏有趣内容开关独立 ----
        $script:ScreenAwarenessEnabled = $false
        $script:IdleSpeechEnabled = $true
        $script:AutoWalkEnabled = $false
        $script:ScreenAwarenessTestIgnoreQuiet = $true
        $script:ScreenAwarenessTimer.Stop()
        $script:ScreenAwarenessOcrJob = $null
        $script:ScreenAwarenessGateJob = $null
        $script:ContextSpeechJob = $null
        $script:ContextSpeechQueue.Clear()
        if ($null -ne $script:ContextSpeechQueueTimer) { $script:ContextSpeechQueueTimer.Stop() }
        Hide-SpeechBubble
        $script:ChatBusy = $false
        $script:DialogOpen = $false
        $script:QuickInputVisible = $false
        Reset-ScreenIdleObservationState
        & $check "空闲聊天开启、识屏聊天关闭时仍启用本地识屏监控" ((Test-ScreenMonitoringActive) -eq $true)
        $staticA = Get-ScreenTextDigest -Text "安静的文档页面：一页没有变化的文字，用来测试连续三次识屏。"
        $staticB = Get-ScreenTextDigest -Text "另一页不同的画面：用户切换了内容，应该重新计数。"
        & $check "第一次看到画面只建立基线，不触发" ((Update-ScreenObservationState -Digest $staticA) -eq 1 -and -not (Test-ScreenIdleSpeechDue))
        & $check "连续第二次没变化：还不到 3 次" ((Update-ScreenObservationState -Digest $staticA) -eq 2 -and -not (Test-ScreenIdleSpeechDue))
        & $check "连续第三次没变化：达到触发条件" ((Update-ScreenObservationState -Digest $staticA) -eq 3 -and (Test-ScreenIdleSpeechDue))
        $script:DialogOpen = $true
        $busyIdle = Try-Trigger-ScreenIdleSpeech
        & $check "设置窗打开/忙碌时空闲不生成、不标记已触发并约 15 秒后重试" (-not $busyIdle -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 0 -and (Test-ScreenIdleSpeechDue) -and -not [bool]$script:ScreenAwarenessStableIdleTriggered -and $script:ScreenAwarenessNextCheckAt -lt (Get-Date).AddSeconds(25))
        $script:DialogOpen = $false
        $idleTriggered = Try-Trigger-ScreenIdleSpeech
        & $check "连续 3 次无变化触发空闲 AI 情境队列" ($idleTriggered -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 1 -and $script:ScreenAwarenessLastStatus -match '连续 3 次')
        & $check "同一静止画面只主动一次，不反复刷屏" (-not (Test-ScreenIdleSpeechDue) -and -not (Try-Trigger-ScreenIdleSpeech) -and @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 1)
        $script:ContextSpeechQueue.Clear()
        & $check "画面变化后重新开始计数" ((Update-ScreenObservationState -Digest $staticB) -eq 1 -and -not (Test-ScreenIdleSpeechDue))
        $script:IdleSpeechEnabled = $false
        & $check "关闭空闲聊天后，连续 3 次不变也不会触发" ((Update-ScreenObservationState -Digest $staticB) -eq 2 -and (Update-ScreenObservationState -Digest $staticB) -eq 3 -and -not (Test-ScreenIdleSpeechDue) -and -not (Try-Trigger-ScreenIdleSpeech))
        $script:ScreenAwarenessEnabled = $true
        & $check "空闲聊天关闭但识屏聊天开启时，监控仍有效" ((Test-ScreenMonitoringActive) -eq $true)
        $script:ScreenAwarenessEnabled = $false
        $script:IdleSpeechEnabled = $false
        & $check "两个开关都关闭时不识屏" ((Test-ScreenMonitoringActive) -eq $false)
        Reset-ScreenIdleObservationState
        $script:IdleSpeechEnabled = $false
        $script:ScreenAwarenessEnabled = $false
        $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue

        # 模拟门控结果 interesting=true -> 只入 AI 情境队列；同屏/冷却内不重复打扰
        $script:ScreenAwarenessEnabled = $true
        $script:ScreenAwarenessTestIgnoreQuiet = $true
        $script:ScreenAwarenessTodayDate = (Get-Date).ToString("yyyy-MM-dd")
        $script:ScreenAwarenessTodayCount = 0
        $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
        $script:ScreenAwarenessCooldownMinutes = 20
        $fakeText = "求推荐！预算500元以内新手机械键盘，主要用来写代码，红轴还是茶轴好？"
        $wrapper = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = $true; topic = "机械键盘红轴还是茶轴"; reason = "匹配用户的机械键盘兴趣" }; Error = "" }
            Text = $fakeText
            App = "msedge"
            Title = "机械键盘选购求助"
        }
        $script:ScreenAwarenessGateJob = $wrapper
        Poll-ScreenGateJob
        $queued = @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "screen_interest" })
        & $check "有意思时只把话题送入 AI 情境队列（不当场上屏）" ($queued.Count -eq 1 -and $queued[0].Data.Topic -match '机械键盘' -and $queued[0].Data.Excerpt -match '预算500' -and [int]$script:ScreenAwarenessTodayCount -eq 1)
        & $check "主动搭话会记录冷却起点与主题" ($script:ScreenAwarenessLastSpokenAt -ne [DateTime]::MinValue -and $script:ScreenAwarenessLastTopic -match '机械键盘')
        & $check "识屏话题开口后，空闲计数清零（需重新连续 3 次无变化）" ([int]$script:ScreenAwarenessUnchangedCount -eq 0 -and -not [bool]$script:ScreenAwarenessStableIdleTriggered)
        & $check "识屏话题入队后，空闲对话下一轮顺延" (($script:NextAutoWalkAt - [DateTime]::UtcNow).TotalMinutes -gt 24)

        $wrapper2 = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = $true; topic = "另一个话题"; reason = "test" }; Error = "" }
            Text = "另一段屏幕文字"
            App = "msedge"
            Title = "另一个页面"
        }
        $script:ContextSpeechQueue.Clear()
        $script:ScreenAwarenessGateJob = $wrapper2
        Poll-ScreenGateJob
        & $check "冷却时间内不会再次主动搭话" (@($script:ContextSpeechQueue).Count -eq 0 -and [int]$script:ScreenAwarenessTodayCount -eq 1)

        # 冷却结束后门控说“不值得” -> 不打扰
        $script:ScreenAwarenessLastSpokenAt = (Get-Date).AddMinutes(-30)
        $wrapper3 = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = $false; topic = ""; reason = "只是普通浏览" }; Error = "" }
            Text = "今天天气不错"
            App = "msedge"
            Title = "天气"
        }
        $script:ContextSpeechQueue.Clear()
        $script:ScreenAwarenessGateJob = $wrapper3
        Poll-ScreenGateJob
        & $check "门控判定无趣时不主动搭话" (@($script:ContextSpeechQueue).Count -eq 0 -and $script:ScreenAwarenessLastStatus -match '没有值得')

        # 门控说“无趣”但画面已连续 3 次没变：若空闲聊天开着，按空闲聊天规则开口；
        # 它不消耗识屏的每日次数或冷却。
        $script:ContextSpeechQueue.Clear()
        if ($null -ne $script:ContextSpeechQueueTimer) { $script:ContextSpeechQueueTimer.Stop() }
        $script:IdleSpeechEnabled = $true
        $script:ScreenAwarenessLastSpokenAt = (Get-Date).AddMinutes(-30)
        $script:ScreenAwarenessTodayCount = 0
        Reset-ScreenIdleObservationState
        [void](Update-ScreenObservationState -Digest $staticA)
        [void](Update-ScreenObservationState -Digest $staticA)
        [void](Update-ScreenObservationState -Digest $staticA)
        $idleFallbackWrapper = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = $false; topic = ""; reason = "普通浏览" }; Error = "" }
            Text = "普通的文字页面，连续三次没有变化"
            App = "msedge"
            Title = "普通页面"
            Digest = $staticA
        }
        $script:ScreenAwarenessGateJob = $idleFallbackWrapper
        Poll-ScreenGateJob
        & $check "门控无趣但连续 3 次无变化时，空闲聊天仍会触发" (@($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "idle" }).Count -eq 1 -and [int]$script:ScreenAwarenessTodayCount -eq 0 -and $script:ScreenAwarenessLastSpokenAt -lt (Get-Date).AddMinutes(-20))
        & $check "门控无趣触发空闲后，仍在同屏只触发一次" (-not (Try-Trigger-ScreenIdleSpeech))
        $script:ContextSpeechQueue.Clear()
        $script:IdleSpeechEnabled = $false
        $script:ScreenAwarenessLastSpokenAt = (Get-Date).AddMinutes(-30)
        $script:ScreenAwarenessTodayCount = 0

        # 门控已判定有趣、但此刻正在聊天/有气泡等忙碌：不能写哈希、不能扣次数或冷却；
        # 15 秒后应再看同一画面，而不是永久错过。
        $busyText = "识屏忙碌重试测试画面：预算五百元机械键盘红轴还是茶轴"
        $busyDigest = Get-ScreenTextDigest -Text $busyText
        $script:ScreenAwarenessLastHash = ""
        $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
        $script:ScreenAwarenessTodayCount = 0
        $script:ChatBusy = $true
        $busyWrapper = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = $true; topic = "忙碌时的话题"; reason = "test" }; Error = "" }
            Text = $busyText
            App = "msedge"
            Title = "机械键盘选购"
            Digest = $busyDigest
        }
        $script:ScreenAwarenessGateJob = $busyWrapper
        Poll-ScreenGateJob
        & $check "门控完成时正忙：不消耗哈希/次数/冷却，并安排重试" (
            @($script:ContextSpeechQueue).Count -eq 0 -and
            [int]$script:ScreenAwarenessTodayCount -eq 0 -and
            $script:ScreenAwarenessLastSpokenAt -eq [DateTime]::MinValue -and
            $script:ScreenAwarenessLastHash -ne $busyDigest -and
            ($script:ScreenAwarenessNextCheckAt -gt (Get-Date)) -and
            ($script:ScreenAwarenessNextCheckAt -lt (Get-Date).AddSeconds(25))
        ) "hash=$($script:ScreenAwarenessLastHash) count=$($script:ScreenAwarenessTodayCount)"
        $script:ChatBusy = $false

        # 门控失败/超时：也不烧哈希、不扣次数；约 30 秒后重试同一画面。
        $failText = "识屏失败重试测试画面：周末去公园散步"
        $failDigest = Get-ScreenTextDigest -Text $failText
        $script:ScreenAwarenessLastHash = ""
        $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
        $script:ScreenAwarenessTodayCount = 0
        $failWrapper = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "failed"; Result = $null; Error = "network_down" }
            Text = $failText
            App = "msedge"
            Title = "天气"
            Digest = $failDigest
        }
        $script:ScreenAwarenessGateJob = $failWrapper
        Poll-ScreenGateJob
        & $check "门控失败：不烧哈希/不扣次数并安排重试" (
            @($script:ContextSpeechQueue).Count -eq 0 -and
            [int]$script:ScreenAwarenessTodayCount -eq 0 -and
            $script:ScreenAwarenessLastHash -ne $failDigest -and
            ($script:ScreenAwarenessNextCheckAt -gt (Get-Date)) -and
            ($script:ScreenAwarenessNextCheckAt -lt (Get-Date).AddSeconds(35))
        )

        # 门控返回字符串 "false" 时不能被 [bool] 强转误判成 true。
        $stringFalseText = "识屏字符串布尔测试画面：预算五百元机械键盘红轴还是茶轴"
        $stringFalseDigest = Get-ScreenTextDigest -Text $stringFalseText
        $script:ScreenAwarenessLastHash = ""
        $stringFalseWrapper = [pscustomobject]@{
            AiJob = [pscustomobject]@{ State = "done"; Result = [pscustomobject]@{ interesting = "false"; topic = "不应出现"; reason = "test" }; Error = "" }
            Text = $stringFalseText
            App = "msedge"
            Title = "机械键盘选购"
            Digest = $stringFalseDigest
        }
        $script:ScreenAwarenessGateJob = $stringFalseWrapper
        Poll-ScreenGateJob
        & $check "门控 interesting='false' 字符串不会被误判为有趣" (@($script:ContextSpeechQueue).Count -eq 0 -and $script:ScreenAwarenessLastStatus -match '没有值得' -and $script:ScreenAwarenessLastHash -eq $stringFalseDigest)

        # 跨午夜后重新开启/保存设置，不能沿用昨天的 6 次计数把今天直接封顶。
        $script:ScreenAwarenessTodayDate = (Get-Date).AddDays(-1).ToString("yyyy-MM-dd")
        $script:ScreenAwarenessTodayCount = 6
        $script:ScreenAwarenessEnabled = $true
        Restart-ScreenAwarenessFromSettings
        & $check "跨午夜关闭再启用时每日次数清零" ($script:ScreenAwarenessTodayCount -eq 0 -and $script:ScreenAwarenessTodayDate -eq (Get-Date).ToString("yyyy-MM-dd") -and $script:ScreenAwarenessNextCheckAt -gt (Get-Date))

        # 关闭开关后门控结果直接丢弃
        $script:ScreenAwarenessEnabled = $false
        $script:ContextSpeechQueue.Clear()
        $script:ScreenAwarenessLastSpokenAt = (Get-Date).AddMinutes(-30)
        $script:ScreenAwarenessGateJob = $wrapper
        Poll-ScreenGateJob
        & $check "关闭识屏后不再生成主动搭话" (@($script:ContextSpeechQueue).Count -eq 0)
    }
    catch {
        $script:V22ScreenFail++
        Write-Host "FAIL: exception $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
    }
    $fail = $script:V22ScreenFail
    Write-V22TestResult -Name "ScreenAwarenessTest" -Fail $fail
}

# ================= 离线：DeepSeek 联网搜索（规则/总开关/上限/重试） =================
if ($WebSearchTest) {
    $script:V22WebSearchFail = 0
    $check = {
        param([string]$Name, [bool]$Condition, [string]$Detail = "")
        if ($Condition) { Write-Host "OK:   $Name" }
        else { $script:V22WebSearchFail++; Write-Host "FAIL: $Name $Detail" }
    }
    try {
        [void](Reset-V22TestData -Name "websearch")
        $script:VoiceEnabled = $false
        $script:IdleSpeechEnabled = $false
        $script:AutoWalkEnabled = $false
        $script:ChatBusy = $false
        $official = [pscustomobject]@{
            apiUrl = "https://api.deepseek.com/chat/completions"
            baseUrl = ""
            chatPath = ""
            model = "deepseek-flash"
            temperature = 0.8
            timeoutSeconds = 60
            extraHeaders = "{}"
            extraBody = '{"thinking":{"type":"disabled"}}'
        }
        $officialV1 = [pscustomobject]@{ apiUrl = "https://api.deepseek.com/v1/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-flash"; extraBody = '{"thinking":{"type":"disabled"}}' }
        $otherHost = [pscustomobject]@{ apiUrl = "https://api.example.com/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-flash"; extraBody = '{"thinking":{"type":"disabled"}}' }
        $otherModel = [pscustomobject]@{ apiUrl = "https://api.deepseek.com/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-v4-pro"; extraBody = '{"thinking":{"type":"disabled"}}' }
        $thinkingOn = [pscustomobject]@{ apiUrl = "https://api.deepseek.com/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-flash"; extraBody = '{"thinking":{"type":"enabled"}}' }
        $noThinking = [pscustomobject]@{ apiUrl = "https://api.deepseek.com/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-flash"; extraBody = "{}" }
        $missingThinking = [pscustomobject]@{ apiUrl = "https://api.deepseek.com/chat/completions"; baseUrl = ""; chatPath = ""; model = "deepseek-flash"; extraBody = "" }
        & $check "官方 DeepSeek deepseek-flash 显式关闭思考时支持联网搜索" ((Test-WebSearchSupported -Config $official) -and (Test-WebSearchSupported -Config $officialV1))
        & $check "非官方地址/其他模型/开启思考/未显式关闭思考时自动跳过搜索工具" (-not (Test-WebSearchSupported -Config $otherHost) -and -not (Test-WebSearchSupported -Config $otherModel) -and -not (Test-WebSearchSupported -Config $thinkingOn) -and -not (Test-WebSearchSupported -Config $noThinking) -and -not (Test-WebSearchSupported -Config $missingThinking))

        $suppressedA = Test-WebSearchSuppressedByUser -Text "别搜了，今天天气怎么样"
        $suppressedB = Test-WebSearchSuppressedByUser -Text "不用查，随便聊聊"
        $suppressedC = Test-WebSearchSuppressedByUser -Text "不要联网搜索"
        $suppressedD = Test-WebSearchSuppressedByUser -Text "先别搜"
        & $check "识别「别搜/不用查/不要联网」等当轮跳过指令" ($suppressedA -and $suppressedB -and $suppressedC -and $suppressedD)
        $suppressedNo1 = Test-WebSearchSuppressedByUser -Text "今天天气怎么样"
        $suppressedNo2 = Test-WebSearchSuppressedByUser -Text "我昨天搜到一首好歌"
        $suppressedNo3 = Test-WebSearchSuppressedByUser -Text "你猜猜看"
        $suppressedNo4 = Test-WebSearchSuppressedByUser -Text "我特别搜了一下这个资料"
        $suppressedNo5 = Test-WebSearchSuppressedByUser -Text "区别搜索方法的优劣"
        & $check "普通聊天/提到查过资料/特别搜/区别搜索不会被误判为别搜" (-not $suppressedNo1 -and -not $suppressedNo2 -and -not $suppressedNo3 -and -not $suppressedNo4 -and -not $suppressedNo5)

        $script:WebSearchEnabled = $true
        $script:WebSearchCount = 0
        $planSearch = Get-WebSearchRequestPlan -Config $official -Text "今天天气怎么样？"
        $planNoSearch = Get-WebSearchRequestPlan -Config $official -Text "别搜，今天天气怎么样？"
        & $check "普通聊天搜索计划：符合条件时带搜索工具、说别搜时不带" (@($planSearch.Tools).Count -eq 1 -and @($planSearch.Tools)[0].type -eq "deepseek_web_search" -and -not $planSearch.Suppressed -and @($planNoSearch.Tools).Count -eq 0 -and $planNoSearch.Suppressed)
        $script:WebSearchEnabled = $false
        $planOff = Get-WebSearchRequestPlan -Config $official -Text "今天天气怎么样？"
        & $check "总开关关闭时不带搜索工具" (@($planOff.Tools).Count -eq 0 -and -not $planOff.LimitReached)
        $script:WebSearchEnabled = $true
        $script:WebSearchCount = 30
        $planLimit = Get-WebSearchRequestPlan -Config $official -Text "今天天气怎么样？"
        & $check "达到每日 30 次上限后不再带搜索工具" (@($planLimit.Tools).Count -eq 0 -and $planLimit.LimitReached)
        $script:WebSearchCount = 0

        & $check "识别天气/新闻/版本/价格等实时问题" ((Test-WebSearchRealtimeQuery -Text "今天上海的天气怎么样？") -and (Test-WebSearchRealtimeQuery -Text "最近有什么新闻？") -and (Test-WebSearchRealtimeQuery -Text "DeepSeek V4.1 有什么更新？") -and (Test-WebSearchRealtimeQuery -Text "这个现在多少钱？"))
        & $check "普通闲聊/观点/穿搭/纯时间问题不算实时问题" (-not (Test-WebSearchRealtimeQuery -Text "今天好累啊，陪我聊会儿。") -and -not (Test-WebSearchRealtimeQuery -Text "你喜欢什么颜色？") -and -not (Test-WebSearchRealtimeQuery -Text "我今天该穿什么颜色的衣服？") -and -not (Test-WebSearchRealtimeQuery -Text "现在几点了？") -and -not (Test-WebSearchRealtimeQuery -Text "今天星期几？"))
        $ctxRealtime = [pscustomobject]@{ SearchActive = $true; SearchRetryAttempted = $false; ResponseSearchCount = 0; UserText = "今天上海的天气怎么样？" }
        & $check "没搜就直接回答实时问题（即使语气肯定）也会重试" (Test-WebSearchRetryNeeded -Context $ctxRealtime -ReplyText "今天上海晴，气温 8 到 15 度。")
        $ctxCasual = [pscustomobject]@{ SearchActive = $true; SearchRetryAttempted = $false; ResponseSearchCount = 0; UserText = "今天好累啊，陪我聊会儿。" }
        & $check "普通闲聊不触发搜索重试" (-not (Test-WebSearchRetryNeeded -Context $ctxCasual -ReplyText "我在这里，慢慢来。"))

        $uncertainA = Test-WebSearchUncertainReply -Reply "这个我没听说过。" -UserText "DeepSeek V4.1 有什么更新？"
        $uncertainB = Test-WebSearchUncertainReply -Reply "我不太清楚，可能要看官方说明。" -UserText "这个新版本什么时候发布？"
        $uncertainC = Test-WebSearchUncertainReply -Reply "我不知道。" -UserText "今天天气怎么样？"
        $condUncertain = ([bool]$uncertainA) -and ([bool]$uncertainB) -and ([bool]$uncertainC)
        & $check "没搜且说「没听过/不知道」会触发自动重试" $condUncertain
        $uncertainD = Test-WebSearchUncertainReply -Reply "今天天气不错，适合散步。" -UserText "今天天气怎么样？"
        $uncertainE = Test-WebSearchUncertainReply -Reply "我不知道你在说什么。" -UserText "你好呀"
        $condUncertainNo = (-not [bool]$uncertainD) -and (-not [bool]$uncertainE)
        & $check "正常回答/闲聊式「不知道」不会触发搜索重试" $condUncertainNo
        $ctxRetry = [pscustomobject]@{ SearchActive = $true; SearchRetryAttempted = $false; ResponseSearchCount = 0; UserText = "今天天气怎么样？" }
        & $check "没搜却不知道时需要重试" (Test-WebSearchRetryNeeded -Context $ctxRetry -ReplyText "我不知道")
        $ctxRetry.ResponseSearchCount = 1
        & $check "已经搜过时不再重试" (-not (Test-WebSearchRetryNeeded -Context $ctxRetry -ReplyText "我不知道"))
        $ctxRetry.ResponseSearchCount = 0; $ctxRetry.SearchActive = $false
        & $check "搜索工具未启用时不重试" (-not (Test-WebSearchRetryNeeded -Context $ctxRetry -ReplyText "我不知道"))
        $ctxRetry.SearchActive = $true; $ctxRetry.SearchRetryAttempted = $true
        & $check "每轮最多自动重试一次" (-not (Test-WebSearchRetryNeeded -Context $ctxRetry -ReplyText "我不知道"))

        $extraConfig = [pscustomobject]@{
            apiUrl = "https://api.deepseek.com/chat/completions"
            baseUrl = ""
            chatPath = ""
            model = "deepseek-flash"
            temperature = 0.8
            timeoutSeconds = 60
            extraHeaders = "{}"
            extraBody = '{"thinking":{"type":"disabled"},"tools":[{"type":"wrong"}]}'
        }
        # 配置文件里的 extraBody.tools / tool_choice 在 Load-AiConfig 就被剔除，
        # 这样记忆整理、提醒规划、情境发言等直接合并 extraBody 的后台 helper 也不会带上工具。
        $aiConfigPathForTest = [string]$script:AiConfigPath
        $aiConfigOriginal = if (Test-Path -LiteralPath $aiConfigPathForTest) { [System.IO.File]::ReadAllText($aiConfigPathForTest) } else { $null }
        try {
            $probeConfig = [ordered]@{
                provider = "test"
                apiUrl = "https://api.deepseek.com/chat/completions"
                baseUrl = ""
                chatPath = ""
                model = "deepseek-flash"
                temperature = 0.8
                timeoutSeconds = 60
                historyLimit = 20
                extraHeaders = "{}"
                extraBody = '{"thinking":{"type":"disabled"},"tools":[{"type":"wrong"}],"tool_choice":"auto"}'
                personaPrompt = ""
            } | ConvertTo-Json -Depth 6
            [System.IO.File]::WriteAllText($aiConfigPathForTest, $probeConfig, [System.Text.UTF8Encoding]::new($false))
            $loadedConfig = Load-AiConfig
            $loadedExtra = [string]$loadedConfig.extraBody | ConvertFrom-Json
            & $check "读取配置时剔除 extraBody 的 tools/tool_choice（后台 helper 不会误带）" ($null -eq $loadedExtra.PSObject.Properties["tools"] -and $null -eq $loadedExtra.PSObject.Properties["tool_choice"] -and [string]$loadedExtra.thinking.type -eq "disabled")
        }
        finally {
            if ($null -ne $aiConfigOriginal) {
                [System.IO.File]::WriteAllText($aiConfigPathForTest, $aiConfigOriginal, [System.Text.UTF8Encoding]::new($false))
            }
        }
        $searchTool = @([pscustomobject]@{ type = "deepseek_web_search" })
        $payloadSearch = New-ChatApiPayload -Config $extraConfig -ApiKey "test-key" -Messages @([pscustomobject]@{ role = "user"; content = "hi" }) -Tools $searchTool | ConvertFrom-Json
        $toolTypes = @($payloadSearch.tools | ForEach-Object { [string]$_.type })
        & $check "主聊天在顶层带 deepseek_web_search，extraBody 不残留 tools" ($toolTypes.Count -eq 1 -and $toolTypes[0] -eq "deepseek_web_search" -and $null -eq $payloadSearch.extraBody.PSObject.Properties["tools"] -and [string]$payloadSearch.extraBody.thinking.type -eq "disabled")
        & $check "不强制 tool_choice（官方不允许，顶层/extraBody 均无）" ($null -eq $payloadSearch.PSObject.Properties["tool_choice"] -and $null -eq $payloadSearch.extraBody.PSObject.Properties["tool_choice"])
        $payloadPlain = New-ChatApiPayload -Config $extraConfig -ApiKey "test-key" -Messages @([pscustomobject]@{ role = "user"; content = "hi" }) | ConvertFrom-Json
        & $check "未传 -Tools 的请求不带 tools（即使 extraBody 原含 tools）" ($null -eq $payloadPlain.PSObject.Properties["tools"] -and $null -eq $payloadPlain.extraBody.PSObject.Properties["tools"] -and $null -eq $payloadPlain.extraBody.PSObject.Properties["tool_choice"])

        $timeContext = Get-ChatTimeContext
        $rules = Get-WebSearchRules
        & $check "联网提示含当前日期时间" ($timeContext -match (Get-Date).ToString("yyyy-MM-dd") -and $timeContext -match '当前本地时间')
        & $check "联网规则要求实时信息优先搜、普通闲聊直接答" ($rules -match '实时' -and $rules -match '天气' -and $rules -match '普通闲聊' -and $rules -match '不要每句都搜')
        & $check "联网规则禁止念网址/来源留聊天窗口展示" ($rules -match '不要念网址' -and $rules -match '参考来源' -and $rules -match '别搜')

        $today = (Get-Date).ToString("yyyy-MM-dd")
        $script:WebSearchDate = "2000-01-01"
        $script:WebSearchCount = 7
        & $check "跨天自动清零每日搜索计数" ((Get-WebSearchUsedToday) -eq 0 -and $script:WebSearchDate -eq $today)
        Add-WebSearchUsage -Count 2
        Add-WebSearchUsage -Count 1
        $savedSearch = Get-Content -Raw -LiteralPath $script:SettingsPath -Encoding UTF8 | ConvertFrom-Json
        & $check "搜索次数累计并写入 settings.json" ([int]$script:WebSearchCount -eq 3 -and [int]$savedSearch.webSearchCount -eq 3 -and [string]$savedSearch.webSearchDate -eq $today)
        $stateOn = Get-WebSearchStateText -Enabled $true -Config $official
        $stateOff = Get-WebSearchStateText -Enabled $false -Config $official
        $stateUnsupported = Get-WebSearchStateText -Enabled $true -Config $otherModel
        & $check "搜索开关状态文案显示今日用量/关闭/配置不兼容" ($stateOn -match '开启' -and $stateOn -match '3/30' -and $stateOff -match '关闭' -and $stateUnsupported -match '仅 DeepSeek 官方 deepseek-flash 支持')
        $script:WebSearchCount = 30
        & $check "达到每日上限时状态显示 30/30" ((Get-WebSearchStateText -Enabled $true -Config $official) -match '30/30')
    }
    catch {
        $script:V22WebSearchFail++
        Write-Host "FAIL: exception $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
    }
    $fail = $script:V22WebSearchFail
    Write-V22TestResult -Name "WebSearchTest" -Fail $fail
}

# ================= 离线 UI：记忆与习惯管理窗口 =================
# ================= 离线 UI：记忆与习惯（整段文字直接编辑） =================
if ($MemoryManagerSmokeTest) {
    try {
        [void](Reset-V22TestData -Name "memory-manager")
        $script:MemoryEnabled = $true
        Load-Memory
        Add-MemoryEntry -Category "communication" -Text "希望被叫阿哲，语气轻松一点" -Source "explicit" | Out-Null
        Add-MemoryEntry -Category "preference" -Text "喜欢喝无糖可乐" -Source "manual" | Out-Null
        Add-MemoryEntry -Category "habit" -Text "通常晚上十一点睡觉" -Source "chat" | Out-Null
        $script:LastUiException = $null
        Show-MemoryManagerWindow
        [System.Windows.Forms.Application]::DoEvents()
        if ($null -eq $script:MemoryManagerWindow) { throw "记忆管理窗口未打开。" }
        if ($null -eq $script:MemoryTextBox -or -not $script:MemoryTextBox.Multiline -or $script:MemoryTextBox.ReadOnly) { throw "记忆窗口没有可编辑的多行文字框。" }
        $shown = [string]$script:MemoryTextBox.Text
        foreach ($expected in @("希望被叫阿哲，语气轻松一点", "喜欢喝无糖可乐", "通常晚上十一点睡觉")) {
            if ($shown -notmatch [regex]::Escape($expected)) { throw "记忆文字框没有显示已有内容：$expected" }
        }
        if ($script:MemoryInfoLabel.Text -notmatch '已开启' -or $script:MemoryInfoLabel.Text -notmatch '共 3 条') { throw "记忆窗口状态条不对：$($script:MemoryInfoLabel.Text)" }
        if ($script:MemoryNoteLabel.Text -notmatch '仅保存在本机') { throw "记忆窗口缺少底部说明。" }
        if (-not [string]::IsNullOrEmpty([string]$script:MemoryHintLabel.Text)) { throw "刚打开记忆窗口不应显示未保存提示。" }
        if ([bool]$script:MemoryEditorDirty) { throw "刚打开记忆窗口不应标记为有未保存修改。" }
        if ($null -ne $script:LastUiException) { throw "记忆窗口绘制异常：$($script:LastUiException.Message)" }
        Write-Host "OK:   记忆窗口把当前全部记忆显示为可编辑文字（不再用列表）"
        $captureTimer = [System.Windows.Forms.Timer]::new()
        $captureTimer.Interval = 900
        $captureTimer.Add_Tick({
            $captureTimer.Stop()
            if (-not [string]::IsNullOrWhiteSpace($CapturePath) -and $null -ne $script:MemoryManagerWindow -and -not $script:MemoryManagerWindow.IsDisposed) {
                $script:MemoryManagerWindow.TopMost = $true
                # 内置截图按屏幕坐标 CopyFromScreen；把窗口移到左上角，避免窗口居中时截图区域错位/被裁切。
                $script:MemoryManagerWindow.Location = [System.Drawing.Point]::new(0, 0)
                [System.Windows.Forms.Application]::DoEvents()
                Start-Sleep -Milliseconds 180
                [System.Windows.Forms.Application]::DoEvents()
                Save-ControlScreenshot -Control $script:MemoryManagerWindow -Path $CapturePath
            }
            if ($null -ne $script:MemoryManagerWindow -and -not $script:MemoryManagerWindow.IsDisposed) { $script:MemoryManagerWindow.Close() }
        })
        $captureTimer.Start()
        [System.Windows.Forms.Application]::Run($script:MemoryManagerWindow)
        $captureTimer.Dispose()
        [System.Windows.Forms.Application]::DoEvents()
        if ($null -ne $script:LastUiException) { throw "记忆窗口运行期间出现 UI 异常：$($script:LastUiException.Message)" }

        # 重新打开，直接在一整段文字上改写，再点保存。
        Show-MemoryManagerWindow
        [System.Windows.Forms.Application]::DoEvents()
        $buttons = $script:MemoryManagerWindow.Tag
        if ($null -eq $buttons) { throw "记忆窗口缺少按钮引用。" }
        $draftText = "希望被叫阿哲，语气轻松自然一点`r`n喜欢喝无糖可乐`r`n养了一只叫团子的猫"
        $script:MemoryTextBox.Text = $draftText
        [System.Windows.Forms.Application]::DoEvents()
        if (-not [bool]$script:MemoryEditorDirty -or -not $buttons.Save.Enabled) { throw "直接修改文字后没有标记为未保存。" }
        $buttons.Save.PerformClick()
        [System.Windows.Forms.Application]::DoEvents()
        if ($null -ne $script:LastUiException) { throw "保存记忆文字出现 UI 异常：$($script:LastUiException.Message)" }
        if (@($script:Memory).Count -ne 3 -or @($script:Memory | Where-Object { [string]$_.text -eq "希望被叫阿哲，语气轻松自然一点" }).Count -ne 1 -or @($script:Memory | Where-Object { [string]$_.text -eq "养了一只叫团子的猫" }).Count -ne 1) {
            throw "直接在文字框里改写并保存失败。"
        }
        if ([bool]$script:MemoryEditorDirty -or $script:MemoryInfoLabel.Text -notmatch '共 3 条') { throw "保存后状态没有恢复为已保存/3 条。" }
        if ((Get-Content -Raw -LiteralPath $script:MemoryPath -Encoding UTF8) -notmatch '团子') { throw "直接编辑的结果未写入 memory.json。" }
        Write-Host "OK:   直接改整段文字并点保存，memory.json 与界面同步"

        # 后台自动整理（未在编辑）：界面应实时出现新内容，而不是只剩类别或空行。
        Add-MemoryEntry -Category "goal" -Text "正在学习数字图像处理" -Source "screen" | Out-Null
        Update-MemoryManagerList
        [System.Windows.Forms.Application]::DoEvents()
        if ($script:MemoryTextBox.Text -notmatch '正在学习数字图像处理') { throw "后台写入新记忆后，文字框没有刷新显示。" }
        if ($script:MemoryInfoLabel.Text -notmatch '共 4 条') { throw "后台写入后条数没有更新：$($script:MemoryInfoLabel.Text)" }
        Write-Host "OK:   后台整理写入的新记忆会实时显示"

        # 后台更新与用户草稿冲突：绝不覆盖正在输入的文字；明确提示需要重新载入。
        $dirtyDraft = "这是我还没保存的草稿`r`n喜欢喝无糖可乐"
        $script:MemoryTextBox.Text = $dirtyDraft
        [System.Windows.Forms.Application]::DoEvents()
        if (-not [bool]$script:MemoryEditorDirty) { throw "改写草稿后未标记 dirty。" }
        Add-MemoryEntry -Category "habit" -Text "通常晚上十一点睡觉" -Source "idle" | Out-Null
        Update-MemoryManagerList
        [System.Windows.Forms.Application]::DoEvents()
        if ([string]$script:MemoryTextBox.Text -ne $dirtyDraft) { throw "后台记忆更新覆盖了用户正在编辑的文字。" }
        if (-not [bool]$script:MemoryEditorDirty -or -not [bool]$script:MemoryBackgroundPending) { throw "后台更新冲突时没有保留 dirty/待重新载入状态。" }
        if ($script:MemoryHintLabel.Text -notmatch '后台刚更新') { throw "后台更新覆盖风险没有提示：$($script:MemoryHintLabel.Text)" }
        Write-Host "OK:   后台更新不覆盖未保存编辑，并提示重新载入"

        # 用户明确保存草稿：以用户当前文字为准（两行），后台更新被覆盖是明确选择。
        $buttons.Save.PerformClick()
        [System.Windows.Forms.Application]::DoEvents()
        if (@($script:Memory).Count -ne 2 -or [string]$script:Memory[0].text -ne "这是我还没保存的草稿" -or [bool]$script:MemoryEditorDirty -or [bool]$script:MemoryBackgroundPending) {
            throw "保存未保存草稿后状态不对。"
        }
        if ((Get-Content -Raw -LiteralPath $script:MemoryPath -Encoding UTF8) -notmatch '草稿') { throw "草稿未保存到 memory.json。" }
        Write-Host "OK:   明确保存草稿时以用户文字为准"

        # 清空：文字框、条数、提示同步。
        $script:Memory = @()
        Save-Memory
        Update-MemoryManagerList
        [System.Windows.Forms.Application]::DoEvents()
        if ([string]$script:MemoryTextBox.Text -ne "") { throw "清空记忆后文字框没有变空。" }
        if ($script:MemoryInfoLabel.Text -notmatch '共 0 条' -or $script:MemoryHintLabel.Text -notmatch '还没有记忆') { throw "清空后状态/空提示不对。" }
        $script:MemoryManagerWindow.Close()
        [System.Windows.Forms.Application]::DoEvents()
        Write-Host "OK:   清空后文字框为空并显示空提示"
        Write-Host "MemoryManagerSmokeTest: PASS"
        [Environment]::Exit(0)
    }
    catch {
        Write-Host "MemoryManagerSmokeTest: FAIL - $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
        [Environment]::Exit(1)
    }
}

# ================= 真实 AI：记忆抽取 + 注入 =================
if ($MemorySmokeTest) {
    [void](Reset-V22TestData -Name "memory-live")
    $script:MemoryEnabled = $true
    $script:Memory = @()
    $script:MemoryLoaded = $true
    $script:ChatHistory = @()
    $script:VoiceEnabled = $false
    $script:IdleSpeechEnabled = $false
    $script:AutoWalkEnabled = $false
    $script:ChatBusy = $false
    $script:AiConfig = Load-AiConfig
    $config = @($script:AiConfig)
    if ($null -eq $script:AiConfig -or [string]::IsNullOrWhiteSpace([string]$script:AiConfig.apiUrl)) {
        Write-Host "MemorySmokeTest: SKIP (no AI API configured)"
        [Environment]::Exit(0)
    }
    try {
        $promptFile = Join-Path $env:TEMP ("dieqi-v22-memory-prompt-{0}.txt" -f [Guid]::NewGuid().ToString("N"))
        $env:DIEQI_DEBUG_SYSTEM_PROMPT = $promptFile
        $exchangeUser = "我喜欢喝无糖可乐，通常晚上十一点睡觉，周末喜欢去公园散步。对了，以后叫我阿哲就好。"
        Request-MemoryExtraction -UserText $exchangeUser -AssistantText "好的阿哲，我记住啦。"
        $done = Test-V22LiveWait -Condition { $null -eq $script:MemoryExtractJob -and $script:MemoryExtractQueue.Count -eq 0 } -Seconds 75
        $entries = @($script:Memory)
        Write-Host "记忆抽取结果（$($entries.Count) 条）："
        foreach ($e in $entries) { Write-Host "  [$($e.category)] $($e.text)" }
        if (-not $done) { throw "记忆抽取超时。" }
        if (-not (@($entries | Where-Object { [string]$_.text -match '可乐' }).Count -ge 1)) { throw "没有记住「喜欢喝无糖可乐」。" }
        if (-not (@($entries | Where-Object { [string]$_.text -match '(睡觉|11点|十一点|23点)' }).Count -ge 1)) { throw "没有记住睡眠习惯。" }
        if (-not (@($entries | Where-Object { [string]$_.text -match '(阿哲|称呼)' }).Count -ge 1)) { throw "没有记住称呼偏好。" }
        if (-not (Test-Path -LiteralPath $script:MemoryPath)) { throw "memory.json 未写入。" }
        Write-Host "OK:   真实 AI 抽取个人习惯并保存到 memory.json"

        Send-ChatText -Text "我平时喜欢喝什么？" -Source "window"
        $chatDone = Test-V22LiveWait -Condition { (-not $script:ChatBusy) -and (@($script:ChatHistory | Where-Object { $_.role -eq 'assistant' }).Count -ge 1) } -Seconds 75
        if (-not $chatDone) { throw "记忆注入后的普通聊天超时。" }
        $reply = [string](@($script:ChatHistory | Where-Object { $_.role -eq 'assistant' } | Select-Object -Last 1)[0].content)
        if (-not (Test-Path -LiteralPath $promptFile)) { throw "没有捕获到聊天 system prompt。" }
        $sentPrompt = Get-Content -Raw -LiteralPath $promptFile -Encoding UTF8
        if ($sentPrompt -notmatch '喜欢喝无糖可乐') { throw "聊天 system prompt 未注入长期记忆。" }
        if ($reply -notmatch '可乐') { throw "AI 回复没有提到记忆中的可乐：$reply" }
        Write-Host "OK:   长期记忆已注入普通聊天，AI 回答：$($reply -replace '\s+',' ')"

        # 真实 AI：识屏主动搭话后的记忆整理（带 OCR 摘录 + 来源 screen）。
        $waitAfterChat = Test-V22LiveWait -Condition { $null -eq $script:MemoryExtractJob -and $script:MemoryExtractQueue.Count -eq 0 } -Seconds 50
        if (-not $waitAfterChat) { throw "普通聊天后的记忆整理超时。" }
        Request-MemoryExtraction `
            -Source "screen" `
            -AssistantText "在看数字图像处理呀，几何公差这章有点难？" `
            -ScreenExcerpt "数字图像处理 第4章 几何公差与检测 机械工程专业 课程笔记 二值化 均值滤波 膨胀腐蚀" `
            -AppName "Edge" `
            -WindowTitle "数字图像处理 课程笔记 - 记事本" `
            -Topic "数字图像处理" `
            -RecentConversation "蝶祈：在看数字图像处理呀，几何公差这章有点难？"
        $screenDone = Test-V22LiveWait -Condition { $null -eq $script:MemoryExtractJob -and $script:MemoryExtractQueue.Count -eq 0 } -Seconds 60
        if (-not $screenDone) { throw "识屏搭话后的记忆整理超时。" }
        $screenEntries = @($script:Memory | Where-Object { [string]$_.source -eq "screen" })
        Write-Host "识屏整理结果（$($screenEntries.Count) 条）："
        foreach ($e in $screenEntries) { Write-Host "  [$($e.category)] $($e.text)" }
        if (-not (@($screenEntries | Where-Object { [string]$_.text -match '图像处理|几何公差|课程' }).Count -ge 1)) {
            throw "识屏搭话后没有从课程资料里提炼出值得记忆的事项。"
        }
        Write-Host "OK:   识屏主动搭话后的记忆整理写入 screen 来源并保存"
        Stop-MemoryExtractionJob -DiscardQueue
        Remove-Item Env:DIEQI_DEBUG_SYSTEM_PROMPT -ErrorAction SilentlyContinue
        try { Remove-Item -LiteralPath $promptFile -Force -ErrorAction SilentlyContinue } catch { }
        Write-Host "MemorySmokeTest: PASS"
        [Environment]::Exit(0)
    }
    catch {
        Remove-Item Env:DIEQI_DEBUG_SYSTEM_PROMPT -ErrorAction SilentlyContinue
        Write-Host "MemorySmokeTest: FAIL - $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
        [Environment]::Exit(1)
    }
}

# ================= 真实 AI：口语设提醒 -> 正常记录 -> 自然语言删除 =================
if ($AssistantPlanSmokeTest) {
    [void](Reset-V22TestData -Name "assistant-plan-live")
    $script:MemoryEnabled = $false
    $script:Memory = @()
    $script:MemoryLoaded = $true
    $script:ChatHistory = @()
    $script:ChatBusy = $false
    $script:VoiceEnabled = $false
    $script:IdleSpeechEnabled = $false
    $script:AutoWalkEnabled = $false
    $script:AiConfig = Load-AiConfig
    if ($null -eq $script:AiConfig -or [string]::IsNullOrWhiteSpace([string]$script:AiConfig.apiUrl)) {
        Write-Host "AssistantPlanSmokeTest: SKIP (no AI API configured)"
        [Environment]::Exit(0)
    }
    $liveTrace = Join-Path $env:TEMP ("dieqi-v22-assistant-{0}.log" -f [Guid]::NewGuid().ToString("N"))
    $env:DIEQI_ASSISTANT_TRACE = $liveTrace
    try {
        $textCreate = "明天晚上十一点提醒我睡觉"
        Send-ChatText -Text $textCreate -Source "window"
        $createdWait = Test-V22LiveWait -Condition { (-not $script:ChatBusy) -and (@($script:Reminders | Where-Object { (Get-ReminderStatus -Reminder $_) -eq "pending" }).Count -ge 1) } -Seconds 70
        if (-not $createdWait) {
            $traceText = if (Test-Path -LiteralPath $liveTrace) { Get-Content -Raw -LiteralPath $liveTrace -Encoding UTF8 } else { "(no trace)" }
            throw "口语设提醒超时/未创建。trace=$traceText"
        }
        $r = @($script:Reminders | Where-Object { (Get-ReminderStatus -Reminder $_) -eq "pending" })[0]
        $tomorrow = (Get-Date).Date.AddDays(1)
        if ([DateTime]$r.fireDate -ne $tomorrow.AddHours(23)) { throw "时间解析不对：$($r.fireDate) 期望 $($tomorrow.AddHours(23).ToString('o'))" }
        if ([string]$r.text -notmatch '睡觉') { throw "提醒内容不对：$($r.text)" }
        if ([string]$r.source -ne "assistant") { throw "来源不是 assistant：$($r.source)" }
        $reminderJson = Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8
        if ($reminderJson -notmatch '"text":\s*"睡觉"' -or $reminderJson -notmatch '"status":\s*"pending"') { throw "提醒记录未按普通记录落盘。" }
        Write-Host "OK:   口语「$textCreate」-> 创建提醒 $(([DateTime]$r.fireDate).ToString('yyyy-MM-dd HH:mm')) · $($r.text)"

        # 等一下 AI 确认（不要求语音），再验证“取消提醒”
        $script:ContextSpeechQueue.Clear()
        $textDelete = "把明天晚上十一点提醒我睡觉的提醒删掉"
        Send-ChatText -Text $textDelete -Source "window"
        $deletedWait = Test-V22LiveWait -Condition { (-not $script:ChatBusy) -and (@($script:Reminders | Where-Object { (Get-ReminderStatus -Reminder $_) -eq "pending" }).Count -eq 0) } -Seconds 70
        if (-not $deletedWait) {
            $traceText = if (Test-Path -LiteralPath $liveTrace) { Get-Content -Raw -LiteralPath $liveTrace -Encoding UTF8 } else { "(no trace)" }
            throw "口语删提醒超时/未删除。trace=$traceText"
        }
        $reminderJson2 = Get-Content -Raw -LiteralPath $script:RemindersPath -Encoding UTF8
        if ($reminderJson2 -notmatch '"reminders":\s*\[\s*\]') { throw "删除后 reminders.json 未清空。" }
        Write-Host "OK:   口语「$textDelete」-> 删除待提醒，reminders.json 已清空"
        Write-Host "AssistantPlanSmokeTest: PASS"
        Remove-Item Env:DIEQI_ASSISTANT_TRACE -ErrorAction SilentlyContinue
        [Environment]::Exit(0)
    }
    catch {
        Remove-Item Env:DIEQI_ASSISTANT_TRACE -ErrorAction SilentlyContinue
        Write-Host "AssistantPlanSmokeTest: FAIL - $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
        [Environment]::Exit(1)
    }
}

# ================= 真实 AI：识屏兴趣门控 -> 主动双语台词 =================
if ($ScreenAwarenessSmokeTest) {
    [void](Reset-V22TestData -Name "screen-live")
    $script:MemoryEnabled = $true
    $script:Memory = @()
    $script:MemoryLoaded = $true
    $script:ChatHistory = @()
    $script:VoiceEnabled = $false
    $script:IdleSpeechEnabled = $false
    $script:AutoWalkEnabled = $false
    $script:ChatBusy = $false
    $script:ScreenAwarenessEnabled = $true
    $script:ScreenAwarenessCooldownMinutes = 20
    $script:ScreenAwarenessTodayDate = (Get-Date).ToString("yyyy-MM-dd")
    $script:ScreenAwarenessTodayCount = 0
    $script:ScreenAwarenessLastSpokenAt = [DateTime]::MinValue
    $script:ScreenAwarenessLastHash = ""
    $script:ScreenAwarenessTestIgnoreQuiet = $true
    $script:AiConfig = Load-AiConfig
    if ($null -eq $script:AiConfig -or [string]::IsNullOrWhiteSpace([string]$script:AiConfig.apiUrl)) {
        Write-Host "ScreenAwarenessSmokeTest: SKIP (no AI API configured)"
        [Environment]::Exit(0)
    }
    $screenTrace = Join-Path $env:TEMP ("dieqi-v22-screen-{0}.log" -f [Guid]::NewGuid().ToString("N"))
    $env:DIEQI_SCREEN_TRACE = $screenTrace
    try {
        Add-MemoryEntry -Category "preference" -Text "最近想买一个适合新手的机械键盘，预算五百元左右，希望有人帮忙参谋" -Source "manual" | Out-Null
        $fakeText = "求推荐！预算500元以内新手机械键盘，主要用来写代码，红轴还是茶轴更适合新手？"
        $messages = @(Get-ScreenAwarenessGateMessages -Text $fakeText -App "msedge" -Title "机械键盘选购求助 - 知乎")
        $config = Load-AiConfig
        $gateJob = Start-AiJsonJob -Config $config -Messages $messages -Name "screen-smoke" -Temperature 0.1 -TimeoutSeconds 18
        $gateDone = Test-V22LiveWait -Condition { [void](Update-AiJsonJob -Job $gateJob); [string]$gateJob.State -ne "running" } -Seconds 50
        if (-not $gateDone -or [string]$gateJob.State -ne "done") { throw "兴趣门控 AI 调用失败：$($gateJob.Error)" }
        $result = $gateJob.Result
        Write-Host "门控结果：interesting=$([bool]$result.interesting) topic=$([string]$result.topic) reason=$([string]$result.reason)"
        if (-not [bool]$result.interesting) { throw "门控没有通过（模型认为不有趣），需要检查提示词或测试文本。" }

        Hide-SpeechBubble
        $script:ScreenAwarenessGateJob = [pscustomobject]@{ AiJob = $gateJob; Text = $fakeText; App = "msedge"; Title = "机械键盘选购求助 - 知乎" }
        Poll-ScreenGateJob
        $queued = @($script:ContextSpeechQueue | Where-Object { $_.Kind -eq "screen_interest" })
        if ($queued.Count -ne 1) { throw "门控通过但没有进入 AI 情境队列。" }
        $speechDone = Test-V22LiveWait -Condition { (-not $script:ChatBusy) -and ($null -eq $script:SpeechBubbleForm -or -not $script:SpeechBubbleForm.Visible -or $script:SpeechBubblePhase -eq "complete") -and $script:ContextSpeechQueue.Count -eq 0 -and $null -eq $script:ContextSpeechJob -and -not [string]::IsNullOrWhiteSpace([string]$script:PendingSpeechEnglish) -and -not [string]::IsNullOrWhiteSpace([string]$script:PendingSpeechChinese) } -Seconds 70
        if (-not $speechDone) { throw "主动搭话的 AI 台词没有生成/显示。" }
        if ([string]::IsNullOrWhiteSpace($script:PendingSpeechEnglish) -or [string]::IsNullOrWhiteSpace($script:PendingSpeechChinese)) { throw "主动搭话不是双语。" }
        Write-Host "OK:   识屏门控 -> 主动双语台词：$(($script:PendingSpeechEnglish -replace '\s+',' ')) / $(($script:PendingSpeechChinese -replace '\s+',' '))"
        Write-Host "OK:   当天主动次数=$($script:ScreenAwarenessTodayCount)，冷却=$($script:ScreenAwarenessCooldownMinutes) 分钟，语音关闭时只显示气泡"
        Write-Host "ScreenAwarenessSmokeTest: PASS"
        Remove-Item Env:DIEQI_SCREEN_TRACE -ErrorAction SilentlyContinue
        [Environment]::Exit(0)
    }
    catch {
        Remove-Item Env:DIEQI_SCREEN_TRACE -ErrorAction SilentlyContinue
        Write-Host "ScreenAwarenessSmokeTest: FAIL - $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
        [Environment]::Exit(1)
    }
}

# ================= 真实 AI：DeepSeek 官方联网搜索 -> 来源展示但不写历史 =================
if ($WebSearchSmokeTest) {
    [void](Reset-V22TestData -Name "websearch-live")
    $script:MemoryEnabled = $false
    $script:Memory = @()
    $script:MemoryLoaded = $true
    $script:ChatHistory = @()
    $script:VoiceEnabled = $false
    $script:IdleSpeechEnabled = $false
    $script:AutoWalkEnabled = $false
    $script:ChatBusy = $false
    $script:WebSearchEnabled = $true
    $script:WebSearchDailyLimit = 30
    $script:WebSearchDate = ""
    $script:WebSearchCount = 0
    $script:AiConfig = Load-AiConfig
    if ($null -eq $script:AiConfig -or [string]::IsNullOrWhiteSpace([string]$script:AiConfig.apiUrl)) {
        Write-Host "WebSearchSmokeTest: SKIP (no AI API configured)"
        [Environment]::Exit(0)
    }
    if (-not (Test-WebSearchSupported -Config $script:AiConfig)) {
        Write-Host "WebSearchSmokeTest: SKIP (当前配置不是 DeepSeek 官方 deepseek-flash + 关闭思考)"
        [Environment]::Exit(0)
    }
    try {
        Open-ChatWindow
        [System.Windows.Forms.Application]::DoEvents()
        $question = "今天上海的天气怎么样？"
        if (-not [string]::IsNullOrWhiteSpace($env:DIEQI_WEBSEARCH_SMOKE_PROMPT)) { $question = $env:DIEQI_WEBSEARCH_SMOKE_PROMPT }
        $assistantBefore = @($script:ChatHistory | Where-Object { $_.role -eq "assistant" }).Count
        Send-ChatText -Text $question -Source "window"
        $done = Test-V22LiveWait -Condition {
            (-not $script:ChatBusy) -and (@($script:ChatHistory | Where-Object { $_.role -eq "assistant" }).Count -gt $assistantBefore)
        } -Seconds 180
        if (-not $done) { throw "联网搜索聊天超时。" }
        $reply = [string](@($script:ChatHistory | Where-Object { $_.role -eq "assistant" } | Select-Object -Last 1)[0].content)
        $windowText = if ($null -ne $script:ChatHistoryBox -and -not $script:ChatHistoryBox.IsDisposed) { [string]$script:ChatHistoryBox.Text } else { "" }
        $searches = [int]$script:WebSearchCount
        $sources = @($script:LastChatSources)
        Write-Host "联网搜索回复：$(($reply -replace '\s+',' '))"
        Write-Host "本次累计搜索次数：$searches；来源 $($sources.Count) 条；聊天窗口含参考来源：$($windowText -match '参考来源')"
        if ($searches -lt 1) { throw "没有实际触发 DeepSeek 联网搜索（WebSearchCount=$searches）。" }
        if ($sources.Count -lt 1) { throw "主回复没有解析到参考来源。" }
        if ($windowText -notmatch '参考来源') { throw "聊天窗口没有显示参考来源。" }
        foreach ($source in $sources) {
            if ($windowText -notmatch [regex]::Escape([string]$source.url)) { throw "聊天窗口缺少来源 URL：$($source.url)" }
        }
        if ($reply -match '参考来源') { throw "来源块不应进入聊天历史/朗读文本。" }
        foreach ($source in $sources) {
            if ($reply.Contains([string]$source.url)) { throw "来源 URL 不应进入聊天历史/朗读文本。" }
        }
        Write-Host "OK:   搜索结果带引用 -> 聊天窗口展示来源，气泡/历史保持纯台词"

        # 当轮说「别搜」时不再调用搜索工具（即使问题本身像实时信息）。
        $searchesBeforeSuppressed = [int]$script:WebSearchCount
        $assistantBefore = @($script:ChatHistory | Where-Object { $_.role -eq "assistant" }).Count
        Send-ChatText -Text "别搜，今天北京的天气怎么样？" -Source "window"
        $suppressedDone = Test-V22LiveWait -Condition {
            (-not $script:ChatBusy) -and (@($script:ChatHistory | Where-Object { $_.role -eq "assistant" }).Count -gt $assistantBefore)
        } -Seconds 120
        if (-not $suppressedDone) { throw "「别搜」聊天超时。" }
        if ([int]$script:WebSearchCount -ne $searchesBeforeSuppressed) {
            throw "用户说「别搜」后仍然触发了联网搜索（$searchesBeforeSuppressed -> $($script:WebSearchCount)）。"
        }
        if (@($script:LastChatSources).Count -ne 0) { throw "用户说「别搜」后不应显示参考来源。" }
        Write-Host "OK:   用户说「别搜」后未再调用搜索工具"
        Write-Host "WebSearchSmokeTest: PASS"
        Hide-SpeechBubble
        try { $script:ChatForm.Dispose() } catch { }
        [Environment]::Exit(0)
    }
    catch {
        Write-Host "WebSearchSmokeTest: FAIL - $($_.Exception.Message) @ $($_.InvocationInfo.ScriptLineNumber)"
        [Environment]::Exit(1)
    }
}
