---
name: qq-operations
description: Windows 上操控 QQ NT（含效率/经典两种模式）的唯一权威方法 —— 基于 UI Automation 类名定位（qq-msg-editor / chat-header__contact-name / message-container / send-msg），可自动打开会话、读消息（区分己方对方）、发消息、发文件、读/下群文件、多会话轮询陪聊；内置环境自检与换机校准流程。环境：Windows + PowerShell 5.1+。
whenToUse: 用户要求操作 QQ —— 读/发消息、打开会话、多会话聊天、发文件、读群文件、下载群文件、轮询对方回复、陪聊；或需要诊断 QQ 自动化环境时触发。
---

# QQ 操作（UIA 类名法）— 唯一权威流程

## 〇、调用前：先在会话里给机主发提示文字（必做）

- 每次开始执行 QQ 操作**之前**，先在本会话（agent 消息栏）给机主发一条**可见提示文字**——不是 QQ 消息，是对话内的声明：
  「⏳ 我要操作你的 QQ 了（任务简述），请先不要使用鼠标/键盘约 1 分钟，避免干扰自动化。」
- 提示后立即开始执行；任务较长时结束时补一句「✅ QQ 操作完成，可以继续操作了」。
- **为什么**：本流程依赖 `SetForegroundWindow` / `SendKeys` / 剪贴板，机主此时动鼠标抢焦点会导致瞬态失败（实测教训，见关键坑）。
- 纯查询/极短任务可把说明合并进提示，不必单独成段；**同一批连续任务开头声明一次即可**，不要每次操作都刷屏。

## 〇、先决：本 skill 是 QQ 的**唯一**正路

- **禁止**用截图+OCR+像素坐标的方式操作 QQ（错误、慢、认错行）。QQ NT 是 Chromium/Electron 内核，但**控件通过 UI Automation 完整暴露**（输入框 `qq-msg-editor`、头部联系人 `chat-header__contact-name`、气泡 `message-container*` / `msg-content-container*`、己方标记 `container--self`、发送钮 `发送`、文件确认浮层 `发送(1)`）。
- **禁止**硬编码窗口句柄/屏幕坐标：窗口位置、尺寸、DPI、模式都会变，全部动态定位（`Find-*` 现用现取）。
- 所有可调常量集中在 `scripts/qq_config.ps1`（类名/按钮名/坐标/等待时长），改配置只改它。

## 一、脚本布局

```
scripts/
  qq_lib.ps1            核心库（dot-source 后使用；带内置默认值兜底）
  qq_config.ps1         常量中心（换机器/换 QQ 版本先改这里）
  qq_self.ps1           自动识别当前登录账号昵称（自测目标；换账号零配置）
  qq_send.ps1           发消息：-target 联系人 -msg 内容
  qq_check.ps1          环境自检：-Contact 指定 / -SendTest 加发测试消息（发给自己）
  qq_recon.ps1          侦察：枚举 QQ 窗口/面板编辑框/聊天窗元素
  qq_search_debug.ps1   面板搜索调试（做 Open-Chat 失败时用）
  qq_diag.ps1           枚举 QQ 全部可见窗口（诊断聊天窗是否还在）
  qq_diag2.ps1          Open-Chat 体检（头部校验 + 文件按钮）
  qq_send_file_paste.ps1  剪贴板粘贴发文件（只注入卡片，不点主发送钮）：-file 路径 -group 群/联系人；点浮层「发送(1)」用 qq_click_send1.ps1
  qq_click_send1.ps1    点文件确认浮层「发送(1)」（宽>100px，勿点主发送钮）
  qq_open_contact.ps1   点面板搜索结果直接打开会话（debug 用）
```

## 二、最常用命令（每条都是完整流程）

```powershell
# 环境自检（只读；换机器第一步）
powershell -ExecutionPolicy Bypass -File scripts\qq_check.ps1
# 自检 + 发一条测试消息【给自己】
powershell -ExecutionPolicy Bypass -File scripts\qq_check.ps1 -SendTest

# 读最近 10 条（自动打开/切换会话；区分 [ME]/[THEM]）
. scripts\qq_lib.ps1; Read-Chat '联系人名' 10

# 发消息（-target 留空 = 自动识别自己，安全自测；业务必须显式 -target）
powershell -ExecutionPolicy Bypass -File scripts\qq_send.ps1 -target '联系人名' -msg '内容'

# 发文件（剪贴板卡片 + 确认浮层）
powershell -ExecutionPolicy Bypass -File scripts\qq_send_file_paste.ps1 -file 'C:\path\文件.xlsx' -group '群名'

# 多会话依次读
. scripts\qq_lib.ps1; foreach ($n in @('张三','李四')) { Read-Chat $n 10 }
```

## 三、库 API 速查（dot-source `qq_lib.ps1` 后）

