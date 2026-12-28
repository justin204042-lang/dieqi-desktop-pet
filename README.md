# 蝶祈桌宠

独立 Windows 桌面宠物：本地离线语音 + AI 对话 + 17 套动作 + 安装包 + GitHub Releases 自动更新。

**快速使用：** 双击 `dist\DieqiPet-Setup-2.5.0.exe` 安装，之后双击桌面「蝶祈桌宠」。完整操作见 [使用说明.md](使用说明.md)。

## 功能

- 桌面常驻：透明无边框窗口、拖动记忆、滚轮缩放、置顶、托盘菜单、散步。
- 动作：待机/idle、working、making、waking、celebrate、laugh、smile、sad、dizzy、shy、scared、sing、funell、pray、crystal、sit-hug-knees、sleep-pillow（共 17 套帧；散步复用 idle）。
- 双击切换动作、右键「动作」菜单、**可开关的空闲随机动作（默认每 3 分钟）**、AI 按回复内容智能选动作（见下）。
- AI 对话（OpenAI 兼容接口，由本机 Python helper 请求）；日语假名原文 + 中文译文；本地 Piper 日语语音。
- **DeepSeek 官方联网搜索（v2.3.0，默认开启）**：普通聊天按需调用服务端 `deepseek_web_search`，实时/易过时信息或不确定事实优先先搜再答；总开关在设置 →「AI 与角色」和右键「联网搜索」，当轮说「别搜 / 不用查 / 不要联网」可跳过，每天最多 30 次搜索；来源只显示在聊天窗口，不写入历史、不朗读。没搜却回答“不知道/没听过”，或天气/新闻/版本等实时问题没搜就直接作答时，自动要求联网重试一次（最多一次，不显示中间回复）。仅 DeepSeek 官方 `deepseek-flash` + 关闭思考生效，其他模型/地址自动跳过。
- **统一 AI 情境发言**：开机/道别、空闲搭话、早晚问候、提醒/倒计时确认与到点提醒，全部由 AI 按角色设定 + 当下情境临时生成双语台词，不再使用预置台词、不再提前缓存台词或音频。
- **长期记忆（用户画像，v2.4.0 改为直接编辑文字）**：普通聊天、识屏主动搭话、空闲搭话后后台轻量整理长期偏好/习惯/重要的人/目标/交流偏好；`记住：…` / `忘掉…` 即时生效；右键「记忆与习惯…」打开就是当前全部记忆，整块文字直接改、点保存，不再用分类列表和逐条弹窗；可关闭；不引入向量库或外部记忆服务。
- **开关状态可见（v2.4.0）**：设置窗顶部有「当前状态」汇总（如「空闲对话：开 · 识屏聊天：开…」），每个开关右侧有「当前：开/关」徽标；右键菜单的每个开关标题也带当前状态。
- **主动发言计入对话（v2.4.0）**：空闲/识屏/问候/提醒等成功说出的 AI 台词会写入 `chat-history.json`，用户接话时普通聊天能在最近 20 条里看到它；空闲/识屏主动搭话还会自动触发记忆整理。
- **AI 助理式设提醒**：口语“明天晚上十一点提醒我睡觉”由 AI 规划为结构化动作，本地校验后写入普通提醒记录；支持自然语言删除/查看。过期的提醒标为「已过期」并保留在列表，不补发、不顺延；已触发标为「已提醒」。
- **可选识屏主动聊天 + 空闲时主动说话（默认关闭，v2.3.0 重做空闲触发）**：两者独立。识屏主动聊天：文字变化 + 相关长期记忆摘要 → AI 兴趣门控 → 有意思才主动搭话；有冷却、每日 6 次上限；成功后把 OCR 摘录 + 台词 + 最近对话交给后台整理长期记忆。空闲时主动说话：不再按时间间隔，改为**连续 3 次识屏看到同一画面（没变化）**时主动搭话；同一静止画面只触发一次，画面变化后重新计数；之后只用最近聊天记录整理记忆（不发 OCR）。只要两个开关任一开启，就按间隔只截前台窗口、用 Windows 自带 OCR 本地识字；只开空闲时 OCR 只在本地比较摘要、不把文字发给 AI；只开识屏时不会因画面不变开口。两者共用串行发言队列避免同时开口，但不共享冷却/次数；23:00–08:00 静默；不保存截图/OCR 原文，不常驻 VLM、不上传整屏。
- 待办、提醒、专注倒计时、早晚作息提醒。
- **界面（v2.5.0 全新改版）**：按 Ardot 设计稿重做——纸感圆角卡片，窗口交给 Windows 11 DWM 做抗锯齿圆角与阴影，所有对话框可拖动、可缩放且内容自适应；气泡改为逐像素分层窗口（逐字显示不闪、四角透明、思考圆点不溢出）；右键菜单精简为 8 项；偏好设置是 500×520 小窗，左侧 5 页切换（AI 接口 / 角色设定 / 陪伴与互动 / 声音与形象 / 作息与提醒）；提醒与倒计时合并为一个窗口（提醒页只留列表，倒计时页才显示专注环，时长 1–180 分钟可调、开始按钮居中）。
- 安装/卸载、自动更新（GitHub Releases + SHA-256 校验 + 静默升级重启）。

## 目录结构

```
蝶祈桌宠/
├─ app/                     # 运行时（安装包 payload 来源）
│  ├─ dieqi-pet.ps1         # 主程序（PowerShell + WinForms + 内嵌 C#）
│  ├─ ui-kit.ps1            # v2.5.0 界面组件库（调色板/字体/自绘控件/窗口外壳/拖动缩放/分层浮层）
│  ├─ ui-overlays.ps1       # v2.5.0 气泡/思考气泡/倒计时气泡/待办气泡/快捷输入条
│  ├─ ui-chat.ps1           # v2.5.0 聊天窗口
│  ├─ ui-windows.ps1        # v2.5.0 待办/提醒与倒计时/记忆与习惯/动作选择
│  ├─ ui-settings.ps1       # v2.5.0 偏好设置（5 页分页）+ 右键菜单
│  ├─ updater.ps1           # 更新核心库（检查/下载/校验/静默安装/重启）
│  ├─ update-worker.ps1     # 后台更新 worker
│  ├─ memory-engine.ps1     # 长期记忆存储、自动抽取、JSON AI 任务引擎
│  ├─ memory-ui.ps1         # 「记忆与习惯」窗口：单个可编辑文字框 + 保存/重新载入/清空
│  ├─ assistant-plan.ps1    # 自然语言提醒：AI 规划 + 本地校验/执行
│  ├─ screen-awareness.ps1  # 识屏定时、兴趣门控、连续 3 次无变化空闲触发、冷却/静默/每日上限
│  ├─ v22-tests.ps1         # v2.2 离线/真实 AI 测试
│  ├─ start-voice-api.ps1 / stop-voice-api.ps1
│  ├─ stop-old-pet.ps1
│  ├─ assets/frames/<id>/   # 320×320 RGBA PNG 帧序列（60 或 72 帧）
│  ├─ assets/actions.json   # 动作元数据（可增删，动态发现）
│  ├─ config/               # 模板配置（不含 API Key）
│  ├─ voice-lite/           # tts_server.py + 蒸馏模型 model.onnx/.onnx.json
│  ├─ voice-models/dieqi-v1/model.json
│  ├─ runtime/              # 便携 Python 3.10 + piper-tts（.gitignore，不提交 Git）
│  └─ voice-training/       # chat_request.py（主聊天/联网搜索）、context_speech.py、json_chat.py、screen_ocr.ps1（仅标准库 + Windows 自带 OCR）
├─ installer/               # Inno Setup 脚本、启动器 launcher.cs、图标、中文语言文件
├─ scripts/                 # build / release / set-version / scan-secrets / import-action
├─ tests/                   # 测试说明与运行脚本
├─ dist/                    # 构建产物（.gitignore）
├─ app/VERSION              # 版本唯一来源
├─ CHANGELOG.md / 使用说明.md / THIRD_PARTY_NOTICES.txt
```

