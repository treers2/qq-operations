# qq_recon.ps1 - recon QQ state (uses fixed qq_lib)
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

Write-Output '=== QQ windows (process-filtered) ==='
$wins = Find-Windows 'QQ|张三'
foreach ($w in $wins) {
  Write-Output ("hwnd={0} title='{1}' rect=({2},{3},{4},{5})" -f $w.hwnd, $w.title, $w.x, $w.y, ($w.x + $w.w), ($w.y + $w.h))
}

$panel = Find-QQPanel
if ($panel) {
  Write-Output ("=== PANEL hwnd={0} rect=({1},{2},{3},{4}) ===" -f $panel.hwnd, $panel.x, $panel.y, ($panel.x + $panel.w), ($panel.y + $panel.h))
  $root = UIA-Root ([IntPtr]$panel.hwnd)
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)
  Write-Output ('TOTAL nodes: ' + $all.Count)
  foreach ($el in $all) {
    if ($el.Current.ControlType -eq [System.Windows.Automation.ControlType]::Edit) {
      $r = $el.Current.BoundingRectangle
      Write-Output ("EDIT name='{0}' center=({1},{2})" -f $el.Current.Name, ($r.X + $r.Width/2), ($r.Y + $r.Height/2))
    }
  }
} else {
  Write-Output '=== NO QQ PANEL found ==='
}

$chat = Find-Chat '张三'
if ($chat) {
  Write-Output ("=== CHAT hwnd={0} title='{1}' rect=({2},{3},{4},{5}) ===" -f $chat.hwnd, $chat.title, $chat.x, $chat.y, ($chat.x + $chat.w), ($chat.y + $chat.h))
  $root = UIA-Root ([IntPtr]$chat.hwnd)
  $header = Find-ByClass $root $QQHeaderClass
  if ($header) { Write-Output ('header: ' + $header.Current.Name) }
  $editor = Find-ByClass $root $QQEditorClass
  if ($editor) {
    $r = $editor.Current.BoundingRectangle
    Write-Output ('editor center=({0},{1})' -f ($r.X + $r.Width/2), ($r.Y + $r.Height/2))
  }
  $send = Find-ByName $root $QQSendButtonName
  if ($send) {
    $r = $send.Current.BoundingRectangle
    Write-Output ('send center=({0},{1})' -f ($r.X + $r.Width/2), ($r.Y + $r.Height/2))
  }
} else {
  Write-Output '=== NO CHAT window for 张三 found ==='
}
