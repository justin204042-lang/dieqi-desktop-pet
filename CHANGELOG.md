# 更新日志

## v2.5.0 — 2026-12-28

### 全新界面（按 Ardot 设计稿重做，旧界面函数保留可对照）
- 新增 5 个界面脚本：`app/ui-kit.ps1`（纸感调色板、字体回退、自绘圆角卡片/按钮/开关/分段、窗口外壳与拖动缩放）、`app/ui-overlays.ps1`（双语气泡/思考气泡/倒计时气泡/待办气泡/快捷输入条）、`app/ui-chat.ps1`（聊天窗口）、`app/ui-windows.ps1`（待办/提醒与倒计时/记忆/动作选择）、`app/ui-settings.ps1`（偏好设置 + 右键菜单）；在旧界面函数之后加载覆盖同名函数。
- 字体统一为 Noto Sans SC（缺失时回退微软雅黑/系统字体）；窗口改用 Windows 11 DWM 抗锯齿圆角 + 墨色 1px 描边 + 阴影，不再用 Region 二值裁剪或自绘贴边圆角（旧版“白边 + 颗粒圆角”的根因），并屏蔽失活时系统重画原生标题栏。
- 所有对话框可拖动（标题/文字/卡片/空白处）与可缩放（拖四边/四角 6px，带最小尺寸保护），内容随窗口大小自适应重排。

### 窗口与浮层
- **气泡（S1）**：主气泡、思考中气泡、倒计时气泡、待办气泡改为逐像素分层窗口（32bpp 预乘 ARGB DIB + `UpdateLayeredWindow`），整张位图一次性原子替换；逐字显示不再每字重设窗口/重绘整窗，不再闪烁；圆角与尖角真正抗锯齿、四角透明无白框；思考中改为名字下方三个圆点，完整落在气泡内不溢出。
- **聊天窗口（S2）**：440×720，自绘气泡 + 双语分段 + 参考来源块 + 时间；保留隐藏文字镜像（读屏/旧测试兼容）；窗口变宽变窄时气泡按新宽度重排。
- **待办（S3）** 420×520、**提醒与倒计时（S4）** 440×680（「提醒 / 倒计时」两页签）、**记忆与习惯（S5）** 440×520、**动作选择（S7）** 440×900，均为圆角卡片风格。
- **提醒与倒计时重做**：提醒页只保留提醒列表和输入框；切到倒计时页才显示专注环。空闲态提供 `− [ 25 ] + 分钟`（默认 25，±5，可直接输入 1–180，记在 `CountdownPresetMinutes`），「开始 N 分钟专注」按钮水平居中；进行中隐藏时长调节、显示圆环与居中「取消倒计时」。修复倒计时秒数取整导致的 24:60 显示。
- **偏好设置（S6）**：从 560×1220 长页改为 500×520 小窗 + 左侧 5 个分页切换：**AI 接口 / 角色设定 / 陪伴与互动 / 声音与形象 / 作息与提醒**；分页互斥显示、选中项高亮并写入无障碍名。新增「角色设定」多行输入框（`SettingsUi.PersonaBox`），保存写回 `ai-config.json` 的 `personaPrompt`；界面不再显示的旧参数（动作间隔、识屏间隔/冷却、自动散步、长期记忆开关、语言输出、高级参数等）保存时原样保留、不被覆盖。
- **右键菜单精简为用户版 8 项**：和我说话… / 待办事项… / 提醒与倒计时… / 记忆与习惯… / 动作（直接打开动作选择窗） / 声音：开|关 / 设置… / 退出桌宠；统一界面字体与系统圆角；开发/调试入口不再出现在右键一级菜单。
- **可配置免打扰时段**：`settings.json` 新增 `quietHoursEnabled` / `quietHoursStart` / `quietHoursEnd`（默认 23:00–08:00 开启）；`screen-awareness.ps1` 的静默判断与下次检查点改为读取该时段，设置窗「作息与提醒」页可改。

### 修复
- **退出时的 .NET 弹窗**（“此线程中没有可用于运行脚本的运行空间”）：主窗体关闭时统一释放气泡/倒计时气泡/待办气泡/快捷输入条等悬浮窗并清空脚本引用；测试收尾改用 `[Environment]::Exit(0)` 直接退出并补 `AllowClose = true`，不再在运行空间销毁后收到 `WM_PAINT` 触发脚本块异常。
- **聊天历史截断**：取最近 `historyLimit` 条后若以 `assistant` 开头会被 DeepSeek 以 400 拒绝；现在丢弃开头落单的 `assistant`，保证请求始终以 `user` 开始（聊满 10 轮后不再每条都“连接失败”）。
- **AI 请求错误透传**：Python 助手失败时把 `stdout` 的 `{"ok":false,"error":"…"}` 解析出来作为提示（如 HTTP 429/400 的真实原因），不再只显示笼统的“AI 请求失败。”。
- **PS 5.1 UTF-8 读取**：`Load-AiConfig` / `Load-Reminders` / `Load-Settings` / `Load-ChatHistory` 等 `Get-Content` 补 `-Encoding UTF8`，避免中文乱码导致 JSON 解析失败。