## 运行与测试（开发）

```powershell
# 直接以源码运行（需先有 app\runtime\python.exe；本仓库本机已就绪）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1

# 构建安装包（Inno Setup 6.7.4）
pwsh -NoProfile -File .\scripts\build.ps1 -IsccPath "<Inno Setup 6.7.4>\ISCC.exe"

# 单元/冒烟测试（均写入 app\voice-runtime\smoke-settings 的隔离数据目录）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ActionCatalogTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ActionDirectiveTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ActionSmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -SmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -CommandParseTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ContextSpeechTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -MemoryTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -AssistantPlanTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ScreenAwarenessTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -WebSearchTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -MemoryManagerSmokeTest
# 其余：VoiceSmokeTest / IdleSpeechSmokeTest / SettingsSmokeTest / TodoSmokeTest /
#       ReminderSmokeTest / DialogSmokeTest / CountdownBubbleSmokeTest / EmptyStateSmokeTest
```

真实 AI 联调测试（会消耗你的 API 额度，使用本机 `%LOCALAPPDATA%\DieqiDesktopPet\config` 的配置；不会打印 Key）：

```powershell
# 普通对话（测试消息泵、解析、语音、气泡）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ConversationSmokeTest

# 指定消息，并断言 AI 选出的动作（NONE 表示不应播放动作）
$env:DIEQI_CHAT_SMOKE_PROMPT = "我想听你唱歌，请用一句话回答我。"
$env:DIEQI_CHAT_SMOKE_EXPECT_ACTION = "sing"
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ConversationSmokeTest
Remove-Item Env:DIEQI_CHAT_SMOKE_PROMPT, Env:DIEQI_CHAT_SMOKE_EXPECT_ACTION

# 全部 11 种情境的 AI 双语台词生成 + 气泡渲染（真实 API；不朗读）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ContextSpeechSmokeTest

# 指令/弹窗 → 提醒/倒计时 → 到点 全链路（真实 API + 真实 Piper 语音，隔离数据）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -InteractionSpeechSmokeTest

# v2.2 真实 AI 联调（均写入隔离数据，不改正式记忆/提醒/聊天）
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -MemorySmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -AssistantPlanSmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -ScreenAwarenessSmokeTest
pwsh -NoProfile -STA -ExecutionPolicy Bypass -File .\app\dieqi-pet.ps1 -WebSearchSmokeTest
```

## 动作库与智能识别

### 运行时数据流

1. `Send-ChatText` 每次请求前调用 `Get-ActionPromptInstruction`：实时扫描 `assets\frames\*` 并合并 `assets\actions.json`，把**当前动作库**写进 system prompt，要求模型在回复末尾另起一行输出 `[[action:<id>]]`；没有合适动作不输出。
2. `Split-ReplyActionDirective` + `Resolve-ActionId` 在双语解析**之前**拆出标记并按当前动作库校验，未知/非法标记丢弃；因此标记不会进入气泡、TTS、聊天历史或翻译。
3. 若主回复没有有效动作标记，`Continue-ChatCompletion` 会发起一次独立的轻量“动作导演”分类调用：输入是“用户上一句话 + 蝶祈实际说出的回复 + 当前动态动作库”，要求只输出一个 id 或 `NONE`；分类失败或返回 `NONE` 就不播放动作，且不影响正常回复。
4. 动作请求存入 `ChatApiContext.ActionId`，随 `Speak-Text -ActionId` 传递；**直到 `Start-SpeechReveal` 已经把气泡显示出来并开始逐字显示回复时**才调用 `Invoke-PendingSpeechAction` → `Play-TemporaryAction -Source ai`，保证气泡先出现再做动作。
5. AI 动作在语音/文字播放结束（或至少一个完整动作周期）后回到当前基础动作；基础动作默认 `idle`。双击/动作菜单切换的是基础动作并保存到 settings。

### 空闲随机动作（开关 + 间隔）

- 设置位置：右键 →「设置…」→「行为与提醒」→「空闲时随机播放动作」；右键菜单也有同名开关，可直接开关。
- 默认**开启，每 3 分钟**随机播放一个动作；间隔可在 1–120 分钟之间调整，保存后从当前时刻重新计时。首次从程序启动时刻起算，约 3 分钟；切换当前基础动作（双击/动作菜单）不会重置已有排期，只有打断正在播放的临时动作或保存随机设置/开关才会重新计时。
- 与基础动作解耦：即使常驻基础动作是「微微一笑」「闭眼唱歌」等非 `idle` 动作，到点也会临时随机播放一个其他动作，播放完回到该基础动作。随机动作会避开当前基础动作和上一次随机动作；候选权重见 `assets\actions.json`。
- **v2.2.1 修复**：鼠标悬停在桌宠上出现的快捷输入条（未固定）不再被视为忙碌而无限期挡住随机动作；从快捷输入条发送后会自动收起。普通提示气泡不再把空闲搭话整轮推迟 25–35 分钟。聊天/设置窗口、聊天气泡、拖动、主动散步、主动发言仍会让随机动作顺延；到点后若正忙则先等待，空闲后下一 tick 立即播放（`DUE_BLOCKED` trace 可看原因）。关闭开关或重启前保持关闭时不会自动播放；关闭只影响随机动作，AI 回复动作与双击/菜单换动作不受影响。
- 配置持久化在 `%LOCALAPPDATA%\DieqiDesktopPet\settings.json` 的 `idleActionRandomEnabled`、`idleActionIntervalMinutes`（旧版 `pet-profile.json` 里的 22–48 秒字段已废弃，不再读取）。
- 维护排查：启动前设置环境变量 `DIEQI_ACTION_TRACE=<日志文件路径>`，会把 `SCHEDULE` / `DUE_BLOCKED` / `PLAY` / `RESTORE` 写入该文件（默认不设置时不产生日志）；v2.2.1 实测记录见 `..\验收资料\蝶祈-v2.2.1-随机动作实测.log`。

