# 更新日志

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
