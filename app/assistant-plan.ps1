# ================= 自然语言提醒：AI 结构化规划 + 本地校验执行 =================
# AI 只负责把口语理解成受约束的 JSON 动作；真正的增删、时间校验、过期策略全部由主程序执行。

function Write-AssistantPlanTrace {
    param([string]$Message)
    if ([string]::IsNullOrWhiteSpace($env:DIEQI_ASSISTANT_TRACE)) { return }
    try {
        Add-Content -LiteralPath $env:DIEQI_ASSISTANT_TRACE -Value ("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss.fff"), $Message) -Encoding UTF8
    }
    catch { }
}

function Test-AssistantIntent {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    $t = $Text.Trim()
    if ($t -match '(提醒|闹钟|叫醒|喊我|叫我)') {
        # "叫我阿哲" is an identity/communication preference; do not spend a planner call when there is no time-like context.
        if ($t -match '(提醒|闹钟|叫醒|喊我|取消|删|清|查看|列表|几点|点|分钟|小时|明天|今天|今晚|明早|明晚|后天|上午|下午|晚上|早上|中午|凌晨|周[一二三四五六日天])') { return $true }
    }
    if ($t -match '(取消|删掉|删除|清除).{0,12}提醒') { return $true }
    if ($t -match '(我|俺|我的).{0,6}(有哪些|有什么|所有)?提醒') { return $true }
    return $false
}

function Get-AssistantPlanMessages {
    param([string]$Text)
    $now = [DateTimeOffset]::Now
    $weekdays = @("星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六")
    $pending = @($script:Reminders | Where-Object { (Get-ReminderStatus -Reminder $_) -eq "pending" } | Sort-Object { [DateTime]$_.fireDate } | ForEach-Object {
        [ordered]@{
            id = [string]$_.id
            fireDate = [string]$_.fireDate
            time = [string]$_.time
            text = [string]$_.text
        }
    })
    $system = @(
        "你是桌面宠物蝶祈的「提醒行动规划器」。你只负责理解用户这句话是否要求操作本地提醒，并输出受约束的 JSON。实际创建/删除/保存由主程序完成。",
        "当前本地时间：$($now.ToString('yyyy-MM-dd HH:mm:ss'))（$($weekdays[[int]$now.DayOfWeek])，UTC$($now.ToString('zzz'))）；当前时间戳：$($now.ToString('o'))。请以此为准计算相对时间和判断是否已过去。",
        "可选动作：",
        "1) create_reminder：创建一条普通提醒。字段 fireDate（带时区的 ISO 8601，如 2026-12-20T23:00:00+08:00）与 text（简短提醒事项，保留用户原意，去掉「提醒我」等语气词，例如「睡觉」「给妈妈打电话」）。",
        "2) delete_reminder：删除一条待提醒。字段 id，必须来自 pendingReminders 列表里匹配的条目；如果列表中找不到匹配项，不要编造 id，改为空动作并在 clarify 说明没找到。",
        "3) list_reminders：用户要求查看/列出提醒时使用。",
        "规则：",
        "- 只有用户明确要求处理提醒时才输出动作。普通聊天、知识问答、天气、倒计时、闲聊时 actions 为空且 clarify 为空字符串。",
        "- 正确理解中文数字和口语时间，例如「晚上十一点」=23:00，「明早七点半」=明天 07:30，「两个小时后」=当前时间 +2 小时，「半小时后」=当前时间 +30 分钟。",
        "- 任何创建的 fireDate 必须晚于当前时间。若用户只给了一个今天已经过去的时刻（包括「今晚/今天晚上」），绝对不要偷偷改到明天：不要创建，clarify 里说明那个时间今天已经过了，并问是否要改到明天。若完全没有给清时间/日期，也不要猜，clarify 里问清具体是今天还是明天、几点。",
        "- 只说「提醒我喝水」但没有时间：actions 为空，clarify 询问具体时间。说「15分钟后提醒我喝水」等相对时间：正常创建。",
        "- 用户明确说「明天/明早/明晚/后天/周X」时按对应日期；只说「提醒我…」且给了未来时刻，可用今天。",
        "- 最多 3 条创建动作；不要重复添加已经存在的同一提醒（pendingReminders 里已有时，clarify 提醒已有）。",
        "- clarify 只能在没有执行任何动作时填写一句给用户的简短中文（说明为什么没执行、还需要什么信息）；不要执行了一半又填 clarify。",
        "- 只输出一个 JSON 对象，不要 Markdown、不要解释、不要输出思考过程。格式：",
        '{"actions":[{"type":"create_reminder","fireDate":"2026-12-20T23:00:00+08:00","text":"睡觉"}],"clarify":""}',
        '删除示例：{"actions":[{"type":"delete_reminder","id":"待提醒id"}],"clarify":""}',
        '查看示例：{"actions":[{"type":"list_reminders"}],"clarify":""}'
    ) -join "`n"
    $payload = [ordered]@{
        now = $now.ToString("o")
        localTime = $now.ToString("yyyy-MM-dd HH:mm:ss")
        weekday = $weekdays[[int]$now.DayOfWeek]
        timezoneOffset = $now.ToString("zzz")
        userMessage = $Text
        pendingReminders = $pending
    } | ConvertTo-Json -Depth 8
    return @(
        [pscustomobject]@{ role = "system"; content = $system },
        [pscustomobject]@{ role = "user"; content = $payload }
    )
}

