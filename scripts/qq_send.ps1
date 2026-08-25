# qq_send.ps1 - send a message to a QQ contact (uses qq_lib in the same directory; robust window detection)
param(
  [string]$target = '',   # 空 = 自动识别当前登录账号（发给自己，安全）；业务发送请显式 -target
  [string]$msg = ''
)
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

# target 留空 = 自动识别当前登录账号（发给自己）
if (-not $target) {
  . (Join-Path $PSScriptRoot 'qq_self.ps1')
  $target = Get-SelfContact
  if (-not $target) {
    Write-Output 'ERROR: -target required (auto-detect failed: QQ panel unavailable)'
    exit 1
  }
  Write-Output ("auto target (self): " + $target)
}

if (-not $msg) { Write-Output 'ERROR: -msg is required'; exit 1 }

# 1) locate chat window; if closed, auto-reopen via main panel search
$chat = Find-Chat $target
if (-not $chat) {
  Write-Output "chat window closed; reopening via main panel..."
  $chat = Open-Chat $target
}
if (-not $chat) {
  Write-Output "ERROR: cannot open chat for '$target' (QQ panel unavailable?)"
  exit 1
}
Write-Output ("chat hwnd={0} title='{1}'" -f $chat.hwnd, $chat.title)

# 2) bring to front (restore if minimized)
[void][QQLib]::ShowWindow([IntPtr]$chat.hwnd, 9)
Start-Sleep -Milliseconds 300
[void][QQLib]::SetForegroundWindow([IntPtr]$chat.hwnd)
Start-Sleep -Milliseconds $QQPanelFocusDelayMs

$root = UIA-Root ([IntPtr]$chat.hwnd)

# 3) verify header is the target
$header = Find-ByClass $root $QQHeaderClass
if ($header) {
  Write-Output ('HEADER: ' + $header.Current.Name)
  if ($header.Current.Name -notmatch $target) {
    Write-Output "WARN: header '$($header.Current.Name)' != target '$target'; aborting to avoid wrong recipient"
    exit 1
  }
} else {
  Write-Output 'WARN: header not found'
}

# 4) locate editor
$editor = Find-ByClass $root $QQEditorClass
if (-not $editor) { Write-Output 'ERROR: editor not found'; exit 1 }
$ec = Center $editor.Current.BoundingRectangle
Write-Output ("EDITOR center=({0},{1})" -f [int]$ec[0], [int]$ec[1])

# 5) click editor + paste
Click-Point $ec[0] $ec[1]
Start-Sleep -Milliseconds 500
[System.Windows.Forms.Clipboard]::SetText($msg)
Start-Sleep -Milliseconds 200
[System.Windows.Forms.SendKeys]::SendWait('^a')
Start-Sleep -Milliseconds 200
[System.Windows.Forms.SendKeys]::SendWait('^v')
Start-Sleep -Milliseconds 600

# 6) verify editor content (Text children, fallback ValuePattern)
$txt = ''
foreach ($k in $editor.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)) {
  if ($k.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and $k.Current.Name.Trim()) { $txt += $k.Current.Name }
}
if (-not $txt) {
  try { $vp = $editor.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern); $txt = $vp.Current.Value } catch { }
}
Write-Output ("EDITOR CONTENT: [" + $txt + "]")
# compare after removing newlines (editor may store CRLF / split lines differently)
$norm = $txt -replace "[\r\n]", ''
$normMsg = $msg -replace "[\r\n]", ''
if ($norm -ne $normMsg) {
  Write-Output 'WARN: editor content does not match intended message'
}

# 7) click send
$send = Find-ByName $root $QQSendButtonName
if ($send) {
  $sc = Center $send.Current.BoundingRectangle
  Click-Point $sc[0] $sc[1]
  Write-Output 'SEND CLICKED'
} else {
  Write-Output 'ERROR: send button not found'
  exit 1
}
Start-Sleep -Milliseconds $QQSendAfterDelayMs

# 8) read back last messages to verify
$all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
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
Write-Output '=== last messages ==='
$msgs | Select-Object -Last 6
