# 蝶祈桌宠测试

## 一键运行

```powershell
pwsh -NoProfile -File .\tests\run-tests.ps1 -IncludeVoice
```

- 默认运行（18 项）：ActionCatalogTest、ActionDirectiveTest、ActionSmokeTest、EmptyStateSmokeTest、CommandParseTest、ContextSpeechTest、MemoryTest、AssistantPlanTest、ScreenAwarenessTest、WebSearchTest、SmokeTest、SettingsSmokeTest、TodoSmokeTest、ReminderSmokeTest、DialogSmokeTest、CountdownBubbleSmokeTest、MemoryManagerSmokeTest、UiScreensTest（新版 UI 七屏总览：气泡/快捷输入/聊天/待办/提醒与倒计时/记忆/偏好设置/动作选择；`-CapturePath` 可逐屏截图）。
- `-IncludeVoice` 追加 VoiceSmokeTest、IdleSpeechSmokeTest（会真实启动本地语音服务并合成 WAV）。
- `-IncludeLive` 追加 ConversationSmokeTest、QuickChatSmokeTest、WebSearchSmokeTest（会调用真实 AI 接口、消耗少量额度；需要本机 `%LOCALAPPDATA%\DieqiDesktopPet\config` 已配置 Key，不会打印 Key）。

所有非 live 测试由 `-DataDirectory` 指向 `tests\.test-data`；主脚本在检测到测试开关且未指定数据目录时也会自动使用 `app\voice-runtime\smoke-settings\test-data`，不会改写正式设置/提醒/聊天记录。live 测试使用真实配置读取 API Key，但聊天记录写入 `app\voice-runtime\smoke-settings`，并在结束时停止语音服务。

## 动作相关测试

| 测试 | 覆盖内容 |
|---|---|
| ActionCatalogTest | 动态发现全部 17 套动作；新增临时目录会自动进入 AI 清单、默认启用随机/AI，移除后恢复；不硬编码数量 |
| ActionDirectiveTest | 标准 `[[action:id]]`、中文动作名/别名、全角方括号、行首/行尾、未知动作忽略、JSON action 字段；标记不进入 `zh/en` |
| ActionSmokeTest | 通过反射触发 OnDoubleClick 验证双击切换；临时动作播放/回退；待机随机只选合法动作、到点自动播放并回待机；**基础动作为微笑时也自动随机播放并回到微笑**；**v2.2.1：真实 IdleActionTimer 走 DoEvents 到点触发；快捷输入悬停中仍播放；切换基础动作不重置排期；普通提示气泡短延后/主动气泡让路**；**v2.3.0：AutoWalkTimer 不再按时间触发空闲聊天，只负责自动散步；设置窗新增联网搜索总开关与状态、空闲聊天新规则说明、保存后 settings.version=16/webSearchEnabled**；默认 3 分钟排期、关闭后不播放；AI 标记与气泡时序；语音关闭时仍触发 |
| EmptyStateSmokeTest | 真实 WinForms 打开“待办事项”“提醒”窗口并强制重绘空态插画；通过 UI 线程异常钩子断言无 `ThreadException`（覆盖之前的 DrawCurve 参数类型报错） |
| ContextSpeechTest | 离线 36 项：右键一级菜单新结构（含记忆入口与识屏开关）；11 种情境提示词包含时间/内容/时长等事实且要求双语；指令确认与到点只进入 AI 队列，不直接弹旧纯中文气泡、不写预置助手文案；提醒/倒计时本地立即生效；不再预生成 en/audio；断网时到点/确认只给中性系统通知，开场保持安静 |
| IdleSpeechSmokeTest | 空闲主动说话先进入 AI 情境队列；注入一条合成结果走真实 Piper 语音 + 双语气泡；**v2.4.0 起断言写入聊天历史（role=assistant、kind=idle）且只写一次** |

## 真实 AI 情境发言联调（v2.1.0）

