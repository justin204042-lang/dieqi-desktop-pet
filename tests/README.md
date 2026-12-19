# 蝶祈桌宠测试

## 一键运行

```powershell
pwsh -NoProfile -File .\tests\run-tests.ps1 -IncludeVoice
```

- 默认运行：ActionCatalogTest、ActionDirectiveTest、ActionSmokeTest、CommandParseTest、SmokeTest、SettingsSmokeTest、TodoSmokeTest、ReminderSmokeTest、DialogSmokeTest、VoiceLibrarySmokeTest、CountdownBubbleSmokeTest。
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
- 右键 → 动作，选择「微微一笑」（或任意非待机动作），等待 3 分钟确认仍会自动随机播放并回到「微微一笑」；再打开设置把间隔改为 1 分钟，确认约 1 分钟后再次播放；关闭开关后等待同等时间确认不再自动播放。
- 发“你好可爱”观察害羞动作与气泡/语音同时出现；发“1+1 等于几”确认不播动作。
- 语音播放中关闭窗口或更新时，确认进程清理/重启正常。