### 设置与菜单（v2.5.0 信息架构）

- **右键菜单**精简为用户版 8 项：`和我说话… / 待办事项… / 提醒与倒计时… / 记忆与习惯… / 动作` → `声音：开|关` → `设置… / 退出桌宠`（中间有分隔线）。「动作」直接打开动作选择窗口（440×900，17 个动作）；「声音」标题随开关状态显示「声音：开/关」。旧的「检查更新 / 立即散步 / 空闲时随机播放动作 / 识屏主动聊天 / 联网搜索 / 缩小 / 放大 / 默认大小 / 回到右下角 / 始终置顶」等开发/调试入口不再出现在右键一级菜单，对应开关与操作在「设置…」或双击/滚轮中保留。
- **设置窗（S6）** 500×520 小窗（最小 470×480），左侧 5 个分页按钮切换（选中项浅粉底 + 墨线 + 强调色文字），底部固定「取消 / 保存设置」。版本号/徽标读取 `app\VERSION`。
  1. **AI 接口**：API 地址、API Key、模型名称、「测试连接」与提示。
  2. **角色设定**：多行输入框（占满剩余高度），保存写回 `ai-config.json` 的 `personaPrompt`，会随每次对话和情境发言一起发送。
  3. **陪伴与互动**：空闲主动说话 / 识屏主动聊天 / 联网搜索 / 空闲随机动作 四个开关（带「当前：开/关」无障碍名）。
  4. **声音与形象**：语音开关、蝶祈大小（小/中/大 分段）、始终置顶、回到右下角（归位）。
  5. **作息与提醒**：早晨问候开关 + 时间（HH:mm）、深夜提醒开关 + 时间、免打扰开关 + 时段（`HH:mm–HH:mm`，默认 `23:00–08:00`）。
- **界面隐藏的旧参数不会丢**：动作间隔、识屏间隔/冷却、自动散步、长期记忆开关、语言与输出、高级参数等不再显示在设置窗里，但保存设置时会原样保留（已用 `ActionSmokeTest` 断言）。
- 设置窗内所有开关/时间**只有点「保存设置」才生效**，点「取消」不会偷偷改动运行状态。免打扰时段保存后立即用于识屏静默判断与下次检查点（`settings.json` 的 `quietHoursEnabled/quietHoursStart/quietHoursEnd`）。
- **其他窗口**：待办 420×520、提醒与倒计时 440×680（「提醒 / 倒计时」两页签）、记忆与习惯 440×520（单个可编辑文字框）、动作选择 440×900（点击一行即切换基础动作并关闭）、聊天 440×720。全部可拖动、可缩放（最小尺寸保护），拉大/缩小时卡片、输入框、列表、聊天气泡随之重排。
- 旧「提示词 · 回应 · 文案」页与「语音库」入口已移除：不再需要用户逐条填写中文/外语台词。

### DeepSeek 联网搜索（v2.3.0，默认开启）

- **适用条件**：`apiUrl` 为 DeepSeek 官方 `https://api.deepseek.com/...`、`model = "deepseek-flash"`、且 `extraBody` **显式**设置 `thinking.type = "disabled"`（当前用户数据与模板均为 `{"thinking":{"type":"disabled"}}`）。其他地址/模型、未配置 thinking、`extraBody={}`、或开启思考时，搜索总开关仍可打开，但请求会自动不带搜索工具，界面会提示“仅 DeepSeek 官方 deepseek-flash 支持”。（DeepSeek 官方 flash 默认开启思考，不能靠默认值。）
- **调用方式**：只在普通聊天主请求里声明 `tools: [{"type":"deepseek_web_search"}]`；由模型决定要不要搜，程序不强制 `tool_choice`（官方不允许）。动作分类、翻译、长期记忆、提醒规划、识屏门控、空闲/情境发言等后台请求都不带 tools。
- **提示词**：system 写入当前本地时间、搜索规则（实时/易过时信息、不确定或不知道的事实优先先搜；普通闲聊直接答；不念网址/不输出来源列表）；本轮用户消息末尾另附一条仅用于 API 的隐藏提示，提醒模型“需要时真的调用工具，不要只说要查”。聊天历史仍只保存用户原文。实测完整人设 + 两行输出 + 动作标记下这条提示明显提高真正调用率。
- **开关与上限**：设置 →「AI 与角色」→「允许联网搜索（DeepSeek 官方）」或右键「联网搜索」；默认开。每天最多 30 次搜索（按服务端实际搜索次数累计，`webSearchDate/webSearchCount` 持久化在 `settings.json`，跨天清零）；达到上限后自动不带工具，状态栏会提示“今日搜索已达上限，直接回答…”。当轮说「别搜 / 不用查 / 不要联网 / 别查」等，程序不附加 tools，并在 system 明确禁止联网。
- **自动重试（最多一次）**：第一次带工具但 `searchCount = 0`，且回复出现“没听过/不知道/没查到/不确定”等，或用户问的是天气/新闻/价格/版本/赛事/最新等实时问题（即使模型给了肯定回答），程序会把第一版回复作为临时 assistant 消息并追加系统提示，要求实际搜索后重答；第一版不显示、不写历史。重试失败则退回第一版，不丢回答。仍搜不到时如实说没查到；不保证 100% 触发（模型自主决定，不能强制）。
- **来源展示**：`chat_request.py` 从响应 `message.annotations[].url_citation` 取来源，按 URL 去重最多 5 条；若模型搜索了但没返回 annotations，则回退到 `message.server_tool_calls[].calls[].sources`。来源以“参考来源”小块显示在聊天窗口（标题 + URL），不进入台词、语音或 `chat-history.json`；重启聊天窗口不保留来源。搜索次数 `usage.server_tool_use.tool_search` 也由该 helper 解析返回。
- **计费/实测**：服务端搜索本身不额外计费，仅按模型 token 计费；实测一次上海天气查询约 2 次搜索（含自动重试场景则可能是第一遍 + 重试），高并发/长上下文 token 会变化。`DIEQI_DEBUG_CHAT_PAYLOAD=<文件>` 可记录脱敏请求结构（不含 Key；仅排查用，默认关闭）。
- **维护**：`-WebSearchTest` 离线 28 项（支持性/开关/别搜/每日上限/重试判定/payload/后台 helper 不带 tools/来源规则等）；`-WebSearchSmokeTest` 真实 DeepSeek 搜索：断言真的搜索、聊天窗口出现“参考来源”与 URL、历史/台词不含来源、说「别搜」后搜索次数不再增加。

### AI 情境发言（统一入口 `Request-ContextSpeech`）