```powershell
# 1) 只验证 11 种场景的 AI 双语台词 + 气泡（真实 API，不朗读）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ContextSpeechSmokeTest

# 2) 指令/弹窗 → 确认 → 到点 全链路（真实 API + 真实 Piper；隔离数据）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -InteractionSpeechSmokeTest
```

- `ContextSpeechSmokeTest` 覆盖 reminder_confirm / countdown_confirm / reminder_due / countdown_due / opening / idle / morning / night / farewell / reminder_missing / command_unclear，逐条打印原文与中文。
- `InteractionSpeechSmokeTest` 覆盖聊天指令倒计时确认、倒计时到点、指令提醒确认、提醒到点、界面倒计时弹窗确认/到点、界面提醒弹窗确认/到点，共 8 次真实语音；断言每句外语+中文均非空、气泡全文包含两者、语音未走静音兜底、界面填写的提醒内容按原值落库。
- 排错：`DIEQI_CONTEXT_TRACE=<文件>` 输出 `QUEUE/START/PROCESS/OK/FAIL/YIELD_FOR_CHAT`；`DIEQI_ACTION_TRACE=<文件>` 输出动作排期/播放/回退。

## v2.2.0 新增测试

离线（均在默认套件中）：

| 测试 | 覆盖内容 |
|---|---|
| MemoryTest | **42 项（v2.4.0）**：长期记忆添加/去重/更新/删除/持久化/禁用、类别推断、提示词注入、明确记住/忘掉指令（含“记住以后叫我阿哲”）、近似匹配、后台抽取 add/update/remove 与去重；新增整段文字保存（空行/重复、保留旧 id、单条 2000 字）、提示词无分类前缀、识屏/空闲整理三套提示词与 `screen`/`idle` 来源、主动搭话入队与最近对话。 |
| AssistantPlanTest | 29 项：提醒意图识别、规划提示词带当前时间/待提醒列表、合成 create/delete/clarify/past 的本地执行与落盘、不存在的 id 不误删、删除确认/找不到提示（区分问时间与找不到）、过期提醒启动只标 expired 不顺延、开场说明、不重复报告、到点只触发一次、重启保持 fired |
| ScreenAwarenessTest | **43 项（v2.3.0）**：默认关闭、摘要去重、23:00–08:00 静默与下个检查点、真实 Windows OCR 图片识字、异步 OCR 调用链/临时文件清理、门控提示词包含 OCR/应用/长期喜好并声明不可信外部数据、忙碌退让、识屏 OCR/门控/话题生成时空闲对话与散步让路、**空闲聊天改为连续 3 次无变化触发（第 1 次基线、第 2 次计数、第 3 次触发；同屏只触发一次；画面变化重置；关闭空闲不触发；只开识屏/只开空闲的监控开关独立；设置窗打开/忙碌时不触发且约 15 秒后重试）**、空闲搭话不占识屏冷却/次数、识屏话题开口后空闲计数清零、**门控无趣但连续 3 次无变化时回退空闲触发**、有意思才入队、冷却内不重复、无趣不打扰、门控忙碌/失败不烧哈希并安排重试、字符串 `"false"` 不误判、跨午夜清零次数、关闭后丢弃 |
| MemoryManagerSmokeTest | **v2.4.0 重写**：真实打开「记忆与习惯」窗口，验证单个多行 TextBox 显示全部 3 条记忆（不再用 ListView）、状态/提示、直接改文字并保存、后台新增实时刷新、后台更新不覆盖 dirty 草稿并提示、保存草稿、清空后空提示；校验 memory.json。 |
| ActionSmokeTest（更新） | 除原动作断言外：设置窗为 6 页；记忆/识屏开关存在；识屏点开状态文字变开启；填间隔 5/冷却 25 保存；settings.json 含 memoryEnabled/screenAwarenessEnabled/间隔/冷却；识屏定时器启动 |

真实 AI（手动单独运行，均写入隔离数据目录，使用正式 API 配置但不改正式记忆/提醒）：

```powershell
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -MemorySmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -AssistantPlanSmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ScreenAwarenessSmokeTest
```