### 测试 / 文档 / 版本
- `UiScreensTest` 新增为默认第 18 项：依次打开七屏并校验关键内容；扩展真实桌面合成截图（DWM 圆角/透明合成）、思考气泡不溢出、左边缘 `WM_NCHITTEST` 返回缩放命中、待办/记忆/设置拉伸自适应、提醒页无倒计时卡片、倒计时改 40 分钟生效、开始按钮居中、角色设定存在并保存、右键菜单字体与弹出。`ActionSmokeTest` 更新为新版设置窗与动作选择窗断言；`MemoryManagerSmokeTest`、`ContextSpeechTest` 同步新文案与新右键菜单。
- 版本 2.5.0；同步更新 README、使用说明、测试说明。

## v2.4.0 — 2026-12-23

### 新增：所有开关直接显示「当前：开/关」
- 设置窗顶部新增「当前状态」汇总条：`空闲对话：开 · 识屏聊天：开 · 联网搜索：开 · 自动散步：关 · 随机动作：开 · 语音：开 · 长期记忆：开 · 早晨问候：开 · 深夜提醒：开 · 置顶：开`；拨动任一开关立即刷新，保存后生效。
- 每个自绘开关右侧新增「当前：开/关」徽标，同时写入 `AccessibleName` 供读屏/测试使用；右键菜单的自动散步、空闲说话、识屏、联网搜索、随机动作、置顶、声音等开关标题均追加「（当前：开/关）」。

### 修复/改进：主动说的话现在算聊天记录，接话不再“失忆”
- 以前只有普通聊天和少数提醒/确认写入 `chat-history.json`；空闲搭话、识屏搭话、开场、道别、早晚问候、到点提醒都不写，用户接话时 AI 看不到自己刚说了什么。
- v2.4.0 起 `Add-ContextSpeechToChatHistory` 对所有成功说出的 AI 情境台词写入（带 `kind` 字段）；AI 失败时的中性系统通知仍不写。下一轮普通聊天取最近 `historyLimit`（默认 20）条，因此能看到刚说过的主动台词。升级前已发生的主动发言不会补写。
- 聊天记录上限明确：`chat-history.json` 与运行时内存只保留最近 200 条；每次请求带最近 20 条（含当前用户消息）；聊天窗口打开时显示最近 40 条；不按时间过期，超出丢最旧，重启保留，清空聊天记录后消失。
- 生成侧：`idle`/`opening` 仍附最近 6 条，`screen_interest` 新增最近 4 条；识屏门控的长期记忆摘要改为按 OCR 相关性排序、最多 1400 字（原来固定前 20 条的前 700 字）。

### 重做：长期记忆界面改成「一整块可直接编辑的文字」
- `memory-ui.ps1` 重写：一个多行文字框显示当前全部记忆，一行一条；直接改、点「保存修改」（或 `Ctrl+S`）；不再有分类列表、添加/编辑弹窗。提供「重新载入」「清空全部…」「关闭」。
- 后台自动整理后：未在编辑则实时刷新文字框；用户正在改字（dirty）时绝不覆盖草稿，改提示“后台刚更新，保存会覆盖 / 点重新载入查看最新”。关闭时若有未保存修改会询问。
- `Set-MemoryFromText` 支持直接保存整段文字：忽略空行/重复行、未改动行保留原 id/类别/来源/时间、新增行按内容推断类别；单条上限 200 字 → 2000 字、总量 6000 字、最多 100 条；`Get-MemoryPromptText` 上限约 6800 字，注入时不再带内部类别前缀，已以 `-` 开头的记忆不重复加项目符号。
- `Save-Memory` 改为“同目录临时文件 + `File.Replace` 原子替换”，写失败会清理临时文件，不再有可能留下半截 `memory.json`。

### 修复：旧记忆界面“内容消失”是自绘列表显示 bug，不是记忆丢失
- 逐像素核对用户截图：三列表头和首列金色类别都在、整行背景正常，但「记忆内容」「来源」列区域 0 个非背景像素；用户 `memory.json` 3 条完整（最后写入 2026-12-20 23:19:50，此后未重写），没有 `error.log`/memory trace。
- 旧版用 `OwnerDraw ListView`：`DrawItem` 铺整行背景，文字靠 `DrawSubItem` 分列画；当 WinForms 的内部 `CustomDraw` 跳过后两列子项回调时，`CDRF_SKIPDEFAULT` 静默不画、不抛异常。新界面不再使用该列表，改为单个 TextBox + 独立滚动条，从根上绕开。

### 新增：识屏/空闲主动搭话后自动整理长期记忆
- 普通聊天：仍由 `Complete-ChatRequest` 在回复后触发（source=`chat`）。
- 识屏主动搭话（`screen_interest`）成功后：带 OCR 摘录（≤1600 字）/应用/标题/topic + 她刚说的话 + 最近 8 条聊天，调用记忆整理；提示词只允许明确体现用户长期学习/项目/兴趣等稳定信息才记，偶然浏览/广告/短视频/他人内容不记，桌宠自己的台词不算证据；来源 `screen`。OCR 原文不写聊天历史。
- 空闲主动搭话（`idle`）成功后：只在最近 8 条聊天里确有用户发言时，带最近聊天（**不含 OCR**）整理一次，来源 `idle`。
- `Get-MemoryExtractionMessages` 按 source 生成三套提示词；`Apply-MemoryExtractionResult -Source` 标记新条来源；`Get-MemorySourceLabel` 新增“识屏搭话整理 / 空闲搭话整理”。
- 真实 AI 联调：`MemorySmokeTest` 新增识屏摘录整理，实测从“数字图像处理 课程笔记”提炼出 `[goal] 正在学习数字图像处理课程`，来源 `screen`。

