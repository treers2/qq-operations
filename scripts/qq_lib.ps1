# qq_lib.ps1 - shared helpers for QQ automation (robust: enumeration in C#, filter in PS)
# 依赖：同目录的 qq_config.ps1（常量集中处）；若缺失则用内置默认值兜底。

# 先加载程序集（qq_config.ps1 引用了 UIAutomation 的枚举类型，必须在读配置前就绪）
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

$cfgPath = Join-Path $PSScriptRoot 'qq_config.ps1'
if (Test-Path $cfgPath) {
  . $cfgPath
} else {
  # 内置默认值（与 qq_config.ps1 保持一致；改配置请优先改 qq_config.ps1）
  $QQProcessName = 'QQ'
  $QQPanelTitlePattern = '^QQ$'
  $QQMinWindowSize = 60
  $QQEditorClass = 'qq-msg-editor'
  $QQHeaderClass = 'chat-header__contact-name'
  $QQMsgContainerClass = '^(message-container|msg-content-container)'
  $QQSelfMsgClass = 'container--self'
  $QQModeToggleClass = 'narrow-toggler'
  $QQSendButtonName = '^发送$'
  $QQFileButtonName = '文件'
  $QQFileSendConfirmName = '发送\(1\)'
  $QQSearchResultType = [System.Windows.Automation.ControlType]::ListItem
  $QQClickDelayMs = 200
  $QQPanelFocusDelayMs = 600
  $QQChatOpenTimeoutMs = 8000
}

Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class QQLib {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
  public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  public struct RECT { public int Left, Top, Right, Bottom; }

  public class WinInfo {
    public IntPtr hwnd;
    public int pid;
    public string title;
    public int x, y, w, h;
  }

  public static List<WinInfo> Results = new List<WinInfo>();

  public static void EnumAll() {
    Results.Clear();
    EnumWindows((h, l) => {
      uint pid; GetWindowThreadProcessId(h, out pid);
      var sb = new StringBuilder(512); GetWindowText(h, sb, 512);
      RECT r; GetWindowRect(h, out r);
      Results.Add(new WinInfo {
        hwnd = h, pid = (int)pid, title = sb.ToString(),
        x = r.Left, y = r.Top, w = r.Right - r.Left, h = r.Bottom - r.Top
      });
      return true;
    }, IntPtr.Zero);
  }
}
"@
[void][QQLib]::SetProcessDPIAware()

# Find top-level windows whose title matches $titlePattern, filtered to a process name.
function Find-Windows([string]$titlePattern, [string]$processName = $QQProcessName) {
  $pids = @(Get-Process -Name $processName -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id)
  [QQLib]::EnumAll()
  $result = @()
  foreach ($w in [QQLib]::Results) {
    if ($w.title -match $titlePattern -and $pids -contains $w.pid) {
      $result += [pscustomobject]@{ hwnd = $w.hwnd; title = $w.title; pid = $w.pid; x = $w.x; y = $w.y; w = $w.w; h = $w.h }
    }
  }
  return $result
}

function Shot([string]$path) {
  $s = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $s.Width, $s.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen(0, 0, 0, 0, $bmp.Size)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}

function Center($rect) {
  $cx = [double]$rect.X + $rect.Width / 2
  $cy = [double]$rect.Y + $rect.Height / 2
  return @($cx, $cy)
}

function Click-Point([double]$x, [double]$y) {
  [void][QQLib]::SetCursorPos([int]$x, [int]$y); Start-Sleep -Milliseconds $QQClickDelayMs
  [QQLib]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
  [QQLib]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
}

function Click-Element($el) {
  $c = Center $el.Current.BoundingRectangle
  Click-Point $c[0] $c[1]
}

function UIA-Root([IntPtr]$hwnd) {
  return [System.Windows.Automation.AutomationElement]::FromHandle($hwnd)
}

function Find-ByName($root, [string]$pattern, $type = $null) {
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($el in $all) {
    if ($el.Current.Name -match $pattern) {
      if ($null -eq $type -or $el.Current.ControlType -eq $type) { return $el }
    }
  }
  return $null
}

function Find-ByClass($root, [string]$classPattern) {
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($el in $all) {
    if ($el.Current.ClassName -match $classPattern) { return $el }
  }
  return $null
}