function Start-AssistantPlan {
    param([string]$Text, [string]$Source = "window")
    $config = Load-AiConfig
    $apiUrl = [string]$config.apiUrl
    if ([string]::IsNullOrWhiteSpace($apiUrl) -and -not [string]::IsNullOrWhiteSpace([string]$config.baseUrl)) {
        $apiUrl = "$($config.baseUrl.TrimEnd('/'))/$(([string]$config.chatPath).TrimStart('/'))"
    }
    if ([string]::IsNullOrWhiteSpace($apiUrl)) { return $false }
    if (-not (Test-Path -LiteralPath $script:AiJsonHelperPath)) { return $false }
    try {
        Note-Interaction
        Stop-ContextSpeechForChat
        $script:ChatBusy = $true
        if ($null -ne $script:ChatStatusLabel -and -not $script:ChatStatusLabel.IsDisposed) { $script:ChatStatusLabel.Text = "正在理解…" }
        Show-SpeechBubbleThinking
        $messages = @(Get-AssistantPlanMessages -Text $Text)
        $job = Start-AiJsonJob -Config $config -Messages $messages -Name "assistant-plan" -Temperature 0.05 -TimeoutSeconds 22
        $script:AssistantPlanJob = [pscustomobject]@{
            AiJob = $job
            Text = $Text
            Source = $Source
            StartedAt = [DateTime]::UtcNow
        }
        $script:AssistantPlanPollTimer.Start()
        Write-AssistantPlanTrace ("START textLen={0}" -f $Text.Length)
        return $true
    }
    catch {
        Write-AssistantPlanTrace ("START_ERROR " + $_.Exception.Message)
        $script:AssistantPlanJob = $null
        $script:ChatBusy = $false
        try { Hide-SpeechBubble } catch { }
        return $false
    }
}

function Stop-AssistantPlanJob {
    if ($null -ne $script:AssistantPlanJob) {
        if ($null -ne $script:AssistantPlanJob.AiJob) { Stop-AiJsonJob -Job $script:AssistantPlanJob.AiJob }
        $script:AssistantPlanJob = $null
    }
    if ($null -ne $script:AssistantPlanPollTimer) { $script:AssistantPlanPollTimer.Stop() }
    $script:ChatBusy = $false
}