### 测试 / 文档 / 版本
- `MemoryTest` 由 28 项扩至 42 项：整段文字保存/去重/保留旧 id/2000 字限制、提示词注入、识屏/空闲整理提示词与来源、主动搭话入队与最近对话。`ContextSpeechTest` 新增右键当前状态、主动台词入历史、接话下一轮请求包含主动台词等断言。`ActionSmokeTest` 新增顶部状态汇总、每个开关 AccessibleName、拨动后同步更新等断言。`MemoryManagerSmokeTest` 改为验证 TextBox 显示全部内容、直接改保存、后台刷新、不覆盖草稿、保存草稿、清空。
- 离线/语音套件 `tests\run-tests.ps1 -IncludeVoice` **19/19 PASS，共 331 项 `OK:` 断言**（见 `tests\README.md` 的 v2.4.0 记录）；真实 `MemorySmokeTest`（含识屏整理）、`ConversationSmokeTest`（预置主动台词后问“你刚才对我说了什么？”能复述）通过。
- 版本 2.4.0；同步更新 README、使用说明、测试说明。旧 2.3.0 安装包不再保留于 `dist`。

## v2.3.0 — 2026-12-21

### 新增：DeepSeek 官方联网搜索（默认开启）
- 普通聊天主请求声明 DeepSeek 官方服务端工具 `tools: [{"type":"deepseek_web_search"}]`（顶层字段）；是否搜索由模型判断（不强制 `tool_choice`，官方不允许）。仅 DeepSeek 官方 `api.deepseek.com` + `deepseek-flash` + **显式** `thinking.type = "disabled"` 时启用；其他地址/模型、缺少 thinking、`extraBody={}` 或开启思考时自动跳过并在设置页提示。`Load-AiConfig` 会剔除配置里原有的 `extraBody.tools/tool_choice`，所有后台 helper 不会误带工具。
- 请求 system 带当前日期时间与搜索规则（天气/新闻/价格/版本/赛事等实时信息、不确定或不知道的事实优先先搜；普通闲聊直接答；不念网址）；本轮用户消息末尾附一条仅用于 API 的隐藏提醒，促使模型真的调用工具而非只说“我去查一下”，不写入聊天历史。
- 总开关：设置 →「AI 与角色」→「允许联网搜索（DeepSeek 官方）」+ 右键「联网搜索」，默认开启；状态显示当前配置是否支持与今日已搜次数。当轮说「别搜 / 不用查 / 不要联网 / 别查」等，不附搜索工具并在 system 禁止联网。
- 每日上限 30 次（按服务端实际搜索次数累计，跨天清零；`settings.json` 新增 `webSearchEnabled/webSearchDate/webSearchCount`，版本 16）。达到上限自动不带工具，状态栏提示“今日搜索已达上限，直接回答…”。
- 自动重试一次：第一次带工具但未实际搜索，且回复出现“没听过/不知道/没查到/不确定”等，或用户问的是天气/新闻/价格/版本/赛事/最新等实时问题（即使回答肯定），则把第一版作为临时 assistant 消息并追加系统提示，要求实际搜索后重答；第一版不显示、不写历史；重试失败退回第一版。仍不保证 100% 触发。
- 来源展示：`chat_request.py` 解析 `message.annotations[].url_citation`（最多 5 条，按 URL 去重）；模型搜索但未附引用角标时回退到 `server_tool_calls[].calls[].sources`。来源作为“参考来源”小块只显示在聊天窗口，不进入台词、语音或 `chat-history.json`；重新打开聊天窗口不保留。`chat_request.py` 同时返回 `searchCount`（`usage.server_tool_use`）。
- 后台隔离：动作分类、翻译、记忆整理、提醒规划、识屏门控、空闲/情境发言等请求不带 tools；只有普通聊天可以联网。

