# QQ 操作手册（精简版 · 随包发布）

> 本文件是《QQ 操作手册》的脱敏精简版，与 `scripts/qq_lib.ps1` 配套。
> 完整思路与踩坑记录：脚本注释 + 本文件。原则：**动态定位、UIA 类名、永不硬编码**。

## 1. 环境要求

- Windows（中文版）+ PowerShell 5.1+（兼容 7+，未全测）
- QQ NT 桌面版（Chrome/Electron 内核，2026-08 实测）；QQ 已登录、主面板可用
- 屏幕分辨率/DPI 不同时：改 `scripts/qq_config.ps1` 里的两个坐标常量

## 2. 窗口结构

QQ NT 多进程；关键顶层窗口两种：
1. **主面板**（标题 `QQ`，含搜索框）——用 `Find-QQPanel` 识别（跳≤60px 辅助窗）
2. **聊天窗口**（标题 = 会话名 / `xxx等N个会话`）——效率模式下无独立窗口，聊天内嵌面板：`Find-Chat` 返回虚拟对象（hwnd=面板），调用方无感

## 3. 核心函数（qq_lib.ps1）

| 函数 | 作用 | 备注 |
|---|---|---|
| `Open-Chat <contact>` | 确保会话激活 | 已开直达；没开走面板搜索+点击；多会话合并窗口必须用它 |
| `Read-Chat <contact> [n]` | 读最近 n 条 `[ME]\|THEM` | 内部先 Open-Chat |
| `Send-Message`（qq_send.ps1） | 发消息 | 头部校验 + 编辑器内容校验 + 读回 |
| `Get-QQMode` | efficiency / classic | narrow-toggler 按钮名判定，脚本自动兼容 |
| `Find-QQPanel` | 主面板 | 标题 QQ + 搜索框 Edit |
| `Find-Chat <contact>` | 找会话 | 特殊字符名（标题显示为 `?`）走头部兜底 |

## 4. 发消息标准流程（qq_send.ps1 已内置，参考实现）

1. `Find-Chat` → 失败 `Open-Chat` 重开 → 失败诊断（QQ 没开）
2. `ShowWindow(9)` + `SetForegroundWindow`（每次操作前）
3. **头部校验**：`chat-header__contact-name` 必须匹配目标，否则 abort
4. 找 `qq-msg-editor` 中心 → 点击聚焦
5. `Clipboard.SetText($msg)` → `^a` → `^v`（中文必须剪贴板）
6. **读回编辑器内容**校验（子 Text 节点 / ValuePattern），不一致 abort
7. 点 `发送` 钮（name 匹配 `^发送$`）
8. 读回消息列表，确认 `[ME]` 出现

## 5. 读消息 / 轮询陪聊

- 每条气泡 `message-container*`（经典）/ `msg-content-container*`（效率）；己方含 `container--self`
- UIA 树滞后 → 每轮重 `FindAll`，别复用旧树
- 多会话：`foreach ($n in @('A','B')) { Read-Chat $n 10 }`
- 轮询：读 → 只对比新增 `[THEM]` → 回复 → 隔 45s 循环；对方连 2 轮无新消息收工
- ⚠ 用户可能同时在电脑上打字：`[ME]` 不一定是脚本发的，只对 THEM 新内容回复

## 6. 读历史消息（仅视口暴露）

消息区（`chat-msg-area` 中心）→ `mouse_event(0x0800,0,0,120)` 上滚 N 格 → 等渲染 → 重读（HashSet 去重）→ 循环；滚完用 4294967176（= -120 无符号）滚回底部，别把聊天停在历史位置。

## 7. 发文件（剪贴板卡片法，实测最稳）

聚焦输入框 → `Clipboard.SetFileDropList(文件)` → `^v`（等 3s 卡片出现）→ 点浮层 **`发送(1)`**（宽 >100px！勿点 36×36 主 `发送` 钮）→ 读回验证 `已发送`。

> v1.1.1 起：`qq_send_file_paste.ps1` 只注入卡片（打印主发送钮状态但不点击——发文件时该钮 `disabled`/无效，仅文本消息启用）；点「发送(1)」统一交给 `qq_click_send1.ps1`。

## 8. 群文件

`群应用` 按钮 → 菜单项出现在**同窗口** UIA 树（重枚举找 `群文件` MenuItem）→ `群文件` 出现在**独立顶层窗口**（重新 Find-Windows 按标题）→ 右键文件行（避开底部统计浮层）→ `另存为` MenuItem → 系统保存对话框（保存钮 Pane name=`另存为`；默认目录=上次使用目录，保存前读地址栏确认）。

## 9. 效率模式差异（已自动兼容）

| 元素 | 经典 | 效率 |
|---|---|---|
| 聊天窗口 | 独立顶层 | 内嵌面板（无窗口） |
| 头部 | chat-header__contact-name | 同 class（含 svip-name__shadow 子类） |
| 输入框 | qq-msg-editor | ProseMirror + ExEditor-qq-msg-editor（同 class） |
| 气泡 | message-container* | msg-content-container* |

## 10. 常见失败与排查

| 症状 | 原因 | 处理 |
|---|---|---|
| 首跑报 cannot auto-detect logged-in account (QQ panel unavailable) | QQ 面板不在前台：Electron 只对前台窗口构建完整 UIA 树（后台≈9 节点） | 已内置 Revive-QQPanel 自动唤起重试；仍失败则手动点开 QQ 面板重跑；另注意运行期间勿用鼠标抢焦点 |
| Find-QQPanel 空 | QQ 没开/面板缩起 | Get-Process QQ；ShowWindow(9)；qq_recon.ps1 |
| Find-Chat 找不到 | 会话未激活（合并窗口） | 走 Open-Chat |
| 搜索无结果 | 点击失败/粘贴乱码/未渲染 | 重试；qq_search_debug.ps1 dump；中文走剪贴板 |
| 编辑器校验 WARN | 焦点不对 | 先 Click-Element 再粘贴；不一致 abort |
| 发送后没收到 | 按钮错/失焦 | SetForegroundWindow；读回确认 `[ME]` |
| 文件浮层找不到 | 点成主发送钮 | 找 `发送(1)` 宽>100 |
| 中文乱码 | .ps1 无 BOM | 转 UTF-8 BOM |
| UIA 全 fail | 窗口被关/重建 | qq_diag.ps1 + qq_diag2.ps1 体检重开 |