- `MemorySmokeTest`：真实 AI 从“我喜欢喝无糖可乐，通常晚上十一点睡觉，周末喜欢去公园散步，以后叫我阿哲”抽取 4 条（3 类）；再普通聊天问“我平时喜欢喝什么？”，断言 system prompt 注入记忆且 AI 回答提到无糖可乐。
- `AssistantPlanSmokeTest`：问“明天晚上十一点提醒我睡觉” → 规划为明天 23:00、text=睡觉、source=assistant、写入普通 reminders.json；再问“把明天晚上十一点提醒我睡觉的提醒删掉” → 删除并清空列表。
- `ScreenAwarenessSmokeTest`：用一段模拟 OCR 摘录（预算 500 元内写代码的机械键盘）+ 长期记忆，真实调用兴趣门控；断言 interesting=true、进入 `screen_interest` 队列、AI 生成非空双语台词并渲染。实际前台窗口截图/OCR 路径由离线测试的 Windows OCR 真实图片与异步调用链验证；桌宠正式运行时由 `screen_ocr.ps1` 捕获当前前台窗口。
- 排错：`DIEQI_MEMORY_TRACE`、`DIEQI_ASSISTANT_TRACE`、`DIEQI_SCREEN_TRACE` 均可指定日志文件（默认不写）。

## v2.2.1 新增验证

- **随机动作真实计时/悬停回归**（`ActionSmokeTest`）：用真实 `IdleActionTimer` 在 `DoEvents` 消息循环里等一次到点，而不是只手动调用 `Update-IdleActionTimer`；覆盖快捷输入悬停中仍播放、切换基础动作不重置既有排期、普通提示气泡 15 秒短延后、主动发言气泡让出本轮。
- **识屏/空闲协调**（`ScreenAwarenessTest`）：识屏 OCR、门控、话题生成期间空闲对话和散步让路；空闲入队后启动共享冷却、识屏入队后空闲顺延；门控完成时正忙/失败不写哈希、不扣次数/冷却，15/30 秒后重试；`interesting` 字符串 `"false"` 不误判；跨午夜保存/重启清空昨日计数。
- **真实隔离运行**（`%TEMP%\dieqi-v221-live-idle-after`、`dieqi-v221-screen-live`）：3 分钟随机动作真实 PLAY/RESTORE trace；1 分钟识屏真实前台窗口 OCR（`chars=40`）→ 门控 YES → 双语 `screen_interest` → TTS wav。证据见 `..\验收资料\蝶祈-v2.2.1-*`。
- **模型切换**：`ai-config.json` 使用 `deepseek-flash` + `extraBody={"thinking":{"type":"disabled"}}`，真实 chat_request / 情境/门控调用不出现 `reasoning_content`；旧名 `deepseek-chat` 已在本次切掉，安装程序模板同步更新。

## v2.5.0 新增验证