function ConvertTo-AssistantFireDate {
    param([object]$Action)
    $raw = ""
    foreach ($name in @("fireDate", "fire_date", "fireAt", "fire_at", "when", "datetime", "time")) {
        if ($Action.PSObject.Properties.Name -contains $name -and -not [string]::IsNullOrWhiteSpace([string]$Action.$name)) {
            $raw = [string]$Action.$name
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($raw)) { throw "缺少提醒时间。" }
    try {
        $dto = [DateTimeOffset]::Parse($raw, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeLocal)
    }
    catch { throw "提醒时间格式无法解析：$raw" }
    $local = $dto.ToLocalTime().DateTime
    if ($local -le [DateTime]::Now.AddSeconds(2)) { throw "提醒时间已经过去了。" }
    if ($local -gt [DateTime]::Now.AddDays(366)) { throw "提醒时间太远了（超过一年）。" }
    return $local
}

function Invoke-AssistantPlan {
    param([object]$Plan, [string]$Text, [string]$Source = "window")
    if ($null -eq $Plan) { return $false }
    $actions = @()
    if ($Plan.PSObject.Properties.Name -contains "actions" -and $null -ne $Plan.actions) { $actions = @($Plan.actions) }
    $clarify = ""
    if ($Plan.PSObject.Properties.Name -contains "clarify" -and $null -ne $Plan.clarify) { $clarify = ([string]$Plan.clarify).Trim() }

    if ($actions.Count -eq 0) {
        if ([string]::IsNullOrWhiteSpace($clarify)) {
            Write-AssistantPlanTrace "NO_ACTION"
            return $false
        }
        Note-Interaction
        Add-UserChatTurn -Text $Text
        Hide-SpeechBubble
        $clarifyKind = "reminder_time_missing"
        if ($Text -match '(取消|删掉|删除|清除).{0,12}提醒') { $clarifyKind = "reminder_not_found" }
        elseif ($Text -match '(有哪些|提醒列表|查看.*提醒|我的提醒)') { $clarifyKind = "command_unclear" }
        Request-ContextSpeech -Kind $clarifyKind -Data @{ UserText = $Text; Hint = $clarify; Source = $Source } | Out-Null
        Write-AssistantPlanTrace "CLARIFY"
        return $true
    }

    if ($actions.Count -gt 5) { $actions = @($actions | Select-Object -First 5) }
    Note-Interaction
    Add-UserChatTurn -Text $Text
    $created = @()
    $deleted = @()
    $deleteMissed = $false
    $createFailed = $false
    $listOpened = $false
    $lastError = ""
    foreach ($action in $actions) {
        if ($null -eq $action -or -not ($action.PSObject.Properties.Name -contains "type")) { continue }
        $type = ([string]$action.type).Trim().ToLowerInvariant()
        switch ($type) {
            "create_reminder" {
                try {
                    $fireAt = ConvertTo-AssistantFireDate -Action $action
                    $label = ""
                    foreach ($name in @("text", "label", "title", "content", "subject")) {
                        if ($action.PSObject.Properties.Name -contains $name -and -not [string]::IsNullOrWhiteSpace([string]$action.$name)) { $label = ([string]$action.$name).Trim(); break }
                    }
                    if ([string]::IsNullOrWhiteSpace($label)) { throw "缺少提醒内容。" }
                    if ($label.Length -gt 120) { $label = $label.Substring(0, 120) }
                    $label = $label -replace '\s+', ' '
                    if ($created.Count -ge 3) { throw "一次最多添加 3 条提醒。" }
                    # 模型偶尔重复提案时，本地也做一次同时间+同内容的幂等保护，避免重复提醒。
                    $sameMinute = $fireAt.ToString("yyyy-MM-dd HH:mm")
                    $duplicate = @($script:Reminders | Where-Object {
                        (Get-ReminderStatus -Reminder $_) -eq "pending" -and
                        ([DateTime]$_.fireDate).ToString("yyyy-MM-dd HH:mm") -eq $sameMinute -and
                        ([string]$_.text).Trim() -eq $label
                    } | Select-Object -First 1)
                    if ($duplicate.Count -gt 0) {
                        $created += [pscustomobject]@{ Reminder = $duplicate[0]; FireAt = $fireAt; Label = $label }
                        Write-AssistantPlanTrace "CREATE_DEDUP"
                        continue
                    }
                    $reminder = Add-Reminder -FireAt $fireAt -Text $label -Source "assistant"
                    $created += [pscustomobject]@{ Reminder = $reminder; FireAt = $fireAt; Label = $label }
                }
                catch {
                    $createFailed = $true
                    $lastError = $_.Exception.Message
                    Write-AssistantPlanTrace ("CREATE_REJECT " + $lastError)
                }
            }
            "delete_reminder" {
                $id = ""
                foreach ($name in @("id", "reminderId", "reminder_id")) {
                    if ($action.PSObject.Properties.Name -contains $name) { $id = [string]$action.$name; break }
                }
                $target = @($script:Reminders | Where-Object { [string]$_.id -eq $id -and (Get-ReminderStatus -Reminder $_) -eq "pending" } | Select-Object -First 1)
                if ([string]::IsNullOrWhiteSpace($id) -or $target.Count -eq 0) {
                    $deleteMissed = $true
                    Write-AssistantPlanTrace ("DELETE_MISS id=" + $id)
                    continue
                }
                $record = $target[0]
                $script:Reminders = @($script:Reminders | Where-Object { [string]$_.id -ne $id })
                Save-Reminders
                Update-ReminderList
                $deleted += [pscustomobject]@{ Time = (Get-ReminderTimeDisplay -Reminder $record); RawTime = [string]$record.time; Label = [string]$record.text }
            }
            "list_reminders" {
                Show-ReminderManagerWindow
                $listOpened = $true
            }
            default {
                Write-AssistantPlanTrace ("UNKNOWN_ACTION " + [string]$action.type)
            }
        }
    }

    Hide-SpeechBubble
    foreach ($item in $created) {
        Request-ContextSpeech -Kind "reminder_confirm" -Data @{
            Time = $item.FireAt.ToString("HH:mm")
            When = (Get-FriendlyReminderTime -FireAt $item.FireAt)
            Label = $item.Label
            Source = "assistant"
        } | Out-Null
    }
    foreach ($item in $deleted) {
        Request-ContextSpeech -Kind "reminder_deleted" -Data @{
            Time = $item.RawTime
            Label = $item.Label
        } | Out-Null
    }
    if ($deleteMissed) {
        Request-ContextSpeech -Kind "reminder_not_found" -Data @{ UserText = $Text } | Out-Null
    }
    if ($createFailed -and $created.Count -eq 0 -and $deleted.Count -eq 0 -and -not $listOpened -and -not $deleteMissed) {
        if ([string]::IsNullOrWhiteSpace($clarify)) { $clarify = "这个提醒时间我没能确认。" }
        Request-ContextSpeech -Kind "reminder_time_missing" -Data @{ UserText = $Text; Hint = $clarify; Source = $Source } | Out-Null
    }
    $handled = ($created.Count -gt 0 -or $deleted.Count -gt 0 -or $deleteMissed -or $createFailed -or $listOpened)
    Write-AssistantPlanTrace ("DONE handled={0} created={1} deleted={2} missed={3} failed={4} list={5}" -f $handled, $created.Count, $deleted.Count, $deleteMissed, $createFailed, $listOpened)
    return $handled
}

function Poll-AssistantPlanJob {
    $wrapper = $script:AssistantPlanJob
    if ($null -eq $wrapper) { $script:AssistantPlanPollTimer.Stop(); return }
    if ($null -eq $wrapper.AiJob) { $script:AssistantPlanPollTimer.Stop(); $script:AssistantPlanJob = $null; $script:ChatBusy = $false; return }
    [void](Update-AiJsonJob -Job $wrapper.AiJob)
    if ([string]$wrapper.AiJob.State -eq "running") { return }
    $script:AssistantPlanPollTimer.Stop()
    $script:AssistantPlanJob = $null
    $text = [string]$wrapper.Text
    $source = [string]$wrapper.Source
    if ([string]$wrapper.AiJob.State -eq "failed") {
        Write-AssistantPlanTrace ("FAIL " + [string]$wrapper.AiJob.Error)
        $script:ChatBusy = $false
        try { Hide-SpeechBubble } catch { }
        Send-ChatText -Text $text -Source $source -SkipAssistantPlan
        return
    }
    $handled = $false
    try {
        $handled = Invoke-AssistantPlan -Plan $wrapper.AiJob.Result -Text $text -Source $source
    }
    catch {
        Write-AssistantPlanTrace ("INVOKE_ERROR " + $_.Exception.Message)
    }
    $script:ChatBusy = $false
    if ($handled) {
        if ($null -ne $script:ChatInputBox -and -not $script:ChatInputBox.IsDisposed) { $script:ChatInputBox.Clear() }
        if ($null -ne $script:ChatStatusLabel -and -not $script:ChatStatusLabel.IsDisposed) { $script:ChatStatusLabel.Text = "已处理" }
        # Context speech queue timer will show the AI confirmation; if the plan only opened the list, hide the thinking bubble now.
        try { Invoke-ContextSpeechQueue } catch { }
        if ($script:ContextSpeechQueue.Count -eq 0 -and $null -eq $script:ContextSpeechJob -and -not $script:SpeechPlaybackTimer.Enabled -and $script:SpeechBubblePhase -eq "waiting") { Hide-SpeechBubble }
    }
    else {
        try { Hide-SpeechBubble } catch { }
        Send-ChatText -Text $text -Source $source -SkipAssistantPlan
    }
}