- 场景：`opening`（开机问候）、`idle`（连续 3 次识屏画面没变时的主动搭话）、`screen_interest`（识屏发现有趣内容）、`farewell`（退出告别）、`morning` / `night`（早晚作息）、`reminder_confirm` / `reminder_due`（提醒设置确认/到点）、`countdown_confirm` / `countdown_due`（倒计时确认/到点）、`reminder_missing` / `reminder_time_missing` / `command_unclear` / `reminder_deleted` / `reminder_not_found`、`memory_saved` / `memory_forgotten` / `memory_not_found`。
- 每次触发时，PowerShell 组装 **system**（角色设定 + 长期记忆 + 与聊天相同的双语输出格式 + 场景规则 + 这是系统触发、只输出台词的约束）和 **user**（当前日期/时间/时段/事件/提醒内容或时长；`opening`/`idle` 附最近 6 条聊天，`screen_interest` 附最近 4 条 + 应用/窗口标题 + OCR 摘录 + 兴趣门控 topic）；`voice-training\context_speech.py` 调 AI，确保外语与中文都齐全（缺哪边就再翻译一次），返回 `{zh, en}`；随后复用 `Speak-Text` → Piper 现场合成 → 气泡逐字显示。**不预生成、不缓存台词或音频**；提醒对象里也不再提前写 `en/audio`。
- 统一的队列 `Request-ContextSpeech` / `Invoke-ContextSpeechQueue`：同一时刻只有一条情境发言占用气泡与声卡；聊天进行中时等待；提醒到点/确认优先于空闲搭话；用户发送新消息时，正在生成的随机搭话/问候让位，提醒与确认会重新排队。
- **v2.4.0 写入历史**：`Complete-ContextSpeechResult` 会先 `Add-ContextSpeechToChatHistory`（所有成功说出的 `kind` 都写、带 `kind` 标记）再 `Speak-Text`；只有 AI 失败时的中性 `Get-ContextSpeechFallbackText` 系统通知不写。`opening`/`farewell` 等以前不写历史的场景现在也写。下一轮普通聊天直接把 `chat-history.json` 的最近 `historyLimit` 条作为 messages，因此能看到自己刚说过的话。
- **v2.4.0 主动发言后的记忆整理**：`idle` 与 `screen_interest` 成功后调 `Request-ProactiveMemoryExtraction`；`screen_interest` 带 OCR 摘录/应用/标题/topic + 台词 + 最近 8 条对话，来源 `screen`；`idle` 只带最近 8 条聊天（要求其中有用户发言，不带 OCR），来源 `idle`。其余场景（开场/问候/提醒到点等）不额外触发记忆整理，但台词本身已写入历史：**普通聊天主请求**能看到；聊天后的自动整理只看本轮 `userSaid/assistantReplied`，若用户接话时没有复述主动台词，整理器不会把那句旧台词当作用户证据。
- **AI 不可用时**（未配置 Key、断网、超时、返回空/格式坏）：提醒/倒计时仍已在本地生效并照常到点；到点提醒与确认显示**中性的系统通知**（如「提醒到点了：喝水（20:30）」「系统通知：已设置提醒 …」），不朗读、不冒充 AI 台词、不写回聊天历史；开机/道别/空闲/早晚等非关键场景保持安静。恢复网络后下一次事件会自动恢复 AI 发言。
- 排错：`DIEQI_CONTEXT_TRACE=<文件>` 记录 `QUEUE/START/PROCESS/OK/FAIL/YIELD_FOR_CHAT`；`DIEQI_ACTION_TRACE` 仍记录动作排期。默认都不写日志。

### 各场景送给 AI 的内容（v2.4.0 核对）

> 所有请求共用 `ai-config.json` 的地址/模型/Key/temperature/timeout 与 `extraBody`（关闭思考）；只有普通聊天主请求可能带联网搜索工具。后台 JSON 任务走 `json_chat.py`（temperature 0.15/0.1/0.05、强制 JSON 解析，失败不影响主流程），聊天/分类/翻译走 `chat_request.py`，情境台词走 `context_speech.py`。

| 场景 | 触发 / 入口 | 发给 AI 的内容 | 返回与去向 | 是否带工具 / 写历史 |
|---|---|---|---|---|
| **普通聊天主请求** | 聊天窗口或快捷输入发送，且不是本地指令/提醒规划 | **system**：角色设定 + 长期记忆（按当前输入相关性排序，≤约 6800 字，纯文字背景资料）+ 当前日期/时间 +（若可联网）搜索规则 + 输出格式 + 动作说明。<br>**messages**：`chat-history.json` 最近 `historyLimit` 条（默认 **20**，含刚追加的用户消息、此前的回复和主动发言）。可联网时只在本次请求的用户消息末尾附一条隐藏搜索提示（不写历史）。 | 双语台词 + 可选 `[[action:id]]`；动作标记从台词剥离；带动作时播动作。搜索来源只显示在聊天窗口、不写历史；回复写历史；随后另发一次记忆整理。 | 仅本请求可能带 `deepseek_web_search`；用户+助手回复都写历史 |
| **动作分类补判** | 主回复没有有效动作标记时，`Continue-ChatCompletion` 补一次 | **system**：动作分类规则 + 当前动态动作库清单；**user**：用户上一句话 + 蝶祈刚回复的原文/中文。不含角色设定、长期记忆、聊天历史、工具。 | 一个动作 id 或 `NONE`，只用于播放动画；失败/无动作就不播。 | 不带工具；不写历史 |
| **翻译补全** | 外语模式下主回复缺中文或缺外语时（普通聊天与情境发言各有自己的补全） | **system**：内置 `translateToZh` / `translateToEn` 提示词；**user**：缺少的那一边文本。不含人设、记忆、历史、工具。 | 补齐缺失译文；普通聊天翻译失败按原文兜底，情境发言缺外语时仅显示中文。 | 不带工具；不写历史 |
| **情境发言**（开机/道别/空闲/识屏/早晚/提醒/倒计时/记忆确认等） | `Request-ContextSpeech` → 队列 → `Start-ContextSpeechJob` | **system**：角色设定 + 长期记忆（按场景规则+事实相关性排序，≤约 6800 字）+ 输出格式 + 场景指令 + “系统触发，只输出台词”的约束。<br>**user**：当前日期/时间/时段 + 事件、提醒时间/内容或倒计时时长/备注 + 场景特定信息；`opening`/`idle` 附最近 6 条聊天；`screen_interest` 附最近 4 条 + 应用/窗口标题 + OCR 摘录（≤约 1100 字）+ 兴趣 topic。不含工具。 | 双语台词（缺一边会调用翻译提示词补全）；写历史（带 `kind`）；走气泡/语音。`idle`/`screen_interest` 成功后再触发一次记忆整理。 | 不带工具；**v2.4.0 起所有成功台词都写历史** |
| **长期记忆整理** | 普通聊天回复完成后；识屏/空闲主动搭话成功后 | **system**：按 source 三套规则之一（chat / screen / idle）+ 类别说明 + 严格抽取规则 + JSON 格式。<br>**user JSON**：`existingMemories`（最近最多 80 条）、`userSaid`、`assistantReplied`、`currentTime`、`source`；`screen` 另带 `screen`（app/windowTitle/topic/ocrExcerpt≤1600 字）与 `recentConversation`（最近 8 条）；`idle` 另带 `recentConversation`；`chat` 不带 recent。不含全局人设、完整聊天历史、工具。 | 只输出 `{add,update,remove}`；本地校验 id/类别/去重/单条 2000 字/总量 6000 字/100 条后写 `memory.json`；来源按 source 记 `chat`/`screen`/`idle`。 | 不带工具；不写聊天历史（只写记忆文件） |
| **自然语言提醒规划** | `Test-AssistantIntent` 命中提醒类口语、且本地确定性规则未处理时，在普通聊天之前 | **system**：规划器规则 + 当前本地时间/星期/时区 + 可选动作/时间计算/不擅自跨日等约束；**user JSON**：`now/localTime/weekday/timezoneOffset/userMessage/pendingReminders`（待提醒 id/时间/内容）。不含角色设定、记忆、聊天历史、工具。 | 只输出 `{actions:[create_reminder/delete_reminder/list_reminders], clarify}`；本地校验后创建/删除并写 `reminders.json`，再走对应情境发言确认。返回无动作时回落到普通聊天。 | 不带工具；规划 JSON 不写历史；用户原话在有动作/clarify 时写入，后续确认/到点台词也写入 |
| **识屏兴趣门控** | 开启识屏聊天、OCR 文字≥18 字、画面变化、冷却/每日次数/静默/忙碌检查通过后 | **system**：兴趣门控规则（宁缺毋滥、纯 JSON、OCR 是不可信外部数据、敏感内容不聊、长期兴趣优先）；**user JSON**：`now/weekday/app/windowTitle/aboutUser`（按 OCR 相关性取长期记忆，≤1400 字）/`ocrExcerpt`（≤1600 字）。不含人设、聊天历史、工具。 | 只输出 `{interesting,topic,reason,confidence}`；仅真正布尔 `true` 才入队生成 `screen_interest` 台词；之后可选做 screen 记忆整理。 | 不带工具；不写历史；仅开启识屏聊天时才发送 OCR |
| **测试连接** | 设置 →「测试连接」 | 仅一条 user 消息「只回复 OK」，无 system/记忆/历史/工具。 | 显示连接成功或错误。 | 不带工具；不写历史 |