- **UI 七屏总览（`UiScreensTest`，默认第 18 项）**：真实打开气泡（完成态 + 思考态）、快捷输入条、聊天（440×720，含参考来源）、待办（420×520，3 行）、提醒与倒计时（440×680，提醒 3 条 + 倒计时空闲/进行中）、记忆（440×520）、偏好设置（500×520 + 5 页互斥切换）、动作选择（440×900，17 行并点击切换动作）并断言关键内容；`-CapturePath` 时同时保存控件截图与窗口外扩 24px 的真实桌面合成截图（核对 DWM 圆角/阴影/透明）。
- **气泡不闪/不溢出**：断言气泡窗口 `Region` 为空（改用逐像素分层窗口），思考气泡圆点行高完整落在气泡主体内；屏幕截图确认四角透明无白框（修复 `GetHbitmap` 丢 alpha 后用 32bpp DIB + `UpdateLayeredWindow`）。
- **窗口拖动/缩放**：左边缘 `WM_NCHITTEST` 返回缩放命中（10–17）；待办/记忆/设置拉伸后输入框、行宽、编辑框、卡片、底部按钮尺寸自适应；记忆窗口窄宽度按钮不重叠。
- **提醒与倒计时**：提醒页不再有专注倒计时卡片；倒计时页空闲态显示 `− 25 + 分钟` 与水平居中的「开始 25 分钟专注」；把输入改为 40 后 `CountdownPresetMinutes=40`、`TimeText=40:00`、按钮文案同步；进行中隐藏时长调节、显示居中「取消倒计时」。
- **角色设定**：设置窗「角色设定」页多行输入框存在且带出当前文本；`ActionSmokeTest` 改值保存后从 `ai-config.json` 读回 `personaPrompt`。
- **右键菜单**：`ContextSpeechTest` 断言一级菜单为 8 项（含分隔线）：`和我说话…|待办事项…|提醒与倒计时…|记忆与习惯…|动作|---|声音：开|设置…|---|退出桌宠`，旧调试入口不再出现，`OnOpening` 刷新「声音：开/关」；`UiScreensTest` 断言菜单字体为界面字体、无 Region 且可弹出。
- **隐藏旧参数不被覆盖**：`ActionSmokeTest` 断言界面不再显示动作间隔/识屏间隔/冷却/记忆开关，但保存后 `idleActionIntervalMinutes=5`、`screenAwarenessIntervalMinutes=4`、`screenAwarenessCooldownMinutes=15`、`memoryEnabled=true` 原样保留并已写入 `settings.json`。
- **免打扰时段**：`ActionSmokeTest` 把区间改为 `22:30–07:15` 保存，断言持久化且 `Test-ScreenAwarenessQuietNow` 按新时段判断（23:00/07:14 静默，07:15/12:00 不静默）。
- **全套**：`tests\run-tests.ps1 -IncludeVoice -PowerShellExe <Windows PowerShell 5.1>` 共 **20/20 PASS**；真实链路 `QuickChatSmokeTest`、`ConversationSmokeTest`、`WebSearchSmokeTest`、`ContextSpeechSmokeTest`、`InteractionSpeechSmokeTest`、`IdleSpeechSmokeTest`、`VoiceSmokeTest` 均通过。

## v2.4.0 新增验证

- **开关状态可见**（`ActionSmokeTest`）：设置窗顶部状态汇总存在且为 `当前状态：…` 形式；每个自绘开关 `AccessibleName` 带「当前：开/关」；点击随机动作/识屏开关后汇总和徽标同步变化。`ContextSpeechTest` 通过反射触发右键 `Opening`，断言自动散步/空闲说话/识屏/联网搜索等标题都带「（当前：开/关）」。
- **主动发言进入聊天记录**（`ContextSpeechTest`）：`Add-ContextSpeechToChatHistory` 写入 `idle`/`screen_interest`（role=assistant、kind 标记）；再写入用户消息后，按普通聊天同样规则取最近 20 条，断言这 3 条顺序正确、主动台词在列。`IdleSpeechSmokeTest` 真实走完合成结果后断言历史 +1、最后一条是 `idle` 助手台词。
- **真实 AI 接话验证**：预置 `smoke-settings/chat-history.json` 一条 `kind=idle` 的日文+中文主动台词（“刚才我们在聊数字图像处理呢”），运行 `-ConversationSmokeTest` 发“你刚才对我说了什么？”，AI 复述出了“数字图像处理”。说明主动台词已进入普通聊天实际发送的 messages。
- **长期记忆文字框**（`MemoryManagerSmokeTest`）：见上表；同时把 `Save-Memory` 改为原子替换。旧 OwnerDraw 列表的“内容消失”根因见 `..\CHANGELOG.md` v2.4.0：逐像素核对后为子项自绘回调被跳过，不是数据丢失。
- **识屏/空闲整理提示词与来源**（`MemoryTest`）：`Get-MemoryExtractionMessages -Source screen` 带 `ocrExcerpt`/应用/标题/topic 与“不能只因为看了就推断长期偏好”“桌宠自己的话不算证据”；`-Source idle` 只带 `recentConversation`、不含 OCR；`Apply-MemoryExtractionResult -Source` 将新增来源标为 `screen`/`idle`；`Request-ProactiveMemoryExtraction` 入队字段与最近对话正确。
- **真实 AI 识屏整理**（`MemorySmokeTest`）：在普通聊天抽取+注入后，追加一次 `-Source screen` 整理（OCR 摘录为数字图像处理课程笔记），真实返回 `[goal] 正在学习数字图像处理课程`，来源 `screen`，写入 `memory.json`。
- **全套**：`tests\run-tests.ps1 -IncludeVoice` **19/19 PASS，共 331 项 `OK:` 断言**。设置/记忆界面截图可用 `-SettingsSmokeTest`/`-MemoryManagerSmokeTest -CapturePath` 生成（150% DPI 下内置屏幕截图可能裁切，验收截图可用 `DIEQI_SCREENSHOT_DRAWTOBITMAP=1` 走 DrawToBitmap）。

