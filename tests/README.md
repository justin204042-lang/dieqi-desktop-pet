# 蝶祈桌宠测试

## 一键运行

```powershell
pwsh -NoProfile -File .\tests\run-tests.ps1 -IncludeVoice
```

- 默认运行：ActionCatalogTest、ActionDirectiveTest、ActionSmokeTest、CommandParseTest、ContextSpeechTest、SmokeTest、SettingsSmokeTest、TodoSmokeTest、ReminderSmokeTest、DialogSmokeTest、CountdownBubbleSmokeTest。
- `-IncludeVoice` 追加 VoiceSmokeTest、IdleSpeechSmokeTest（会真实启动本地语音服务并合成 WAV）。
- `-IncludeLive` 追加 ConversationSmokeTest、QuickChatSmokeTest（会调用真实 AI 接口、消耗少量额度；需要本机 `%LOCALAPPDATA%\DieqiDesktopPet\config` 已配置 Key，不会打印 Key）。

所有非 live 测试由 `-DataDirectory` 指向 `tests\.test-data`；主脚本在检测到测试开关且未指定数据目录时也会自动使用 `app\voice-runtime\smoke-settings\test-data`，不会改写正式设置/提醒/聊天记录。live 测试使用真实配置读取 API Key，但聊天记录写入 `app\voice-runtime\smoke-settings`，并在结束时停止语音服务。

## 动作相关测试

| 测试 | 覆盖内容 |
|---|---|
| ActionCatalogTest | 动态发现全部 17 套动作；新增临时目录会自动进入 AI 清单、默认启用随机/AI，移除后恢复；不硬编码数量 |
| ActionDirectiveTest | 标准 `[[action:id]]`、中文动作名/别名、全角方括号、行首/行尾、未知动作忽略、JSON action 字段；标记不进入 `zh/en` |
| ActionSmokeTest | 通过反射触发 OnDoubleClick 验证双击切换；临时动作播放/回退；待机随机只选合法动作、到点自动播放并回待机；**基础动作为微笑时也自动随机播放并回到微笑**；默认 3 分钟排期、关闭后不播放；真实打开设置窗，切换开关/填 7 分钟/保存并校验 settings.json；AI 标记与气泡时序：气泡可见后才播 `shy`，标记不泄漏进气泡与聊天历史；语音关闭时仍触发 |
| EmptyStateSmokeTest | 真实 WinForms 打开“待办事项”“提醒”窗口并强制重绘空态插画；通过 UI 线程异常钩子断言无 `ThreadException`（覆盖之前的 DrawCurve 参数类型报错） |
| ContextSpeechTest | 离线 35 项：右键一级菜单新结构；11 种情境提示词包含时间/内容/时长等事实且要求双语；指令确认与到点只进入 AI 队列，不直接弹旧纯中文气泡、不写预置助手文案；提醒/倒计时本地立即生效；不再预生成 en/audio；断网时到点/确认只给中性系统通知，开场保持安静 |
| IdleSpeechSmokeTest | 空闲主动说话先进入 AI 情境队列；注入一条合成结果走真实 Piper 语音 + 双语气泡；不追加聊天历史 |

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
- 右键菜单检查：一级项顺序为「和我说话… / 待办事项… / 提醒… / 倒计时…」→ 动作/桌宠行为 →「设置… / 声音」→ 外观 → 系统；不再出现「AI 接口设置」。
- 打开「设置…」：标题与右上角版本应与 `app\VERSION` 一致；5 页分别为 AI 与角色 / 语言与输出 / 行为与提醒 / 声音与存储 / 高级参数；没有「提示词 · 回应 · 文案」与语音库入口；改一个开关后点取消，确认运行状态不变。
- 在设置里打开提醒弹窗，填一个 1–2 分钟后的提醒并创建：确认气泡应显示日语原文 + 中文并朗读，而不是旧的纯中文“已设置提醒…（语音生成中）”；倒计时弹窗同理。
- 在聊天框发“倒计时 1 分钟”或“1分钟后提醒我喝水”：确认双语 + 语音；到点再收到 AI 生成的双语提醒；提醒到点不应追加聊天历史。
- 断开网络/清空 Key 后创建提醒：确认显示「系统通知：…」、不朗读；到点显示「提醒到点了：…」；恢复网络后下一事件恢复 AI 台词。
- 双击桌宠/等待 3 分钟，确认空闲随机动作仍正常（与基础动作无关）。
- 发“你好可爱”观察害羞动作与气泡/语音同时出现；发“1+1 等于几”确认不播动作。
- 语音播放中关闭窗口或更新时，确认进程清理/重启正常。