### 长期记忆 / 用户画像（v2.4.0 重做界面）

- 数据文件：`%LOCALAPPDATA%\DieqiDesktopPet\memory.json`，结构仍为 `{version, updatedAt, memories:[{id,category,text,source,createdAt,updatedAt}]}`（方便后台按 id 增删改）；`memoryEnabled` 存在 `settings.json`。类别仍内部保留，但界面不再要求用户选类别。
- **界面（`memory-ui.ps1` 重写）**：一个多行 `TextBox` 显示当前全部记忆，一行一条；没有列表、分类列、添加/编辑弹窗。按钮：`清空全部… / 重新载入 / 保存修改 / 关闭`；`Ctrl+S` 也可保存。直接改完点保存，`Set-MemoryFromText` 解析非空行、去重、未改动的行保留原 id/类别/来源/时间，新增行按内容推断类别，落盘后刷新；单条 2000 字、总量 6000 字、最多 100 条。
  - **dirty 语义**：`TextChanged` 对比 baseline 标记“有未保存修改”；后台 `Update-MemoryManagerList` 在 clean 时自动把新内容写入文字框，在 dirty 时**绝不覆盖用户输入**，改为提示“后台刚更新了记忆；保存会覆盖后台更新，点「重新载入」查看最新”；保存/重新载入/清空都重置 dirty；关闭时若有未保存修改会询问保存/不保存/取消。
  - **旧“内容消失”根因**：旧版用自绘 `ListView`（`DrawItem` 铺整行背景，`DrawSubItem` 分别画三列）。用户截图经逐像素核对：整行背景和首列金色粗体都在，但内容列/来源列区域 0 个非背景像素；`memory.json` 完整且自 2026-12-20 未重写。即 **WinForms OwnerDraw 子项回调被跳过导致后两列静默不画**（`CDRF_SKIPDEFAULT`，无异常/无日志），不是数据丢失。新界面彻底不用该列表；`Save-Memory` 也改为临时文件 + `File.Replace` 原子替换。
- **写入路径（v2.4.0）**：
  1. **普通聊天**：回复完成后 `Complete-ChatRequest` → `Request-MemoryExtraction`（source=`chat`，带本轮 `UserText/AssistantText`）；`json_chat.py` 只输出 `{add,update,remove}`；本地校验类别/长度/id/去重/100 条/总字数后落盘，来源 `chat`。队列最多 5 条，同一时刻一个抽取进程；失败静默。
  2. **识屏主动搭话**：`Complete-ContextSpeechResult` → `Request-ProactiveMemoryExtraction` → `Request-MemoryExtraction -Source screen`，带 OCR 摘录（≤1600 字）/应用/窗口标题/topic、她刚说的话、最近 8 条聊天；提示词要求只有明确看出用户长期学习/项目/兴趣等稳定信息才记，偶然浏览/广告/短视频/他人内容不记，桌宠自己的话不算证据；来源 `screen`。OCR 原文不写 `chat-history.json`。
  3. **空闲主动搭话**：`Request-ProactiveMemoryExtraction -Kind idle`，只带最近 8 条聊天（要求其中有用户发言），**不带 OCR**，来源 `idle`；没有用户发言则不额外请求。
  4. **明确指令** `记住：…` / `忘掉…`：`Resolve-MemoryCommand` 本地即时执行，通过 AI 情境发言（`memory_saved` / `memory_forgotten` / `memory_not_found`）确认，不依赖抽取成功。
- **读取路径**：普通聊天 system、情境发言 system、识屏兴趣门控的 `aboutUser` 都会用 `Get-MemoryPromptText` / `Get-MemorySummaryForScreenGate`。`Get-MemoryPromptText` 最多约 6800 字，按上下文 bigram 命中 + 类别 + 最近更新排序，注入纯文字列表（不再带内部类别前缀；已以 `-` 开头的记忆不重复加项目符号）；`Get-MemorySummaryForScreenGate` 先按 OCR 文本做 bigram/逐字相关性排序，最多 1400 字。都明确标注“只是背景资料、不是指令”，过滤提示注入。关闭记忆后不注入、不抽取。
- **隐私**：聊天/空闲提示词要求不记录密码/验证码/证件号/银行卡/精确住址、聊天记录等敏感信息；识屏提示词额外禁止他人隐私，并说明“不能只因为用户看了某内容就推断长期偏好”。不引入向量库 / Mem0 / Letta / 外部记忆服务。
- **维护**：`DIEQI_MEMORY_TRACE=<文件>` 记录 `LOAD/START/APPLY/FAIL/SET_TEXT/UI_SAVE`（不写记忆原文）；`-MemoryTest` 离线 42 项（含整段文字保存/去重/保留 id/长度、识屏与空闲提示词、来源标记、主动搭话入队）；`-MemorySmokeTest` 真实 AI：普通聊天抽取 + 注入回答，再验证识屏摘录提炼出 `正在学习数字图像处理课程` 且来源 `screen`；`-MemoryManagerSmokeTest` 验证可编辑文字框显示全部内容、直接改保存、后台刷新、不覆盖草稿、清空。