## v2.3.0 新增验证

- **DeepSeek 联网搜索（`WebSearchTest`，离线）**：官方 `deepseek-flash` + 关闭思考才启用；非官方地址/其他模型/开启思考自动跳过；「别搜 / 不用查 / 不要联网」当轮跳过且普通聊天不误判；每日 30 次上限/跨天清零/持久化；实时问题识别与普通闲聊区分；没搜却回答“不知道/没听过”或实时问题不搜就答时自动重试一次；已搜过/未启用/已重试不再重试；payload 中 `extraBody.tools` 为 `deepseek_web_search` 且覆盖冲突项、不强制 `tool_choice`、非主请求不带 tools；规则/日期/来源提示包含当前日期、实时优先、普通闲聊直接答、不念网址、来源只在聊天窗口显示。
- **真实联网搜索（`WebSearchSmokeTest`）**：用真实 DeepSeek 配置在隔离数据目录聊“今天上海的天气怎么样？”；断言实际 `WebSearchCount>0`、聊天窗口出现“参考来源”与 URL、聊天历史/台词不包含来源 URL；随后发“别搜，今天北京的天气怎么样？”，断言搜索次数不再增加。人工联调日志见 `..\验收资料\蝶祈-v2.3.0-*`。
- **真实语音停顿修复**：`app\voice-lite\tts_server.py` 保留假名/标点交 Piper 断句，`SynthesisConfig.sentence_silence=0.45`，`noise_scale=0.6`、`noise_w_scale=0.35`；`VoiceSmokeTest`、`IdleSpeechSmokeTest` 通过。
- **空闲重做**：`ScreenAwarenessTest` 从 29 项增至 43 项（新增 14 项连续无变化/忙碌退让断言）；`ActionSmokeTest` 将原“到点触发空闲聊天”改为验证 AutoWalkTimer 只散步、不产生空闲台词，并新增“全新启动默认均关闭”；`tests\run-tests.ps1 -IncludeVoice` 共 19 项全部 PASS。

## 真实 AI 动作联调

```powershell
$env:DIEQI_CHAT_SMOKE_PROMPT = "我想听你唱歌，请用一句话回答我。"
$env:DIEQI_CHAT_SMOKE_EXPECT_ACTION = "sing"
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ConversationSmokeTest
Remove-Item Env:DIEQI_CHAT_SMOKE_PROMPT, Env:DIEQI_CHAT_SMOKE_EXPECT_ACTION
```

- `DIEQI_CHAT_SMOKE_EXPECT_ACTION` 可设为动作 id（`shy`、`sing`、`sleep-pillow`、`funell`、`pray`、`crystal` 等）或 `NONE`（断言不应播放动作）。
- 设置 `DIEQI_DEBUG_RAW_REPLY=<文件>` 可把 AI 原始回复写到调试文件（仅调试用，文件在图示目录内、不会进入安装包）；`DIEQI_DEBUG_SYSTEM_PROMPT` 同理可保存 system prompt。

## 手工检查建议（每次大改版）

