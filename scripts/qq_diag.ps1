# qq_diag.ps1 - 枚举 QQ 所有可见窗口（标题/类名/句柄/大小），诊断聊天窗口状态
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WinEnum {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  public struct RECT { public int L, T, R, B; }
  public static string All(int pid) {
    StringBuilder sb = new StringBuilder();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == (uint)pid && IsWindowVisible(h)) {
        StringBuilder t = new StringBuilder(512), c = new StringBuilder(256);
        GetWindowText(h, t, 512); GetClassName(h, c, 256);
        RECT r; GetWindowRect(h, out r);
        sb.AppendLine(string.Format("hwnd={0} title='{1}' class='{2}' rect=({3},{4},{5},{6})",
          h, t.ToString(), c.ToString(), r.L, r.T, r.R, r.B));
      }
      return true;
    }, IntPtr.Zero);
    return sb.ToString();
  }
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
}
"@
Get-Process QQ -ErrorAction SilentlyContinue | ForEach-Object { Write-Output ("--- QQ pid=" + $_.Id + " ---"); [WinEnum]::All($_.Id) }