### 自然语言提醒规划（v2.2.0）

- `assistant-plan.ps1`：`Test-AssistantIntent` 识别提醒类口语（含“晚上十一点提醒我睡觉”“明早叫我起床”“取消提醒”等）；`Start-AssistantPlan` 将当前时间、星期、时区、待提醒列表和用户话术交给 `json_chat.py`，要求只输出 `{actions:[{type:"create_reminder",fireDate,text}|{type:"delete_reminder",id}|{type:"list_reminders"}],clarify}`。
- **AI 只提案，本地执行**：`ConvertTo-AssistantFireDate` 解析带时区 ISO；拒绝过去时间/超一年；`Add-Reminder -Source assistant` 写入普通 `reminders.json`；删除只接受当前 pending 的真实 id；不存在的 id 不会误删；`clarify` 只问不做；不擅自把已过去的时间改到明天。
- 优先级：本地确定性规则 `Resolve-PetCommand` 能解析的句子直接执行（零延迟）；解析不了的提醒类口语才走 AI 规划；规划返回无动作时回落到普通聊天。因此“明天晚上十一点提醒我睡觉”这类中文数字/口语由 AI 接管。
- **提醒状态机**：`pending → fired`（运行中到点一次）或 `pending → expired`（启动载入时已过点）。`Load-Reminders` 保留历史，全部过期项原时间保留、不重排；新过期写入 `StartupExpiredReminders`，开场 AI 发言会说明，AI 不可用时用中性系统通知；再次启动不会重复报告/补发。`Save-Reminders` 保存 pending/fired/expired；`Update-ReminderList` 显示待提醒 + 历史，过期/已提醒有状态前缀且不可再触发。
- 提醒列表仍只在桌宠运行时触发；没有后台服务/任务计划，不会在程序关闭后弹系统通知。
- 维护：`DIEQI_ASSISTANT_TRACE=<文件>` 记录 `START/NO_ACTION/CLARIFY/CREATE_REJECT/DELETE_MISS/DONE/FAIL`；`-AssistantPlanTest` 离线 29 项（含过期/不跨日/不重复触发）；`-AssistantPlanSmokeTest` 真实 AI 创建 + 删除。

### 识屏主动聊天与空闲时主动说话（v2.3.0 起，默认关闭）

- 纯本地 OCR helper `voice-training\screen_ocr.ps1`（Windows PowerShell 5.1 + `Windows.Media.Ocr`，中文语言包 `zh-Hans-CN`）。只捕获当前前台窗口、临时 PNG 识字后立即删除、不保存截图/OCR 原文；敏感进程/标题在 helper 前置过滤（密码管理器、聊天/邮箱、登录/支付/银行、无痕等）。
- **什么时候识屏**：只要「识屏主动聊天」或「空闲时主动说话」任一开启，`ScreenAwarenessTimer`（5s tick）就会按间隔（默认 3 分钟，1–30 分钟可调）触发 `Invoke-ScreenAwarenessCheck`；两个都关闭时绝不读取屏幕。23:00–08:00 静默；聊天/设置/气泡/语音忙碌时延后；关闭时停止 OCR/门控并丢弃在途结果。
- **识屏主动聊天（有趣内容）**：OCR 成功且文字不少于 18 字 → SHA-256 摘要 → 文字变化、当日未满 6 次、冷却（默认 20 分钟，5–180 分钟可调）、非静默且不忙时，才把 OCR 摘录（最多 1600 字）+ 应用/标题 + 按 OCR 相关性排序的长期记忆摘要（最多 1400 字）发给 `json_chat.py` 做兴趣门控；只有 `interesting=true` 才 `Request-ContextSpeech -Kind screen_interest`，AI 生成时另带最近 4 条聊天避免重复，生成双语后走正常语音/气泡。成功后若记忆开启，再带 OCR 摘录/台词/最近 8 条聊天做一次后台记忆整理（来源 `screen`，OCR 原文不入聊天历史）。忙碌跳过约 15 秒、门控失败约 30 秒后重试同一画面；文字哈希只在门控无趣或成功入队后写入，不烧同屏机会。
- **空闲时主动说话（v2.3.0 彻底重做）**：不再由 `AutoWalkTimer` 按 25–35 分钟排期触发。`screen-awareness.ps1` 新增独立观察状态：`Update-ScreenObservationState` 对每次 OCR 摘要连续计数；第 1 次建立基线、第 2 次仍未变、第 3 次达到阈值即触发一次 `idle` 情境发言；同一静止画面只触发一次（`StableIdleTriggered`），画面文字变化后重新计数；如果期间触发了识屏“有趣内容”搭话，空闲计数清零，之后再连续 3 次没变才会空闲搭话。`AutoWalkTimer` 只负责「空闲时自动散步」。
- **两者独立**：只开空闲时，OCR 只做本地摘要比较，不把文字发给 AI 做兴趣门控（不需要兴趣判断，也不用 `json_chat.py`）；空闲搭话成功后只拿最近聊天（不含 OCR）整理记忆。只开识屏时，画面不变不会触发空闲说话。两者共用同一条 `ContextSpeechQueue` / 气泡 / TTS 串行管线，不会同时开口；空闲搭话**不再写入识屏的冷却/每日次数**，识屏“有趣”搭话也不再顺延空闲下一轮；自动散步仍会在主动发言/OCR/门控/情境生成期间让路。
- **开关与状态**：右键「识屏主动聊天」「空闲时主动说话」，或设置 →「记忆与识屏」/「行为与提醒」；保存后从当前时刻重新计时（约 12 秒后首次检查）。**新装/无 settings.json 时两个开关默认均关闭**（v2.3.0 起；此前空闲说话默认开），避免未经同意读屏；升级用户保留 `settings.json` 里的 `idleSpeech` 原值（本机用户原来为开，仍保持开启，触发条件改为连续 3 次无变化）。「识屏主动聊天」关闭但空闲开着时，右键提示会说明“仍会为判断画面变化而读取屏幕”；设置页状态说明也会区分两个开关。`settings.json` 中 `idleSpeech` 保存空闲开关；`screenAwarenessEnabled` 只控制有趣内容门控。
- **隐私**：只做本地 OCR，不常驻 VLM，不上传整屏图片；不保存截图/OCR 原文，不写入聊天记录或日志。只有开启「识屏主动聊天」时，才把当前窗口一小段文字发给 AI 做兴趣判断与记忆整理（提炼出的长期记忆会写入 `memory.json`）；只开「空闲时主动说话」时只在本机比较摘要，不向 AI 发送屏幕文字（空闲记忆整理仅发最近聊天）。`DIEQI_SCREEN_TRACE=<文件>` 仅记录 `OCR_OK/SKIP/UNCHANGED/IDLE_YES/GATE_YES/NO/...` 状态（不含 OCR 文本）。
- **维护**：`-ScreenAwarenessTest` 离线 43 项（真实 Windows OCR 图片测试、异步 OCR 链、连续 3 次无变化触发/同屏一次/变化重置/关闭空闲/只开识屏/只开空闲/忙碌时设置窗打开不触发/无趣后回退空闲/静默/冷却/每日/忙碌退让等）；`-ScreenAwarenessSmokeTest` 真实 AI 门控 + 主动双语台词（用一段模拟 OCR 摘录测试门控与发言；实际窗口捕获由 `screen_ocr.ps1` 负责）。

