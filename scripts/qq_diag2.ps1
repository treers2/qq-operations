# qq_diag2.ps1 - 诊断 Open-Chat 与窗口状态
. (Join-Path $PSScriptRoot 'qq_lib.ps1')
Write-Output '=== Find-Windows 张三 ==='
$ws = Find-Windows '张三'
if ($ws) { $ws | ForEach-Object { Write-Output ("hwnd={0} title='{1}' rect=({2},{3},{4},{5})" -f $_.hwnd, $_.title, $_.x, $_.y, $_.w, $_.h) } } else { Write-Output 'none' }
Write-Output '=== Open-Chat ==='
$chat = Open-Chat '张三' 10000
if ($chat) {
  Write-Output ("OK hwnd={0} title='{1}'" -f $chat.hwnd, $chat.title)
  [void][QQLib]::ShowWindow([IntPtr]$chat.hwnd, 9)
  Start-Sleep -Milliseconds 600
  [void][QQLib]::SetForegroundWindow([IntPtr]$chat.hwnd)
  Start-Sleep -Milliseconds 1200
  $root = UIA-Root ([IntPtr]$chat.hwnd)
  if ($root) {
    Write-Output 'UIA root OK'
    $h = Find-ByClass $root $QQHeaderClass
    if ($h) { Write-Output ('HEADER: ' + $h.Current.Name) } else { Write-Output 'header NULL' }
    $b = Find-ByName $root $QQFileButtonName
    if ($b) { Write-Output 'file button OK' } else { Write-Output 'file button NULL' }
  } else { Write-Output 'UIA root NULL' }
} else { Write-Output 'Open-Chat FAILED' }