# Main panel = a QQ window titled 'QQ' that actually contains the search box (Edit control).
function Find-QQPanel {
  $qq = Find-Windows $QQPanelTitlePattern
  foreach ($w in $qq) {
    if ($w.w -lt $QQMinWindowSize -or $w.h -lt $QQMinWindowSize) { continue }   # skip tiny aux/hidden windows
    $root = UIA-Root ([IntPtr]$w.hwnd)
    $cond = New-Object System.Windows.Automation.PropertyCondition(
      [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
      [System.Windows.Automation.ControlType]::Edit)
    if ($root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)) { return $w }
  }
  return $null
}

# QQ NT (Electron) 只为【前台】窗口构建完整 UIA 无障碍树：面板在后台时树只剩约 9 个节点、
# 没有搜索框 Edit，Find-QQPanel 会误判为「面板不存在」。本函数把 QQ 窗口唤起置前、
# 等 Chromium 重建无障碍树，然后重试一次（qq_check / Open-Chat / 自动识别账号共用）。
function Revive-QQPanel {
  $allQQ = Find-Windows $QQPanelTitlePattern
  foreach ($w in $allQQ) {
    if ($w.w -lt $QQMinWindowSize -or $w.h -lt $QQMinWindowSize) { continue }
    [void][QQLib]::ShowWindow([IntPtr]$w.hwnd, 9)
    Start-Sleep -Milliseconds 300
    [void][QQLib]::SetForegroundWindow([IntPtr]$w.hwnd)
    Start-Sleep -Milliseconds 300
  }
  Start-Sleep -Milliseconds 800   # 等 Chromium 重建 UIA 树（实测 9 -> 440 节点）
  return Find-QQPanel
}

# Detect QQ UI mode: 'efficiency' (chat embedded in the panel, no separate window) or 'classic'.
# Detection: the window-controls toggle button has class 'narrow-toggler';
#   name='切换为经典模式' -> currently EFFICIENCY mode; name='切换为效率模式' -> classic.
function Get-QQMode {
  $panel = Find-QQPanel
  if (-not $panel) { return 'unknown' }
  $root = UIA-Root ([IntPtr]$panel.hwnd)
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)
  foreach ($el in $all) {
    if ($el.Current.ClassName -match $QQModeToggleClass) {
      if ($el.Current.Name -match '经典') { return 'efficiency' }
      if ($el.Current.Name -match '效率') { return 'classic' }
    }
  }
  return 'classic'
}

# Chat window = a QQ window whose title matches the contact name; prefer one with the msg editor.
# Efficiency mode: no separate window - the chat is embedded in the panel; "chat active" means the
#   embedded header (chat-header__contact-name) shows the contact. Returns a virtual chat object
#   whose hwnd is the panel hwnd, so callers can UIA-Root it and operate identically.
function Find-Chat([string]$contact) {
  if ((Get-QQMode) -eq 'efficiency') {
    $panel = Find-QQPanel
    if (-not $panel) { return $null }
    $root = UIA-Root ([IntPtr]$panel.hwnd)
    $h = Find-ByClass $root $QQHeaderClass
    if ($h -and $h.Current.Name -match $contact) {
      return [pscustomobject]@{ hwnd = $panel.hwnd; title = 'EFF-EMBEDDED'; x = $panel.x; y = $panel.y; w = $panel.w; h = $panel.h; mode = 'efficiency' }
    }
    return $null
  }
  $qq = Find-Windows $contact
  foreach ($w in $qq) {
    $root = UIA-Root ([IntPtr]$w.hwnd)
    if (Find-ByClass $root $QQEditorClass) { return $w }
  }
  # 兜底：联系人名含特殊字符（emoji/㍿ 等）时窗口标题显示为 '?'（如 '?等4个会话'），
  # 标题匹配必然失败——改按"带编辑器的窗口 + 头部联系人名匹配"识别
  if (-not $qq) {
    $allQ = Find-Windows '.'
    foreach ($w in $allQ) {
      if ($w.w -lt $QQMinWindowSize -or $w.h -lt $QQMinWindowSize) { continue }
      try {
        $root = UIA-Root ([IntPtr]$w.hwnd)
        if (Find-ByClass $root $QQEditorClass) {
          $h = Find-ByClass $root $QQHeaderClass
          if ($h -and $h.Current.Name -match $contact) { return $w }
        }
      } catch { }
    }
  }
  if ($qq.Count -gt 0) { return @($qq | Sort-Object { $_.w * $_.h } -Descending | Select-Object -First 1) }
  return $null
}