- 双击桌宠 3 次，确认依次切换动作、画面无黑底/裁切、重新启动后仍保持所选动作。
- 右键菜单检查（v2.5.0）：一级项为 8 项「和我说话… / 待办事项… / 提醒与倒计时… / 记忆与习惯… / 动作 / 声音：开|关 / 设置… / 退出桌宠」；不再出现旧「AI 接口设置」「提醒」「倒计时」等旧项与开发/调试入口；「动作」直接弹出动作选择窗。
- 打开「设置…」（v2.5.0）：500×520 小窗，左侧 5 页「AI 接口 / 角色设定 / 陪伴与互动 / 声音与形象 / 作息与提醒」互斥切换；改一个开关后点取消，确认运行状态不变；拉伸窗口检查卡片/输入框/按钮自适应。
- 界面手感（v2.5.0）：窗口四角应为平滑圆角、无白边/颗粒、可拖动标题和空白处、可拖四边/四角缩放；气泡逐字出现时不闪烁、四角透明（非白块）；思考中三个圆点完整在气泡内。
- 提醒与倒计时（v2.5.0）：提醒页只显示提醒列表与输入框，没有专注倒计时卡片；切到「倒计时」页才能改时长（`− 25 +` 或直接输入 1–180，默认 25），开始按钮居中；开始后隐藏时长调节、显示圆环与取消按钮。
- 「记忆与习惯…」：添加一条、编辑、删除、清空；重启后仍保留；聊天说“记住：我不吃香菜”后立即出现并确认；关闭长期记忆后确认不再注入。
- 口语“明天晚上十一点提醒我睡觉”：确认提醒列表出现明天 23:00 / 睡觉；再说“把…删掉”确认消失；手改 reminders.json 放一条昨天 pending 后重启：应显示「已过期」且开场说明，不补发、不改到今天/明天。
- 开启「识屏主动聊天」，在浏览器打开与长期兴趣明显相关的内容，等待一次检查（间隔/冷却按设置）；确认只在有意思时主动搭话；关闭后不再做兴趣判断；锁屏/聊天/夜间不主动。
- v2.3.0 空闲聊天：只开「空闲时主动说话」，在浏览器保持同一页面不动；按间隔检查，连续 3 次画面没变应主动搭话一次；同一页面继续不动不会再有第二句；切换页面后重新计数；关闭空闲后不再因画面不变搭话；只开「识屏主动聊天」时画面不变不会触发空闲。
- v2.3.0 联网搜索：普通聊天问“今天上海的天气怎么样？/最近有什么新闻？”，确认回复基于搜索、聊天窗口出现“参考来源”；说“别搜，今天天气怎么样？”确认不再搜索；设置 →「AI 与角色」关闭「允许联网搜索」或右键「联网搜索」后不再联网；问“今天好累啊，陪我聊会儿”不应搜索。
- v2.2.1：把鼠标停在桌宠上出现快捷输入条并保持不动，等随机动作到点仍应播放；双击改变基础动作后既有倒计时不重置；出现普通提示气泡后约 15 秒内应补上空闲搭话。
- v2.2.1：同时打开空闲主动说话与识屏，等两者都到点：不应同时两句；识屏 OCR/门控时先让识屏完成；识屏说完后空闲轮次顺延；聊天/设置打开时识屏延后 15 秒再试。
- 在设置里打开提醒弹窗，填一个 1–2 分钟后的提醒并创建：确认气泡应显示日语原文 + 中文并朗读，而不是旧的纯中文“已设置提醒…（语音生成中）”；倒计时弹窗同理。
- 在聊天框发“倒计时 1 分钟”或“1分钟后提醒我喝水”：确认双语 + 语音；到点再收到 AI 生成的双语提醒；提醒到点不应追加聊天历史。
- 断开网络/清空 Key 后创建提醒：确认显示「系统通知：…」、不朗读；到点显示「提醒到点了：…」；恢复网络后下一事件恢复 AI 台词。
- 双击桌宠/等待 3 分钟，确认空闲随机动作仍正常（与基础动作无关）。
- 发“你好可爱”观察害羞动作与气泡/语音同时出现；发“1+1 等于几”确认不播动作。
- 语音播放中关闭窗口或更新时，确认进程清理/重启正常。
