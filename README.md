# qq-operations — QQ NT 桌面自动化 skill（DSH）

Windows 上**可靠操作 QQ NT 桌面版**的完整方案：读消息、发消息、发文件、读/下群文件、多会话轮询陪聊。核心是把 QQ 的 UI Automation 控件树吃透（输入框 `qq-msg-editor`、头部 `chat-header__contact-name`、气泡 `message-container` 等），**全部动态定位、绝不硬编码句柄/坐标**——窗口挪了、DPI 变了、QQ 升级了都能扛。

> 同时是 [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)（DSH）的 **skill**：放进 `~/.dsh/skills/` 后，Agent 遇到 QQ 任务会自动按本流程执行（UIA 类名法，**不用截图 OCR 猜坐标**）。

## 特性

- ✅ UIA 类名定位：确定性、抗 DPI、抗窗口变化（每步现取坐标）
- ✅ 自动处理窗口状态：会话关闭自动经主面板搜索重开；主面板缩起自动 ShowWindow 恢复
- ✅ **效率/经典双模式兼容**（QQ 聊天内嵌面板 vs 独立聊天窗），无需配置
- ✅ 特殊字符会话名（emoji/`㍿`，标题显示为 `?`）头部兜底直命中
- ✅ 收件人校验安全阀（头部 != 目标即 abort，防发错人）
- ✅ 自测/自检：`qq_check.ps1 -SendTest` 自动识别登录账号**发给自己**，换账号零配置
- ✅ 中文全程剪贴板（无乱码）；长消息走 UTF-8 文件直读
- ✅ 零第三方依赖：PowerShell 5.1 自带 + Windows 自带 UIA

## 安装

### 作为 DSH skill 使用

```
git clone https://github.com/<your-name>/qq-operations.git
复制/链接 qq-operations 目录到 ~/.dsh/skills/qq-operations
重启 DSH（skill 启动时加载）
```

### 单独跑脚本

任意目录都行（脚本全部用 `$PSScriptRoot` 相对引用）：

```powershell
cd qq-operations\scripts
powershell -ExecutionPolicy Bypass -File qq_check.ps1          # 环境自检（只读）
powershell -ExecutionPolicy Bypass -File qq_check.ps1 -SendTest # + 发测试消息给自己
powershell -ExecutionPolicy Bypass -File qq_send.ps1 -target "张三" -msg "你好"
```

## 快速上手

```powershell
. scripts\qq_lib.ps1

# 读最近消息（自动打开/切换会话，输出 [ME]/[THEM] + 内容）
Read-Chat "联系人名" 10

# 发消息
powershell -ExecutionPolicy Bypass -File scripts\qq_send.ps1 -target "联系人名" -msg "内容"

# 发文件（剪贴板卡片法）
powershell -ExecutionPolicy Bypass -File scripts\qq_send_file_paste.ps1 -file "C:\path\文件.xlsx" -group "群名"
```

## 换机器 / QQ 升级校准

1. `qq_check.ps1` 看 FAIL 项
2. 类名变化 → `qq_recon.ps1` / `qq_search_debug.ps1` dump 当前 UI → 改 `qq_config.ps1`（全部可调点集中在此一个文件）
3. 坐标变化 → 截图量出滚轮/另存为坐标，改 `qq_config.ps1`
4. `qq_check.ps1 -SendTest` 收尾（发给登录账号本人）

## 文件结构与功能

| 文件 | 作用 |
|---|---|
| `SKILL.md` | DSH skill 说明（Agent 读取的权威流程 + 防坑清单） |
| `scripts/qq_lib.ps1` | 核心库：窗口枚举/UIA 查找/`Open-Chat`/`Read-Chat`/点击/截图 |
| `scripts/qq_config.ps1` | 常量中心（类名/按钮名/坐标/等待时长），唯一需要改的配置 |
| `scripts/qq_self.ps1` | 自动识别登录账号（自测目标） |
| `scripts/qq_send.ps1` | 发消息（含头部校验 + 内容校验 + 读回验证） |
| `scripts/qq_check.ps1` | 环境自检（9 项）+ `-SendTest` |
| `scripts/qq_recon.ps1` / `qq_search_debug.ps1` / `qq_diag*.ps1` | 侦察/诊断三件套 |
| `scripts/qq_send_file_paste.ps1` / `qq_click_send1.ps1` | 发文件（卡片 + 确认浮层） |
| `docs/manual.md` | 精简操作手册（窗口结构/流程/失败排查） |

## 安全须知

- 只操作**本机登录的自己的账号**；脚本代表该账号执行一切操作
- ⚠ 「文件传输助手」可能是伪装账号——**自测一律发给登录账号本人**（已内置自动识别）
- 群发/营销违反 QQ 规范可能封号；本包不提供此类功能
- 脚本会临时强制 QQ 前台、清空剪贴板；批量任务放空闲时段
- 发文件、下载等敏感操作建议接入人工确认

## 许可

[MIT](LICENSE) · 作者：江南一白（QQ 昵称）