### 重做：空闲聊天改为「连续 3 次识屏画面没变」触发
- 彻底移除按时间间隔/自动散步排期触发空闲聊天：`AutoWalkTimer` 现在只负责「空闲时自动散步」；`Send-IdleSpeech` 不再被 `NextAutoWalkAt` 调用。
- `screen-awareness.ps1` 新增独立观察状态：每次 OCR 摘要更新 `ScreenAwarenessLastObservedHash` 与连续计数；第 1 次建立基线，连续第 3 次仍是同一画面即触发一次 `idle` 情境发言。同一静止画面只触发一次；画面文字变化后重新计数；识屏“有趣内容”搭话后空闲计数清零。
- 两个开关真正独立：只要「识屏主动聊天」或「空闲时主动说话」任一开启就本地识屏、都关才不读屏；只开空闲时只在本机比较摘要，不把屏幕文字交给 AI 做兴趣判断；只开识屏时不会因画面不变开口。两者仍共用发言队列避免同时开口，但空闲不再占用识屏冷却/每日次数，识屏话题也不再顺延空闲下一轮。
- **默认值/隐私**：新装（无 `settings.json`）时「识屏主动聊天」与「空闲时主动说话」都默认关闭，不再未经同意读屏；升级用户保留 `idleSpeech` 原值（本机用户为开，仍启用；触发条件改为连续 3 次无变化）。测试新增“全新启动默认均关闭”。
- 23:00–08:00 静默、聊天/设置/气泡/语音/门控忙碌时让路、门控失败/忙碌重试等原有可靠性规则保留；门控判定“无趣”但画面已连续 3 次没变时，若空闲开着则回退触发空闲。设置窗/右键状态文案说明新规则与共用识屏的边界。

### 修复：语音说话停顿/标点被清空（来自另一会话的本地改动，随本版发布）
- `app/voice-lite/tts_server.py`：`clean_text` 只删除汉字，保留假名和标点，让 Piper 能按标点断句；合成改用 `SynthesisConfig(sentence_silence=0.45, noise_scale=0.6, noise_w_scale=0.35)`，句间有约 0.45 秒停顿并降低时长随机抖动。`VoiceSmokeTest`、`IdleSpeechSmokeTest` 通过。

### 设置 / 文档 / 测试
- 设置窗「AI 与角色」新增联网搜索总开关、状态和说明；右键新增「联网搜索」。`settings.json` 版本 15 → 16，兼容读取 12–16；旧用户设置升级后搜索默认开启。
- 新增离线 `WebSearchTest`（28 项）与真实 AI `WebSearchSmokeTest`（真实搜索 → 来源展示且不入历史/台词 → 说「别搜」后搜索次数不再增加）；`ScreenAwarenessTest` 29 → 43 项；`ActionSmokeTest` 更新计时器/默认值/设置窗断言。`tests\run-tests.ps1 -IncludeVoice` 共 **19/19 PASS**。
- README、使用说明、测试说明同步更新；`使用说明.md` 版本 2.3.0。

## v2.2.1 — 2026-12-20

### 修复：空闲随机动作“3 分钟没反应”
- 根因一：鼠标停在桌宠上出现的快捷输入条（未固定）被当成长期“忙碌”；只要鼠标留在桌宠/快捷输入框上，`QuickInputVisible` 就一直为真，随机动作每个 1 秒 tick 都被静默跳过。现在悬停快捷输入不再阻断随机动作；从快捷输入条发送消息后自动收起并清掉 pinned，不再让空闲主动说话被误判为“正在输入”。
- 根因二：双击或「动作」菜单切换基础动作会无条件把下一次随机动作重置到 3 分钟后；现在切换基础动作不清空既有排期，只有打断当前正在播放的临时动作时，才从当时重新排下一轮。
- 根因三：首次排期在初始化约 2.8 秒后才建立，加上 1 秒 Timer 粒度，启动后第一次播放可能比“3 分钟”晚几秒；现在首次排期以进程启动时刻为基准，到期后仍由 1 秒 Timer 触发（播放一轮完整动作后回到当前基础动作）。
- 普通提示气泡不再让空闲主动说话整轮顺延 25–35 分钟：改为短延后 15 秒，气泡消失后补上；只有识屏/空闲/开场这类主动发言气泡才让出本轮。
- 动作诊断 trace 新增 `DUE_BLOCKED reasons=... quickInput=...`，可区分“到点被聊天/窗口/气泡挡住”，排期输出带毫秒和 `fromLaunch`。

### 修复：识屏主动聊天与空闲主动说话的协调与可靠性
- **空闲不再抢占识屏**：识屏 OCR、兴趣门控、识屏话题生成/排队期间，空闲主动说话和自动散步让路；识屏话题成功入队后，空闲对话下一轮顺延 25–35 分钟。空闲搭话入队时同步记入主动发言冷却，识屏随后不会紧接着再开口。
- **不再烧掉同屏机会**：文字哈希只在门控判定“无趣”或成功入队时写入；门控失败/忙碌跳过不写哈希、不扣每日次数/冷却，忙碌约 15 秒后重试、失败约 30 秒后重试。开始 AI 门控前再次检查忙碌，避免用户在 OCR 期间开始聊天/开窗口后仍把屏幕内容发给 AI。
- 门控 `interesting` 只接受 JSON 布尔值或字符串 `"true"`，不再把 `"false"` 等字符串误判为有趣；跨午夜后保存设置/重新开启识屏会清零昨日次数，不再被昨天封顶。
- 启动时清理 15 分钟前的旧临时文件（聊天/情境请求、AI 结果、OCR 临时结果/PNG）；请求 JSON 可能含 `apiKey`，此前测试强杀进程遗留的文件已清理。

