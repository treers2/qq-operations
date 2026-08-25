# qq_click_send1.ps1 - 点击文件确认浮层的"发送(1)"按钮
param([string]$group = '张三')
. (Join-Path $PSScriptRoot 'qq_lib.ps1')
$chat = Find-Chat $group
if (-not $chat) { $chat = Open-Chat $group }
if (-not $chat) { Write-Output 'ERROR: cannot open chat'; exit 1 }
[void][QQLib]::ShowWindow([IntPtr]$chat.hwnd, 9)
Start-Sleep -Milliseconds 300
[void][QQLib]::SetForegroundWindow([IntPtr]$chat.hwnd)
Start-Sleep -Milliseconds 1000
$root = UIA-Root ([IntPtr]$chat.hwnd)
$condB = New-Object System.Windows.Automation.PropertyCondition(
  [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
  [System.Windows.Automation.ControlType]::Button)
$found = $false
foreach ($b in $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, $condB)) {
  $bn = $b.Current.Name
  $br = $b.Current.BoundingRectangle
  if ($bn -match '发送' -and $br.Width -gt 100) {
    $bc = Center $br
    Click-Point $bc[0] $bc[1]
    Write-Output ("CLICKED '{0}' at ({1},{2}) w={3}" -f $bn, [int]$bc[0], [int]$bc[1], [int]$br.Width)
    $found = $true
    break
  }
}
if (-not $found) { Write-Output 'ERROR: no confirm button found (float may be gone)' }
Start-Sleep -Seconds 5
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