# Open (or re-open) the chat window with $contact, handling all window states:
#   chat open            -> return it as-is
#   chat closed          -> reopen via main-panel search + click
#   panel moved/resized  -> dynamic locate each time (never cached)
#   panel minimized/hidden -> ShowWindow restore
# Returns the chat window object, or $null if the panel is unavailable (QQ not running / no result).
function Open-Chat([string]$contact, [int]$timeoutMs = $QQChatOpenTimeoutMs) {
  # 1) already open?
  $chat = Find-Chat $contact
  if ($chat) { return $chat }

  # 2) find the panel; if not found, revive hidden/minimized QQ windows then retry
  $panel = Find-QQPanel
  if (-not $panel) { $panel = Revive-QQPanel }
  if (-not $panel) { return $null }

  # 3) restore + bring the panel to front
  [void][QQLib]::ShowWindow([IntPtr]$panel.hwnd, 9)
  Start-Sleep -Milliseconds 400
  [void][QQLib]::SetForegroundWindow([IntPtr]$panel.hwnd)
  Start-Sleep -Milliseconds $QQPanelFocusDelayMs

  # 4) click the search box and paste the contact name (Chinese via clipboard)
  $root = UIA-Root ([IntPtr]$panel.hwnd)
  $cond = New-Object System.Windows.Automation.PropertyCondition(
    [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
    [System.Windows.Automation.ControlType]::Edit)
  $edit = $root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
  if (-not $edit) { return $null }
  Click-Element $edit
  Start-Sleep -Milliseconds 500
  [System.Windows.Forms.Clipboard]::SetText($contact)
  Start-Sleep -Milliseconds 200
  [System.Windows.Forms.SendKeys]::SendWait('^a')
  Start-Sleep -Milliseconds 150
  [System.Windows.Forms.SendKeys]::SendWait('^v')
  Start-Sleep -Milliseconds 1000

  # 5) click the first search-result item matching the contact
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
  $item = $null
  foreach ($el in $all) {
    if ($el.Current.ControlType -eq $QQSearchResultType -and $el.Current.Name -match $contact) {
      $item = $el
      break
    }
  }
  if (-not $item) { return $null }
  Click-Element $item

  # 6) wait for the chat window to appear
  $deadline = [DateTime]::Now.AddMilliseconds($timeoutMs)
  while ([DateTime]::Now -lt $deadline) {
    Start-Sleep -Milliseconds 500
    $chat = Find-Chat $contact
    if ($chat) { return $chat }
  }
  return $null
}

# Ensure the chat with $contact is the ACTIVE chat (open / switch via Open-Chat),
# then dump the last $count messages as "[ME|THEM] text".
# NOTE: QQ merges multiple chats into one window whose title only shows the
# ACTIVE chat, so Find-Chat alone cannot see inactive chats - always go through
# Open-Chat (panel search + click) to switch before reading.
function Read-Chat([string]$contact, [int]$count = 10) {
  $chat = Open-Chat $contact
  if (-not $chat) { Write-Output "ERROR: cannot open chat for '$contact'"; return @() }
  $root = UIA-Root ([IntPtr]$chat.hwnd)
  $header = Find-ByClass $root $QQHeaderClass
  if ($header) { Write-Output ("HEADER: " + $header.Current.Name) }
  $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
  $msgs = @()
  foreach ($el in $all) {
    if ($el.Current.ClassName -match $QQMsgContainerClass) {
      $isSelf = $el.Current.ClassName -match $QQSelfMsgClass
      $who = if ($isSelf) { 'ME' } else { 'THEM' }
      $t = ''
      foreach ($k in $el.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)) {
        if ($k.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and $k.Current.Name.Trim()) { $t += $k.Current.Name }
      }
      $msgs += "[$who] $t"
    }
  }
  return @($msgs | Select-Object -Last $count)
}
