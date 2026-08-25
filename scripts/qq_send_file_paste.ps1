# qq_send_file_paste.ps1 - 用剪贴板粘贴方式发文件（替代文件按钮流程）
param(
  [string]$file,
  [string]$group = '张三'
)
. (Join-Path $PSScriptRoot 'qq_lib.ps1')
Add-Type -AssemblyName System.Windows.Forms

if (-not (Test-Path -LiteralPath $file)) { Write-Output "ERROR: file not found: $file"; exit 1 }

# 1) 打开群会话
$chat = Find-Chat $group
if (-not $chat) { $chat = Open-Chat $group }
if (-not $chat) { Write-Output 'ERROR: cannot open group chat'; exit 1 }
Write-Output ("chat hwnd={0} title='{1}'" -f $chat.hwnd, $chat.title)
[void][QQLib]::ShowWindow([IntPtr]$chat.hwnd, 9)
Start-Sleep -Milliseconds 300
[void][QQLib]::SetForegroundWindow([IntPtr]$chat.hwnd)
Start-Sleep -Milliseconds 1500

$root = UIA-Root ([IntPtr]$chat.hwnd)

# 2) 收件人校验
$header = Find-ByClass $root $QQHeaderClass
if ($header) {
  Write-Output ('HEADER: ' + $header.Current.Name)
  if ($header.Current.Name -notmatch $group) { Write-Output 'WARN: header mismatch; abort'; exit 1 }
} else { Write-Output 'WARN: header not found' }

# 3) 聚焦编辑器
$editor = Find-ByClass $root $QQEditorClass
if (-not $editor) { Write-Output 'ERROR: editor not found'; exit 1 }
$ec = Center $editor.Current.BoundingRectangle
Click-Point $ec[0] $ec[1]
Start-Sleep -Milliseconds 800

# 4) 剪贴板放入文件并粘贴
$files = New-Object System.Collections.Specialized.StringCollection
[void]$files.Add($file)
[System.Windows.Forms.Clipboard]::SetFileDropList($files)
Start-Sleep -Milliseconds 400
[System.Windows.Forms.SendKeys]::SendWait('^v')
Start-Sleep -Seconds 3

# 5) 文件卡片不能走主「发送」按钮（发文件时该钮通常禁用/无效，仅文本/AI 消息启用）——
#    本脚本只负责注入卡片，点击确认浮层「发送(1)」由 qq_click_send1.ps1 负责（手册 §10.3）。这里只读不点。
$send = Find-ByName $root $QQSendButtonName
if ($send) {
  $sc = Center $send.Current.BoundingRectangle
  $st = if ($send.Current.IsEnabled) { 'enabled' } else { 'disabled' }
  Write-Output ("SEND BUTTON at ({0},{1}) state={2} (文件卡片不走此钮，未点击)" -f [int]$sc[0], [int]$sc[1], $st)
} else { Write-Output 'INFO: main send button not found' }
Start-Sleep -Seconds 3

# 6) 验证
Shot (Join-Path $PSScriptRoot '_qq_paste_verify.png')
$root3 = UIA-Root ([IntPtr]$chat.hwnd)
$all = $root3.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
$msgs = @()
foreach ($el in $all) {
  if ($el.Current.ClassName -match $QQMsgContainerClass) {
    $isSelf = $el.Current.ClassName -match $QQSelfMsgClass
    $who = if ($isSelf) { 'ME' } else { 'THEM' }
    $t2 = ''
    foreach ($k in $el.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)) {
      if ($k.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and $k.Current.Name.Trim()) { $t2 += $k.Current.Name }
    }
    $msgs += "[$who] $t2"
  }
}
$msgs | Select-Object -Last 5
Write-Output 'DONE'