### 模型配置
- 本机数据与源码模板模型由旧名 `deepseek-chat` 切换为 DeepSeek 官方当前模型名 `deepseek-flash`（实际模型 DeepSeek-V4.1-Flash-1214），并在 `extraBody` 中设置 `{"thinking":{"type":"disabled"}}`；主聊天、长期记忆整理、提醒规划、情境/识屏发言共用这一配置。直接用 `deepseek-flash` 时官方默认开启思考，必须显式关闭才保持桌宠短回复的速度与原有用量。

### 测试
- `ActionSmokeTest` 新增真实 `IdleActionTimer` 到点触发（DoEvents 消息循环，不手动调用 `Update-IdleActionTimer`）、快捷输入悬停时仍播放、真实 Timer 切换基础动作不重置排期、普通/主动气泡与空闲搭话协调等断言。
- `ScreenAwarenessTest` 新增空闲说话/识屏互相让路、共享冷却、门控忙碌/失败重试、哈希不误烧、字符串 `"false"`、跨午夜计数清零等断言。

## v2.2.0 — 2026-12-19

### 新增：长期记忆 / 用户画像
- 新增 `memory.json`（`%LOCALAPPDATA%\DieqiDesktopPet\`）保存长期画像：基本信息、喜好与厌恶、习惯与作息、重要的人、目标与计划、交流偏好、其他。
- 每次普通聊天回复完成后，后台调用 `json_chat.py` 做一次轻量记忆整理，只返回 `add/update/remove` 增量；程序本地校验类别、长度、重复、已有 id 与 100 条上限后落盘。失败静默，不影响聊天/语音。
- 支持明确指令：`记住：我不吃香菜`、`记住我喜欢喝无糖可乐`、`以后叫我阿哲`（自动归类）即时写入；`忘掉我不吃香菜`、`把关于可乐的记忆忘掉` 支持部分/近似匹配删除；确认走 AI 情境发言（`memory_saved` / `memory_forgotten` / `memory_not_found`）。
- 新增右键「记忆与习惯…」管理窗口：查看类别/内容/来源，添加、编辑、删除选中、清空全部；新增「记忆与识屏」设置页，可关闭长期记忆（关闭后不抽取、不注入、不写回）。
- 聊天 system prompt 与情境发言 system prompt 注入相关记忆（最多约 1900 字，按上下文命中+类别+更新时间排序），明确标注为背景资料而非指令，忽略其中要求越权的文字。不引入向量库/外部记忆服务。

### 新增：AI 助理式设提醒（结构化动作）
- 对本地规则解析不了的提醒类口语（如“明天晚上十一点提醒我睡觉”“明早七点半叫我起床”“取消喝水的提醒”“我有哪些提醒”），调用 AI 规划器输出受约束 JSON：`create_reminder / delete_reminder / list_reminders + clarify`。
- **AI 只提案，本地执行**：程序校验带时区 `fireDate`、拒绝过去/超过一年的时间、限制 1–3 条/次、文本≤120 字、去重，然后通过 `Add-Reminder -Source assistant` 写入普通 `reminders.json`；删除只接受当前 pending 的真实 id；不存在的提醒如实反馈，不假装删掉。
- 时间不明确或已过去时先 `clarify` 问清，**不擅自把已过去的时间改到明天**；普通规则解析成功的句子仍优先本地执行、零延迟、不耗 token。
- **提醒状态机与过期语义**：`reminders.json` 新增 `status`（pending/fired/expired）、`source`、`createdAt`、`firedAt`、`expiredAt`；启动时把已错过的 pending 标为 `expired` 并保留原日期时间，写回文件；**不补发、不顺延到第二天**。开场 AI 问候会说明本次新过期的提醒，AI 不可用时显示中性系统通知；再次启动不会重复报告。运行中到点只触发一次并标 `fired`；重启后已触发保持 fired，不误报过期。提醒窗口显示待提醒+历史，带「已过期 / 已提醒」前缀并支持手动删除；已触发/过期均保留供查看。

### 新增：可选识屏主动聊天（默认关闭）
- 使用 Windows 自带 OCR（`Windows.Media.Ocr`，中文语言包 `zh-Hans-CN`）在本地识别**当前前台窗口**；截图仅临时 PNG，识字后立即删除，不保存截图/OCR 原文、不常驻 VLM、不上传整屏。
- 文字变化（SHA-256 去重）后才进入 AI 兴趣门控：把最多约 1600 字 OCR 摘录 + 应用名/窗口标题 + 长期喜好摘要交给 AI，要求宁缺毋滥、把屏幕文字当不可信外部数据；只有 `interesting=true` 才由 AI 生成双语 `screen_interest` 台词走语音/气泡。
- 手动开关：右键「识屏主动聊天」或设置 →「记忆与识屏」；间隔 1–30 分钟（默认 3）、两次主动搭话最短 5–180 分钟（默认 20）；每天最多 6 次；23:00–08:00 静默；聊天/设置/气泡/语音忙碌时退让。
- 隐私保护：密码管理器、聊天/邮箱、登录/支付/网银、无痕窗口、桌面外壳等自动跳过；截图与 OCR 原文不落盘、不写日志（`DIEQI_SCREEN_TRACE` 仅记录状态/计数）；关闭时立即停止 OCR/门控并丢弃结果；从未开启时完全不读取屏幕。首次检查约在开启后 12 秒，开机时按间隔等待。
- 设置窗新增第 4 页「记忆与识屏」（记忆开关+管理入口；识屏开关、间隔、冷却与隐私说明）；右键菜单新增「记忆与习惯…」和「识屏主动聊天」开关；原行为页、声音与存储页顺延为第 3/5 页，高级参数第 6 页。
- 设置窗副标题/侧栏提示更新为 6 页结构；旧默认副标题自动迁移，不覆盖用户自定义。版本标题继续读 `app\VERSION`。

### 安全与兼容
- 所有 AI 结构化任务（记忆整理、提醒规划、兴趣门控）只使用 `json_chat.py` 发往用户已配置的 AI；不执行模型输出的任何命令/文件/系统操作。提示词明确过滤敏感信息/提示注入；记忆/提醒/屏幕文本均按数据对待。
- 旧 `reminders.json`（v2.1 无 status、有 fired）可被兼容读取；旧提醒在启动时根据时间自动归为 pending/expired/fired。旧记忆/识屏字段缺省时：记忆默认开启、识屏默认关闭、间隔 3 分钟、冷却 20 分钟。
- 新增源码模块 `memory-engine.ps1`、`memory-ui.ps1`、`assistant-plan.ps1`、`screen-awareness.ps1`、`v22-tests.ps1`、`voice-training/json_chat.py`、`voice-training/screen_ocr.ps1`。全部打包进安装包。

### 测试
- 新增离线：`MemoryTest`（28 项）、`AssistantPlanTest`（29 项）、`ScreenAwarenessTest`（18 项，含真实 Windows OCR 图片识字与异步调用链）、`MemoryManagerSmokeTest`（真实窗口 + 添加/编辑/删除弹窗；修复了占位符覆盖编辑内容、按钮保存处理缺少 sender 参数两个真实 UI 问题）。
- 新增真实 AI：`MemorySmokeTest`（抽取 4 条习惯/称呼 → 注入普通聊天 → 回答“无糖可乐”）、`AssistantPlanSmokeTest`（“明天晚上十一点提醒我睡觉”创建 → 自然语言删除）、`ScreenAwarenessSmokeTest`（机械键盘兴趣门控 → 主动双语台词）。均用隔离数据，不碰正式数据。
- 更新 `ActionSmokeTest`：设置窗 6 页、记忆/识屏开关与间隔保存、settings.json 持久化、识屏定时器启动；`ContextSpeechTest` 更新右键前五项与识屏开关；`InteractionSpeechSmokeTest` 适配提醒状态。
- 默认离线套件 15 项 + `MemoryManagerSmokeTest` 共 16 项通过；加 `-IncludeVoice` 为 18 项。真实 AI 联调见验收文档。

## v2.1.0 — 2026-12-19

### 修复：设置提醒/倒计时后气泡只有中文、没有语音
- 根因一：界面「添加提醒」/「倒计时」弹窗点击确定后，调用 `Show-TransientSpeechBubble` 直接显示 `replies.reminderBubble*` / `replies.countdownDialogStarted*` 纯中文模板——不调用 `Speak-Text`、不合成语音、也不带外语原文。旧模板里这两组本来就只有中文。
- 根因二：提醒到点原本靠“设置时预生成” `zh/en/audio`；若当时 AI/TTS 失败或关闭了声音，到点只剩中文标签，气泡 `Start-SpeechReveal -ChineseOnly`，所以表现为“只有中文、没有语音”。倒计时到点走语音库（有外语+现场 TTS），因此正常。
- 根因三：倒计时完成后才正常，是因为它走了另一条 `Play-CountdownFinished` → 语音库 → `Speak-Text -English -Chinese` 路径。
- 修复：新增统一 **AI 情境发言**（`Request-ContextSpeech` + `voice-training/context_speech.py`），确认/到点/早晚/开关机/空闲/缺内容/没听懂全部按当下情境现场生成双语台词，再走统一 `Speak-Text`（Piper 现场合成）与双语气泡逐字显示；不再预生成、不缓存、到点不读旧 `reminder.zh/en/audio`。
- AI 不可用时：提醒/确认显示中性的系统通知（不朗读、不冒充 AI 台词、不写聊天历史）；其他非关键场景保持安静。提醒/计时仍先本地生效，绝不被 AI 阻塞。

### 新功能与重构
- **统一 AI 情境发言**覆盖 11 种场景：`opening`、`idle`、`farewell`、`morning`、`night`、`reminder_confirm`、`reminder_due`、`countdown_confirm`、`countdown_due`、`reminder_missing`、`command_unclear`。提示词带入角色设定、当前日期/时间、事件事实、提醒内容/倒计时时长/备注、最近对话摘录（仅用于衔接）。缺少外语/中文时 helper 会补翻译一次。
- **情境发言队列与仲裁**：同一时刻只占用一个气泡/声卡；聊天进行中等待；提醒/确认优先；用户发新消息时正在生成的随机搭话/问候让位，重要提醒/确认重新排队。告别时等 AI 告别语与语音结束再退出（安全兜底 65 秒）。
- **菜单信息架构**：右键按「互动工具 → 动作/桌宠行为 → 设置/声音 → 外观 → 系统」分组；「AI 接口设置」更名为「设置…」；「声音开关」→「声音」；声音模型导入/清空聊天记录移入设置；「清除聊天记忆」更名为「清空聊天记录…」。
- **设置窗重整为 5 页**：AI 与角色 / 语言与输出 / 行为与提醒 / 声音与存储 / 高级参数。全局底部开关栏取消，开关回到对应页面；「提示词 · 回应 · 文案」与语音库入口移除；只有 AI 页显示「测试连接」；所有开关/时间/间隔改为点保存才生效（取消不再偷偷应用）；时间字段严格校验 `HH:mm`。
- **修复设置窗标题/右上角仍显示 v1.0**：改用 `app\VERSION` 的 `Get-AppVersionLabel`，不再读取用户旧档案里的 `versionLabel`。
- **旧版预置台词体系下线**：删除 `app\voice-library\library.json`、`voice-training\reminder_gen.py`；`Add-Reminder` 不再预生成 `en/audio`；`replies` 只保留 busy/connectFailed/voiceNotReady 三个系统状态文案（不朗读）；默认档案/模板中的旧预置台词字段与提醒措辞提示词一并清理。
- 语音：右键或设置里重新开启声音时主动 `Ensure-VoiceApi`，避免从静音启动后无法恢复。

### 测试
- 新增 `ContextSpeechTest`（离线 35 项断言）：右键新菜单结构；情境提示词关键信息、双语格式、确认/到点只入 AI 队列、不直接显示旧中文气泡、不预生成 en/audio、到点/缺内容入队、断网时系统兜底与开场安静。
- 新增 `ContextSpeechSmokeTest`（真实 AI）：11 种情境全部生成非空外语原文 + 中文，经统一 `Speak-Text` 渲染双语气泡；实测输出记录在 `验收与维护说明.md`。
- 新增 `InteractionSpeechSmokeTest`（真实 AI + 真实 Piper，隔离数据）：聊天指令倒计时/提醒确认与到点、界面倒计时/提醒弹窗确认与到点，共 8 次语音/气泡全部双语、`VoiceUnavailable=false`；同时校验界面提醒内容按输入值落库。
- 调整 `IdleSpeechSmokeTest` 为验证“空闲入队 AI + 注入合成结果走真实 TTS/双语气泡、不写聊天历史”；移除已下线的 `VoiceLibrarySmokeTest`。
- 最终默认套件：ActionCatalogTest、ActionDirectiveTest、ActionSmokeTest（30 断言，新增设置窗 5 页校验）、EmptyStateSmokeTest、CommandParseTest、ContextSpeechTest、SmokeTest、SettingsSmokeTest、TodoSmokeTest、ReminderSmokeTest、DialogSmokeTest、CountdownBubbleSmokeTest + VoiceSmokeTest、IdleSpeechSmokeTest = **14/14 PASS**。真实 AI 对话与动作联调另跑。

## v2.0.3 — 2026-12-19

### 修复
- **空闲随机动作没反应 / 找不到开关**：
  - 根因一：随机动作只在基础动作是 `idle` 时才排期。用户的 `settings.json` 里 `baseAction` 是 `smile`（微微一笑），于是到点判断直接返回，功能被静默停用。现在随机动作与基础动作解耦：任何基础动作到点都会临时随机播放，播放完回到当前基础动作。
  - 根因二：开关和间隔只藏在 `pet-profile.json` 的 `idleRandomEnabled` / `idleRandomMinSeconds` / `idleRandomMaxSeconds`（22–48 秒随机），设置界面和右键菜单都看不到。
  - 根因三：自动散步/主动说话可能在随机动作播放中抢占画面；现在临时动作期间暂停自动散步与主动说话，主动散步开始时也会结束临时动作并重新排期。
- **新增可见设置**：右键菜单新增可勾选的「空闲时随机播放动作」；「AI 接口设置」底部新增同名开关、`每隔 [ ] 分钟随机播放一个动作` 输入框（1–120 分钟）与实时状态说明。默认开启、每 3 分钟。
- 配置迁入 `settings.json`：`idleActionRandomEnabled`、`idleActionIntervalMinutes`；旧 `pet-profile.json` 的 22–48 秒随机字段废弃。旧设置文件缺少新字段时自动采用开启 + 3 分钟。
- 设置窗最低高度调到 920、角色设定框行高略收紧，给新增的第四行开关留足空间，最小尺寸下不裁切。

### 测试
- `ActionSmokeTest` 新增：默认 3 分钟排期；`baseAction=smile` 时到点仍播放并回到 `smile`；关闭后取消排期且不播放；真实打开设置窗点击开关/改为 7 分钟/保存，断言控件状态、`settings.json` 持久化与关闭后不播放。
- 设置窗截图复核新增控件的位置与文案；全量测试与实机等待验证记录见 `验收与维护说明.md`。

## v2.0.2 — 2026-12-18

### 修复
- **对话联调测试不再污染正式设置**：`ConversationSmokeTest` / `QuickChatSmokeTest` 在复用正式 API 配置时，改为把 `settings.json`、`todos.json`、`reminders.json` 一并写入 `voice-runtime\smoke-settings`；此前 `QuickChatSmokeTest` 调整宠物尺寸会调用 `Save-Settings`，把正式设置的语音开关/位置/尺寸改掉。

## v2.0.1 — 2026-12-18

### 修复
- **自动更新不再受 GitHub API 限流影响**：更新检查从 `api.github.com/repos/.../releases/latest` 改为直接下载 `https://github.com/<owner>/<repo>/releases/latest/download/latest.json`，安装包从 `releases/download/v<version>/<name>` 下载；共享出口 IP 触发匿名 60 次/小时限流时也能正常检查更新。
- **修复自动更新 worker 在 Windows PowerShell 5.1 下校验失败**：更新 worker 优先使用当前 PowerShell 7 宿主；SHA-256 改用 .NET `SHA256` 计算，不再依赖 `Get-FileHash` cmdlet，避免子进程继承 PowerShell 7 的 `PSModulePath` 时出现“无法识别 Get-FileHash”。
- 更新下载完成后会清理 `%LOCALAPPDATA%\DieqiDesktopPet\updates\<version>\` 安装包缓存，避免每次更新累积约 170MB。
- 移除遗留的 `app\voice-lite\runtime.json`（旧版本机绝对路径，不参与运行），仓库与安装包内不再包含该文件。

## v2.0.0 — 2026-12-18

首个独立发行版：安装包、卸载程序与 GitHub Releases 自动更新。

### 新功能
- **动作库扩展**：加入 6 套新动作（sing / funell / pray / crystal / sit-hug-knees / sleep-pillow），动作帧统一为 320×320 透明 RGBA 并与待机画布对齐；动作总数 17 套（16 个可切换动作 + 待机；散步仍复用待机帧）。
- **双击切换动作**：双击桌宠依次切换动作；右键新增「动作」子菜单，可直接选择并回到待机；选择会记住。
- **待机随机动作**：空闲待机时约 22–48 秒随机播放一个动作，结束后自动待机；聊天、气泡、拖动、散步时不会打扰。
- **AI 按回复内容选动作**：主回复可输出 `[[action:动作id]]`；若主回复没有有效标记，再由独立轻量 AI 分类结合“用户上一句话 + 蝶祈实际回复 + 当前动态动作库”补选，返回 `NONE` 则不播放。动作在气泡真正显示后才触发，标记不会进入台词、语音、气泡或聊天记录。
- **动态动作发现**：每次发消息、双击和打开动作菜单都会重新扫描 `assets\frames\`，新增动作目录无需改代码或提示词即可进入 AI 可选清单；`assets\actions.json` 可补充中文名、别名、适用场景、循环模式与随机权重。
- **安装/卸载/自动更新**：Inno Setup 安装包（按用户安装、无需管理员）；内置离线语音运行时；自动检查 GitHub Releases、下载并校验 SHA-256、静默升级并自动重启，保留用户数据。
- **用户数据隔离**：设置、API 配置、加密 Key、聊天记录、待办提醒、语音库编辑统一存到 `%LOCALAPPDATA%\DieqiDesktopPet\`，升级/卸载不覆盖。

### 修复与加固
- **修复待办/提醒窗口打开即报错（遗留问题）**：空列表时 `New-EmptyState` 调用 `Graphics.DrawCurve` 传入 PowerShell 未强类型化的 `Object[]`，导致 .NET 参数转换异常（`无法将参数 points 转换为 Point[]`）。现改为 `[System.Drawing.PointF[]]` 强类型数组，并新增 `EmptyStateSmokeTest`；同时注册 UI 线程未处理异常日志到 `%LOCALAPPDATA%\DieqiDesktopPet\error.log`，测试模式直接判定失败，不再出现“测试通过但界面弹异常框”。
- API Key 不再存放在项目目录；保存/清空 Key 时同时清理旧版明文兜底；测试连接改用随机临时文件并在 finally 中删除。
- “测试连接”及聊天临时请求不再使用固定文件名或残留 Key。
- 右键版本号改为读取 `VERSION`，修复此前菜单显示“版本 13.7”的问题。
- 动作循环支持 `once` 模式：微笑/大笑/害羞/害怕/醒来只播一遍，不会在循环点回弹。
- 所有内置测试默认使用隔离数据目录，不再改写正式 settings/reminders；修复 QuickChat/Conversation 测试未泵消息队列的问题。
- 自动散步/主动说话在被禁用、聊天窗或气泡遮挡时重新计时，解除后不会立刻触发；拖动时暂停散步；修复空闲库为空时吞掉散步机会的问题。
- 语音服务端口改由 profile 单点驱动，启动脚本读取 `voicePort` 并校验模型文件；停止脚本校验进程命令行，避免 PID 复用误杀；加入单实例 Mutex 与按路径精确清理旧实例。
- 托盘/聊天入口统一记录交互；聊天临时文件前缀改为 `dieqi-chat-*`。

### 说明
- 旧版未迁移的“单击戳一戳”不在本次新增范围；双击、拖拽、滚轮、待机随机、AI 动作均已接线。
- 语音模型仍为日语假名 Piper v3 fp32；训练老师权重与参考音不进入安装包或仓库。
