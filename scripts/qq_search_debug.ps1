# qq_search_debug.ps1 - debug the panel search for a contact
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

$contact = '张三'
$panel = Find-QQPanel
if (-not $panel) { Write-Output 'ERROR: no panel'; exit 1 }
Write-Output ("panel hwnd={0} rect=({1},{2},{3},{4})" -f $panel.hwnd, $panel.x, $panel.y, ($panel.x + $panel.w), ($panel.y + $panel.h))

[void][QQLib]::ShowWindow([IntPtr]$panel.hwnd, 9)
Start-Sleep -Milliseconds 400
[void][QQLib]::SetForegroundWindow([IntPtr]$panel.hwnd)
Start-Sleep -Milliseconds 600

$root = UIA-Root ([IntPtr]$panel.hwnd)
$cond = New-Object System.Windows.Automation.PropertyCondition(
  [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
  [System.Windows.Automation.ControlType]::Edit)
$edit = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
if (-not $edit) { Write-Output 'ERROR: no search box'; exit 1 }
$er = $edit.Current.BoundingRectangle
$ec = Center $er
Write-Output ("search box center=({0},{1}) rect=({2},{3},{4},{5})" -f [int]$ec[0], [int]$ec[1], $er.X, $er.Y, ($er.X + $er.Width), ($er.Y + $er.Height))

Click-Point $ec[0] $ec[1]
Start-Sleep -Milliseconds 500
[System.Windows.Forms.Clipboard]::SetText($contact)
Start-Sleep -Milliseconds 200
[System.Windows.Forms.SendKeys]::SendWait('^a')
Start-Sleep -Milliseconds 150
[System.Windows.Forms.SendKeys]::SendWait('^v')
Start-Sleep -Milliseconds 1500

# dump all ListItem / Text nodes now visible
$all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
Write-Output ('TOTAL nodes: ' + $all.Count)
foreach ($el in $all) {
  $n = $el.Current.Name
  $ct = $el.Current.ControlType.ProgrammaticName
  if (($ct -match 'ListItem|Text|Button') -and $n) {
    $r = $el.Current.BoundingRectangle
    if ($r.Width -gt 0 -and $r.Height -gt 0) {
      Write-Output ("[{0}] name='{1}' rect=({2},{3},{4},{5})" -f $ct, $n, [int]$r.X, [int]$r.Y, [int]($r.X + $r.Width), [int]($r.Y + $r.Height))
    }
  }
}