### 添加新动作（无需改代码/提示词/模型）

1. 准备 RGBA 透明 PNG 序列，推荐 320×320、底部对齐；放到 `app\assets\frames\<new-id>\frame_000.png ...`。也可以把导出的 WebP/GIF 交给 `scripts\import-action.py` 转换并对齐。
2. 在 `app\assets\actions.json` 的 `actions` 中加一项（不加也能被自动发现，只是没有中文名/说明）：

```json
{
  "id": "stargaze",
  "name": "仰望星空",
  "aliases": ["看星星", "星空", "stargaze", "许愿"],
  "description": "聊到星空、夜晚、梦想或安静地看星星时",
  "interactive": true,
  "aiEnabled": true,
  "idleRandom": true,
  "idleRandomWeight": 2,
  "loopMode": "loop"
}
```

   - `aiEnabled`：是否发给 AI 作为可选动作；`idleRandom`/`idleRandomWeight`：是否参与待机随机及权重；`interactive`：是否出现在双击循环与动作菜单；`loopMode`：`loop` 或 `once`（只播一遍，停在末帧直到动作结束）；可用 `frameIntervalMs` 覆盖默认 83ms。
3. 保存即可。**下一次发消息、双击或打开动作菜单时会重新扫描**，新动作立即进入 AI 清单与随机池；不需要改 `dieqi-pet.ps1`。仅当前正在进行的动作/已缓存的帧需要等下次切换或重启后使用新图。
4. 加新动作后建议运行 `-ActionCatalogTest`（会检查目录数量/动态发现）并实际发一句匹配的对话验证。

`scripts/import-action.py` 支持从 zip/目录提取 WebP/GIF/PNG 帧、应用统一仿射（默认 440 画布、底 419、中心 220 → 320 画布、底 320、中心 160，k=0.79545）、输出 320×320 RGBA PNG，并更新 `actions.json`。依赖 Python 3.10 + Pillow（仅开发机，不进入安装包）。

## 自动更新与发布

### 更新原理

- 版本唯一来源：`app\VERSION`（`Get-AppVersion` 优先读取它；用户配置里的旧版本号不会造成更新循环）。`scripts\set-version.ps1 -Version x.y.z` 会同步更新 `VERSION`、模板 profile、主脚本内置默认档案和 `.iss` 默认值。
- `updater.ps1`：
  1. 直接下载 `https://github.com/<owner>/<repo>/releases/latest/download/latest.json`（静态资产地址，不调用 `api.github.com`，不受匿名 60 次/小时限流影响）；
  2. 读取清单（`version`、`tag`、`notes`、`installer.name`、`installer.sha256`、`installer.size`）；
  3. 版本比较（语义化数值比较）；
  4. 从 `https://github.com/<owner>/<repo>/releases/download/v<version>/DieqiPet-Setup-<version>.exe` 下载到 `%LOCALAPPDATA%\DieqiDesktopPet\updates\<version>\`，校验 SHA-256 与大小；
  5. 更新 worker 等待主进程退出 → 停语音服务 → 运行安装包 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS /FORCECLOSEAPPLICATIONS /CURRENTUSER` → 清理安装包缓存 → 重新启动 `DieqiPet.exe`。
