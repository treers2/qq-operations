# qq_check.ps1 - 环境自检：移植到新机器 / 换 QQ 版本后，第一步先跑这个
# 用法：
#   powershell -ExecutionPolicy Bypass -File qq_check.ps1                 # 只读检查
#   powershell -ExecutionPolicy Bypass -File qq_check.ps1 -SendTest       # 再发一条测试消息给自己
#   powershell -ExecutionPolicy Bypass -File qq_check.ps1 -Contact 张三 -SendTest
param(
  [string]$Contact = '',   # 空 = 自动识别当前登录账号（qq_self.ps1）；或显式 -Contact 指定。⚠ 严禁用"文件传输助手"（他人账号伪装）
  [switch]$SendTest
)
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

# 解析目标：-Contact 显式参数 > qq_config 默认值 > 运行时自动识别当前登录账号（换账号零配置）
if (-not $Contact) { $Contact = $QQDefaultCheckContact }
if (-not $Contact) {
  . (Join-Path $PSScriptRoot 'qq_self.ps1')
  $Contact = Get-SelfContact
  if (-not $Contact) {
    Write-Output 'ERROR: cannot auto-detect logged-in account (QQ panel unavailable); pass -Contact explicitly'
    exit 1
  }
  Write-Output ("auto-detected logged-in account (self): " + $Contact)
}

$script:pass = 0
$script:fail = 0
function Check($name, [bool]$ok, $detail = '') {
  if ($ok) { $script:pass++; Write-Output ("[PASS] $name $detail") }
  else { $script:fail++; Write-Output ("[FAIL] $name $detail") }
}

Write-Output '=== QQ 自动化环境自检 ==='
Write-Output ("PS 版本: $($PSVersionTable.PSVersion)  |  屏幕: $(([System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width))x$(([System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height))  |  DPI 感知: $([QQLib]::SetProcessDPIAware())")

Check 'PowerShell 5.1 或更高' ($PSVersionTable.PSVersion.Major -ge 5)
Check 'UI Automation 程序集可用' ($null -ne [System.Windows.Automation.AutomationElement].Assembly)
Check '配置中心 qq_config.ps1 已加载' ($null -ne $QQEditorClass -and $QQEditorClass.Length -gt 0)
Check ("QQ 进程在运行 (进程名=$QQProcessName)") ((Get-Process -Name $QQProcessName -ErrorAction SilentlyContinue).Count -gt 0)

$panel = Find-QQPanel
if ($panel) {
  Check '找到 QQ 主面板（含搜索框的窗口）' $true ('hwnd=' + $panel.hwnd)
  Check '面板唤醒兜底可用（Revive-QQPanel）' $true '(面板已在可用状态，未触发唤醒)'
} else {
  Write-Output '  ... 面板非前台/UIA 树不完整，执行 Revive-QQPanel 唤醒（800ms 树重建等待）...'
  $panel = Revive-QQPanel
  Check '找到 QQ 主面板（含搜索框的窗口）' ($null -ne $panel) ('hwnd=' + $(if ($panel) { $panel.hwnd } else { '-' }))
  Check '面板唤醒兜底可用（Revive-QQPanel）' ($null -ne $panel) '非前台状态唤起成功'
}

$chat = Find-Chat $Contact
if (-not $chat) {
  Write-Output '  ... 会话未打开，尝试 Open-Chat 自动打开 ...'
  $chat = Open-Chat $Contact
}
Check ("打开会话 [$Contact]") ($null -ne $chat)

if ($chat) {
  $root = UIA-Root ([IntPtr]$chat.hwnd)
  $header = Find-ByClass $root $QQHeaderClass
  Check '头部联系人名校验元素可读' ($null -ne $header) ('=' + $(if ($header) { $header.Current.Name } else { '-' }))
  Check '消息输入框可定位' ($null -ne (Find-ByClass $root $QQEditorClass))
  Check '发送按钮可定位' ($null -ne (Find-ByName $root $QQSendButtonName))
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
  $msgNodes = @($all | Where-Object { $_.Current.ClassName -match $QQMsgContainerClass })
  Write-Output ("[INFO] 当前视口消息气泡数量: $($msgNodes.Count)")
}

if ($SendTest -and $chat) {
  Write-Output '--- 发送测试消息 ---'
  $testMsg = 'qq_check 自检消息 ' + (Get-Date -Format 'HH:mm:ss')
  & (Join-Path $PSScriptRoot 'qq_send.ps1') -target $Contact -msg $testMsg
}

Write-Output '=== 结果汇总 ==='
Write-Output ("通过 $script:pass 项 / 失败 $script:fail 项")
if ($script:fail -gt 0) {
  Write-Output '存在失败项：请对照手册「环境要求与校准」「失败模式与排查」两节处理。'
  exit 1
}
Write-Output '自检通过。常见后续动作：-SendTest 验证发送链路；改 qq_config.ps1 校准坐标后重跑本脚本。'
