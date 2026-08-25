# qq_open_forest.ps1 - click the visible search result for 张三 and read chat
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

$contact = '张三'
$panel = Find-QQPanel
if (-not $panel) { Write-Output 'ERROR: no panel'; exit 1 }
$root = UIA-Root ([IntPtr]$panel.hwnd)
$all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
$item = $null
foreach ($el in $all) {
  if ($el.Current.ControlType -eq [System.Windows.Automation.ControlType]::ListItem -and $el.Current.Name -match $contact) { $item = $el; break }
}
if (-not $item) { Write-Output 'ERROR: search result not visible now'; exit 1 }
Write-Output ('result: ' + $item.Current.Name)
Click-Element $item

# wait for chat window to open
$chat = $null
for ($i = 0; $i -lt 20; $i++) {
  Start-Sleep -Milliseconds 500
  $chat = Find-Chat $contact
  if ($chat) { break }
}
if (-not $chat) { Write-Output 'ERROR: chat did not open'; exit 1 }
Write-Output ("chat hwnd={0} title='{1}'" -f $chat.hwnd, $chat.title)
$r2 = UIA-Root ([IntPtr]$chat.hwnd)
$h = Find-ByClass $r2 $QQHeaderClass
if ($h) { Write-Output ('HEADER: ' + $h.Current.Name) }
$all2 = $r2.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
$msgs = @()
foreach ($el in $all2) {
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
Write-Output '--- last 8 messages ---'
$msgs | Select-Object -Last 8
