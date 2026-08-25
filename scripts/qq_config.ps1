# qq_config.ps1 - 所有可调常量集中在此。换机器/换 QQ 版本时，先改这里。
# 注意：本文件含中文，必须 UTF-8 带 BOM 保存（PowerShell 5.1 要求）。

# ---- 进程与窗口 ----
$QQProcessName = 'QQ'                    # QQ 进程名
$QQPanelTitlePattern = '^QQ$'            # 主面板窗口标题（含搜索框的那个）
$QQMinWindowSize = 60                    # 过滤过小的辅助/隐藏窗口（宽高都小于此值的跳过）

# ---- 聊天窗口内关键元素的类名 / 按钮名（QQ 版本升级后大概率要改这里）----
$QQEditorClass = 'qq-msg-editor'                       # 消息输入框
$QQHeaderClass = 'chat-header__contact-name'           # 聊天窗头部联系人名（用于校验收件人）
$QQMsgContainerClass = '^(message-container|msg-content-container)'   # 消息气泡容器（经典模式 message-container* / 效率模式 msg-content-container*）
$QQSelfMsgClass = 'container--self'                     # 己方消息气泡（两种模式的己方气泡类名都含 container--self）
$QQModeToggleClass = 'narrow-toggler'                   # 窗口控制区模式切换按钮类名（效率模式时其 name="切换为经典模式"）
$QQSendButtonName = '^发送$'                           # 聊天主发送按钮
$QQFileButtonName = '文件'                             # 工具栏"文件"按钮
$QQFileSendConfirmName = '发送\(1\)'                   # 发文件确认浮层的"发送(1)"按钮（与主发送钮区分！）
$QQFileDialogTitle = '请选择'                          # QQ 的文件选择对话框标题（仅作校验提示）
$QQSearchResultType = [System.Windows.Automation.ControlType]::ListItem   # 面板搜索结果条目的控件类型

# ---- 坐标类常量（依赖屏幕分辨率和 DPI，换机器必须校准）----
# 消息列表区域中心（用于滚轮读历史；分辨率 2560x1440、DPI 125% 下实测）
$QQScrollPosX = 1355
$QQScrollPosY = 619
$QQScrollUpDelta = 120               # 滚轮上滚一格的值（读历史用）
$QQScrollDownDelta = 4294967176      # 滚轮下滚一格的值（= -120 的无符号形式，别写 [uint32](-120) 会报错）
# 群文件"另存为"保存对话框的保存按钮位置（同环境实测）
$QQSaveDialogPosX = 1922
$QQSaveDialogPosY = 1055
$QQSaveDialogDefaultDir = "$env:USERPROFILE\Downloads"   # 保存对话框默认目录

# ---- 等待/节流参数 ----
$QQClickDelayMs = 200          # Click-Point 移动后按下前的停顿
$QQSendAfterDelayMs = 1200     # 点发送后到读回之间的等待
$QQPanelFocusDelayMs = 600     # 面板前台切换后的等待
$QQChatOpenTimeoutMs = 8000    # Open-Chat 等待聊天窗出现的超时

# ---- 自检/演示用的默认联系人（可被脚本参数覆盖）----
$QQDefaultCheckContact = ''   # 空 = 运行时自动识别当前登录账号（qq_check/qq_send 的 target 留空时自动识别，换账号零配置）；如需固定兜底可填昵称。⚠ 严禁填"文件传输助手"（他人账号伪装）
