# 蝶祈桌宠

独立 Windows 桌面宠物：本地离线语音 + AI 对话 + 17 套动作 + 安装包 + GitHub Releases 自动更新。

**快速使用：** 双击 `dist\DieqiPet-Setup-2.0.3.exe` 安装，之后双击桌面「蝶祈桌宠」。完整操作见 [使用说明.md](使用说明.md)。

## 功能

- 桌面常驻：透明无边框窗口、拖动记忆、滚轮缩放、置顶、托盘菜单、散步。
- 动作：待机/idle、working、making、waking、celebrate、laugh、smile、sad、dizzy、shy、scared、sing、funell、pray、crystal、sit-hug-knees、sleep-pillow（共 17 套帧；散步复用 idle）。
- 双击切换动作、右键「动作」菜单、**可开关的空闲随机动作（默认每 3 分钟）**、AI 按回复内容智能选动作（见下）。
- AI 对话（DeepSeek / OpenAI 兼容接口，流式由本机 Python helper 同步请求，默认 60s 超时）；日语假名原文 + 括号中文译文；本地 Piper 日语语音。
- 待办、提醒、专注倒计时、早晚提醒、空闲语音。
- 安装/卸载、自动更新（GitHub Releases + SHA-256 校验 + 静默升级重启）。

## 目录结构

```
蝶祈桌宠/
├─ app/                     # 运行时（安装包 payload 来源）
│  ├─ dieqi-pet.ps1         # 主程序（PowerShell + WinForms + 内嵌 C#）
│  ├─ updater.ps1           # 更新核心库（检查/下载/校验/静默安装/重启）
│  ├─ update-worker.ps1     # 后台更新 worker
│  ├─ start-voice-api.ps1 / stop-voice-api.ps1
│  ├─ stop-old-pet.ps1
│  ├─ assets/frames/<id>/   # 320×320 RGBA PNG 帧序列（60 或 72 帧）
│  ├─ assets/actions.json   # 动作元数据（可增删，动态发现）
│  ├─ config/               # 模板配置（不含 API Key）
│  ├─ voice-library/        # 语音库种子（18 条台词）
│  ├─ voice-lite/           # tts_server.py + 蒸馏模型 model.onnx/.onnx.json
│  ├─ voice-models/dieqi-v1/model.json
│  ├─ runtime/              # 便携 Python 3.10 + piper-tts（.gitignore，不提交 Git）
│  └─ voice-training/       # chat_request.py、reminder_gen.py（仅标准库）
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
# 其余：VoiceSmokeTest / IdleSpeechSmokeTest / SettingsSmokeTest / TodoSmokeTest /
#       ReminderSmokeTest / DialogSmokeTest / VoiceLibrarySmokeTest / CountdownBubbleSmokeTest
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
```

## 动作库与智能识别

### 运行时数据流

1. `Send-ChatText` 每次请求前调用 `Get-ActionPromptInstruction`：实时扫描 `assets\frames\*` 并合并 `assets\actions.json`，把**当前动作库**写进 system prompt，要求模型在回复末尾另起一行输出 `[[action:<id>]]`；没有合适动作不输出。
2. `Split-ReplyActionDirective` + `Resolve-ActionId` 在双语解析**之前**拆出标记并按当前动作库校验，未知/非法标记丢弃；因此标记不会进入气泡、TTS、聊天历史或翻译。
3. 若主回复没有有效动作标记，`Continue-ChatCompletion` 会发起一次独立的轻量“动作导演”分类调用：输入是“用户上一句话 + 蝶祈实际说出的回复 + 当前动态动作库”，要求只输出一个 id 或 `NONE`；分类失败或返回 `NONE` 就不播放动作，且不影响正常回复。
4. 动作请求存入 `ChatApiContext.ActionId`，随 `Speak-Text -ActionId` 传递；**直到 `Start-SpeechReveal` 已经把气泡显示出来并开始逐字显示回复时**才调用 `Invoke-PendingSpeechAction` → `Play-TemporaryAction -Source ai`，保证气泡先出现再做动作。
5. AI 动作在语音/文字播放结束（或至少一个完整动作周期）后回到当前基础动作；基础动作默认 `idle`。双击/动作菜单切换的是基础动作并保存到 settings。

### 空闲随机动作（开关 + 间隔）

- 设置位置：右键 →「AI 接口设置」→ 窗口底部「空闲时随机播放动作」；右键菜单也有同名开关，可直接开关。
- 默认**开启，每 3 分钟**随机播放一个动作；间隔可在 1–120 分钟之间调整，保存后从当前时刻重新计时。
- 与基础动作解耦：即使常驻基础动作是「微微一笑」等非 `idle` 动作，到点也会临时随机播放一个动作，播放完回到该基础动作。以前要求基础动作必须是 `idle`，导致选了其他基础动作后随机动作被静默关闭，这是本次修复的核心问题。
- 聊天/气泡显示、拖拽、主动散步、快捷输入或任何应用内窗口打开时不会打断；到点后若正忙则先等待，空闲后立即播放。
- 关闭开关或重启前保持关闭时不会自动播放；关闭只影响随机动作，AI 回复动作与双击/菜单换动作不受影响。
- 配置持久化在 `%LOCALAPPDATA%\DieqiDesktopPet\settings.json` 的 `idleActionRandomEnabled`、`idleActionIntervalMinutes`（旧版 `pet-profile.json` 里的 22–48 秒字段已废弃，不再读取）。
- 维护排查：启动前设置环境变量 `DIEQI_ACTION_TRACE=<日志文件路径>`，会把 `SCHEDULE` / `PLAY` / `RESTORE` 写入该文件（默认不设置时不产生日志）；实测记录见 `..\验收资料\蝶祈-v2.0.3-自动随机动作实测.log`。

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
- 语音为本地 Piper 离线模型：蝶祈日语模型只接受假名，输出汉字会被清理；当前语速偏慢属于模型特性。
- 空闲随机动作只在宠物“没在忙”时播放：聊天气泡、聊天/设置等窗口、快捷输入、拖动、散步期间会顺延；若关闭开关则只保持当前基础动作。
- 内置测试需 PowerShell 7 验证通过（PS 5.1 在 DSH 构建沙箱中无法执行 `Add-Type`，尚未在本机沙箱外完成全套实测；桌面用户通常自带 PowerShell 7，启动器会优先使用 `pwsh.exe`，否则回退系统 PowerShell 5.1）。
- 单实例限制仅针对同一 Windows 用户会话。
- 旧版原生 v2 的“单击戳一戳”未迁移；当前提供双击切换、待机随机与 AI 动作。

## 测试清单

见 [tests/README.md](tests/README.md)。所有发布前必须至少通过：`ActionCatalogTest`、`ActionDirectiveTest`、`ActionSmokeTest`、`CommandParseTest`、`SmokeTest`、`VoiceSmokeTest`、`IdleSpeechSmokeTest`、`SettingsSmokeTest`、`ConversationSmokeTest`（真实 API 可选，但发布动作/对话变更前建议执行，含至少一个动作预期用例）。
