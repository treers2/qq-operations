# qq_self.ps1 - auto-detect the CURRENTLY LOGGED-IN QQ account nickname (the real "self")
# Usage: . (Join-Path $PSScriptRoot 'qq_self.ps1'); $me = Get-SelfContact
# Principle: main panel top-left avatar button is named "<nickname>的头像" -> logged-in account.
# Switching QQ accounts needs NO config change; this always returns whoever is logged in now.
. (Join-Path $PSScriptRoot 'qq_lib.ps1')

function Get-SelfContact {
  $panel = Find-QQPanel
  if (-not $panel) { $panel = Revive-QQPanel }   # QQ 非前台时 UIA 树不完整：唤起后重试（首跑自检场景）
  if (-not $panel) { return $null }
  $root = UIA-Root ([IntPtr]$panel.hwnd)
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)
  # pick the TOP-MOST avatar button (top-left of panel = own profile)
  $best = $null
  foreach ($el in $all) {
    $nm = $el.Current.Name
    if ($nm -and $nm -like '*的头像') {
      if (-not $best -or $el.Current.BoundingRectangle.Y -lt $best.Current.BoundingRectangle.Y) { $best = $el }
    }
  }
  if ($best) {
    $nick = $best.Current.Name -replace '的头像$', ''
    if ($nick) { return $nick }
  }
  return $null
}