| 函数 | 作用 |
|---|---|
| `Find-Windows <pattern> [processName]` | 枚举顶层窗口（标题正则） |
| `Find-QQPanel` | 主面板 = 标题 QQ + 含搜索框 Edit 的窗口（跳小窗） |
| `Get-QQMode` | 'efficiency'（聊天内嵌面板）/ 'classic'（独立聊天窗）——脚本自动兼容 |
| `Find-Chat <contact>` | 找目标会话（效率模式返回虚拟对象 hwnd=面板）；特殊字符名走头部兜底 |
| `Open-Chat <contact> [timeoutMs]` | **切换/确保目标会话激活**：已开直接用，没开走面板搜索+点击。多会话合并窗口下读/发/切一律走它 |
| `Read-Chat <contact> [count]` | 内部 Open-Chat 后读最近 count 条 `[ME|THEM]` |
| `UIA-Root <hwnd>` / `Find-ByName` / `Find-ByClass` | UIA 根/按名/按类查找 |
| `Click-Element <el>` / `Click-Point <x> <y>` | 点元素中心 / 点坐标 |
| `Shot <path>` | 全屏截图（验证用） |

## 四、关键坑（违反必翻车）

1. **.ps1 必须 UTF-8 带 BOM**（PS 5.1 按 ANSI 解析中文，丢 BOM 会 ParserError）。本包文件已带 BOM；任何编辑后用 `[IO.File]::WriteAllText($p,$c,(New-Object Text.UTF8Encoding $true))` 转回。
2. **⚠ ESC 会关闭 QQ 聊天窗口**——永不用 ESC 清理浮层；句柄失效后一切操作失败。
3. **中文一律剪贴板**：`Clipboard.SetText` + `^v`；SendKeys 打中文会乱码。
4. **头部校验是安全阀**：发送前 `Find-ByClass $root $QQHeaderClass` 必须匹配目标，不匹配 abort——防发错人，不要删。
5. **多会话合并窗口**：标题只显示激活会话（`xxx等N个会话`）；`Find-Chat` 只能找到激活的，**读/发/切一律走 `Open-Chat`**。
6. **效率/经典模式自动兼容**，无需配置；两模式自检均通过。读回消息可能重复（虚拟化），按内容去重。
7. **自测只发给自己**：`qq_send.ps1`/`qq_check.ps1` 的 target 留空会自动识别登录账号；⚠ 「文件传输助手」是他人账号伪装，严禁用作自测。
8. **看 QQ 里的图/长消息**：消息列表只暴露视口内消息；读历史用「消息区中心上滚 → 重读 → 循环」（光标放 `chat-msg-area`，滚轮值 120/-120 无符号 4294967176）；图片走本地缓存 `Documents\Tencent Files\<QQ号>\nt_qq\nt_data\Pic\`。
9. **长中文消息**：命令行传参有编码风险，把内容写入 UTF-8 的 `msg.txt`，脚本内 `ReadAllText` 读取（或直接写成带 BOM 的包装脚本）。
10. **窗口重叠误触**：点聊天区前确认头部仍为目标联系人；被主面板盖住时会误切会话。
11. **QQ 只对【前台】窗口构建完整 UIA 树**（Electron/Chromium 行为，实测非前台时树约 9 节点、找不到搜索框）：`Get-SelfContact` / `qq_check.ps1` / `Open-Chat` 均已内置 `Revive-QQPanel`（ShowWindow(9) + SetForegroundWindow + 800ms 树重建等待 + 重试一次），后台/最小化首次运行也能通过；自研脚本若绕过它，请先置前再读树。
12. **发文件时主「发送」按钮通常禁用/无效**（仅文本/AI 消息启用，实测 `state=disabled`）：文件卡片只点确认浮层「发送(1)」（宽>100px）。`qq_send_file_paste.ps1` v1.1.1 起**只注入卡片**（输出按钮状态但不点击），点「发送(1)」统一交给 `qq_click_send1.ps1`。

## 五、换机器 / QQ 升级后的校准（固定流程）

1. `qq_check.ps1`（只读）→ 看 FAIL 项
2. 类名/按钮 FAIL → `qq_recon.ps1` + `qq_search_debug.ps1` dump 当前 UI，改 `qq_config.ps1`
3. 坐标类（滚轮/另存为）失灵 → 截图量坐标，改 `qq_config.ps1`
4. 自测链路：`qq_check.ps1 -SendTest`（发给自己）
5. 排查三板斧：① `qq_check.ps1` 定位断点 ② `qq_recon.ps1` dump 状态 ③ `qq_search_debug.ps1` dump 搜索结果

## 六、边界与安全

- 只操作**本机登录的自己的账号**；脚本代表该账号执行一切操作。
- 群发/营销违反 QQ 规范、可能封号——不提供、不扩展此类功能。
- 发文件/下文件/退出群等破坏性操作，接入业务前加人工确认。
- 脚本会强制 QQ 前台（SetForegroundWindow），批量任务放空闲时段；会清空剪贴板。
- 发消息前若聊天窗口已关闭/重建，先 `qq_diag.ps1` 体检再动 —— 别盲目重试。