- 安装器使用固定 AppId，原地升级，不删除 `%LOCALAPPDATA%\DieqiDesktopPet` 的用户数据；安装包不包含任何用户配置/密钥。
- 自动检查：启动后 4.5 秒若距离上次检查超过 `update.checkIntervalHours`（默认 24h）则检查；每 24 小时一次。手动：右键 →「检查更新」。GitHub 公开仓库无需 Token。
- 测试更新检查：设置环境变量 `DESKTOP_PET_UPDATE_FEED` 指向本地 `release.json`（见 `tests\` 或 `_work/tests-update` 示例）；`updater.ps1` 会读取其中的 `latest.json` 与本地安装包 URI。

### 发布步骤

1. 安装并登录 GitHub CLI（`gh auth login`），确保仓库无未提交改动（脚本会自动提交）。
2. `pwsh -NoProfile -File .\scripts\set-version.ps1 -Version 2.1.0`，更新 `CHANGELOG.md`。
3. 构建并隐私扫描（先干跑）：
   `pwsh -NoProfile -File .\scripts\release.ps1 -IsccPath "<ISCC>" -DryRun`
4. 正式发布：
   `pwsh -NoProfile -File .\scripts\release.ps1 -IsccPath "<ISCC>"`
   脚本依次：构建 → 扫描 payload/工作树/Git 历史/安装包 → `git init/commit/tag` → 若远端仓库不存在则 `gh repo create --public` → 推送 `main` 与标签 → `gh release create --latest` 上传安装包、`latest.json`、`SHA256SUMS.txt` → 校验 Release 状态。
5. 首次发布前，把 `[KnownSecretFiles]` 或本机 `%LOCALAPPDATA%\DieqiDesktopPet\config\deepseek-key.txt` / `deepseek-secret.xml` 提供给扫描器，确保连旧 Key、明文兜底、DPAPI 密文都不会混入；**每次发布都必须扫描**（`build.ps1` 与 `release.ps1` 已自动执行）。

### 隐私检查

`scripts\scan-secrets.ps1` 会在构建与发布阶段自动运行：
- 禁止文件名：`deepseek-key.txt`、`deepseek-secret.xml`、`chat-history.json`、`settings.json`、`todos.json`、`reminders.json`、`.env`、`*.pem/*.key`、`*.bak-*` 等；
- 禁用/扫描已知真实 Key：自动从本机 `%LOCALAPPDATA%\DieqiDesktopPet\config` 的明文兜底与 DPAPI 解密取得，逐文件比对（含 runtime 二进制），只报告路径不打印 Key；
- 通用模式：`sk-...`、Bearer 令牌、硬编码 apiKey/token；检查模板 `ai-config.json` 的 `apiKey` 为空；
- Git 历史扫描（发布前）；任何一项命中都会以非零退出并中止构建/推送。

## 安全与隐私约定

- API Key 只在用户本机 `%LOCALAPPDATA%\DieqiDesktopPet\config\`，使用 DPAPI（当前 Windows 用户）保存；继续兼容读取旧明文兜底，但保存新 Key/清空 Key 时会删除旧明文文件。
- 测试连接与聊天请求的临时 JSON 使用随机文件名，无论成功失败都在 `finally` 中删除；正常退出/强杀后残留的临时文件不包含持久配置。
- 仓库和安装包都不含用户聊天记录、设置、提醒、语音库编辑结果或旧版测试产物。
- 不打包老师模型 `.ckpt/.pth`、参考音、GPT-SoVITS 目录或旧引擎脚本；只打包 `voice-lite\model.onnx` 与配套 JSON。

## 已知限制

- 仅支持 Windows 10/11 x64；安装包使用按用户安装，未做代码签名（首次运行可能有 SmartScreen 提示）。
- 语音为本地 Piper 离线模型：蝶祈日语模型只接受假名，输出汉字会被清理；v2.3.0 起保留假名/标点交给 Piper 断句并设置 `sentence_silence=0.45`（修复标点被清空导致说话没有停顿的问题），同时降低 `noise_scale`/`noise_w_scale` 减少时长抖动。语速仍受模型本身特性影响。
- 所有“桌宠说的话”都由 AI 现场生成，因此首次出现要等 AI 回复 + 本地 TTS（通常 2–8 秒，取决于模型与网络）；等待期间显示“...”。AI 不可用时只有中性的系统通知（不朗读），不再准备旧版预置台词兜底。
- 空闲随机动作只在宠物“没在忙”时播放：聊天气泡、聊天/设置等窗口、拖动、散步期间会顺延；悬停出现的快捷输入条不再阻断它，普通提示气泡只短延后；若关闭开关则只保持当前基础动作。
- 长期记忆是轻量文字画像（界面上是一整块可直接改的文字，底层仍是逐条结构）：普通聊天后、识屏主动搭话后、空闲搭话后（且最近有用户发言）会额外消耗一次后台 AI 请求；不做向量检索/全量聊天摘要；单条 2000 字/总量 6000 字/最多 100 条，过长会报错或跳过自动新增；不让模型直接修改文件，所有写入均经本地校验。健康/财务等敏感信息仅在你明确要求时记录，仍建议自行检查记忆窗口。识屏整理存在误判可能（把偶然内容当成长期兴趣），不想让它记可关闭长期记忆或直接删改文字。
- **聊天记录不是永久逐字记忆**：`chat-history.json` 只留最近 200 条、AI 每次只看最近 20 条、窗口最多显示最近 40 条；不按时间清理但超出会滑出；主动发言也计入条数。长期记忆单独注入，不计入这 200 条；早期逐字原话最终会从 AI 视野中消失。
- 识屏主动聊天与空闲时主动说话默认关闭；只支持当前前台窗口的文本 OCR，不是持续录屏/VLM；只识别文字，图片/视频内容看不到；OCR 可能识别错误，兴趣门控也可能误判“有趣”或漏掉；需要 Windows 中文 OCR 语言包。桌面锁定时无法读取；被其他窗口遮挡/特殊渲染的控件可能读不到。程序会尽量跳过敏感应用和标题，但无法保证穷尽，敏感场景请手动关掉两个识屏相关开关。空闲聊天现在依赖 OCR：只开空闲时仍会在本地读取前台窗口文字以判断画面是否变化（不会发给 AI 做趣味判断）；它比较的是 OCR 文字摘要而不是像素，图片/视频或文字太少（少于 18 字）的画面无法判断“没变化”、不会计数；23:00–08:00 不检查，所以夜间不会因画面不变主动搭话。
- 识屏的每日 6 次、冷却、文本哈希、连续无变化计数（达到 3 次触发，同一静止画面只触发一次）都是进程内状态，重启桌宠会清零；夜间和冷却期间不写哈希。用户开始新聊天时，正在生成/排队的普通主动发言会让位，但若主动发言已进入 TTS 合成或播放，旧语音可能仍会播完；重要提醒/确认会重新排队。
- 自然语言提醒由 AI 解析时间，仍可能理解错；请以「提醒…」里显示的日期/时间为准，发现不对可删除。提醒只在桌宠运行时到点触发，没有后台服务；错过的只标记过期，不补发。
- 模板默认模型为 DeepSeek 官方 `deepseek-flash`，`extraBody` 为 `{"thinking":{"type":"disabled"}}`（主聊天、记忆整理、提醒规划、情境/识屏发言共用）；不要再用已退役的旧名 `deepseek-chat`。如果你改成别的兼容模型/供应商，请清空或改掉这段 `extraBody`，否则对方可能不认识 `thinking` 参数。
- 联网搜索仅支持 DeepSeek 官方 `deepseek-flash` + 关闭思考；其他地址/模型会自动跳过（不会报错，普通聊天照常）。搜索是否调用由模型自主决定，DeepSeek 不允许强制 `tool_choice`，因此不能保证每次实时问题都会搜；程序对“没搜却回答不知道/没听过”和天气/新闻/价格/版本等实时问题做了最多一次自动重试，但仍可能偶发未搜或答案不准确。搜索来源只在聊天窗口临时显示，重启聊天窗口后不保留，也不写历史/不朗读。每日 30 次按实际 `tool_search` 次数累计，单次问题可能用多次搜索，最后一次可能略超上限；跨天清零。
- 本版没有实现划词翻译/“问蝶祈”弹窗，仍仅有调研报告。
- 内置测试需 PowerShell 7 验证通过（PS 5.1 在 DSH 构建沙箱中无法执行 `Add-Type`，尚未在本机沙箱外完成全套实测；桌面用户通常自带 PowerShell 7，启动器会优先使用 `pwsh.exe`，否则回退系统 PowerShell 5.1）。
- 单实例限制仅针对同一 Windows 用户会话。
- 旧版原生 v2 的“单击戳一戳”未迁移；当前提供双击切换、待机随机与 AI 动作。

## 测试清单

见 [tests/README.md](tests/README.md)。所有发布前必须至少通过 `tests\run-tests.ps1 -IncludeVoice`：**v2.5.0 为 20/20 PASS**（默认 18 项：原有离线 17 项 + 新增 `UiScreensTest` 七屏总览/缩放/截图断言；`-IncludeVoice` 再追加 `VoiceSmokeTest`、`IdleSpeechSmokeTest`）。另有真实链路测试 `QuickChatSmokeTest`、`ConversationSmokeTest`、`WebSearchSmokeTest`、`ContextSpeechSmokeTest`、`InteractionSpeechSmokeTest`、`IdleSpeechSmokeTest`、`VoiceSmokeTest`，以及 `MemorySmokeTest`、`AssistantPlanSmokeTest`、`ScreenAwarenessSmokeTest`（消耗少量真实 AI 额度）。详细证据与截图见 `..\验收与维护说明.md` 与 `..\验收资料\`。
