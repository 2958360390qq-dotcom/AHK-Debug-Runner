#NoEnv
#SingleInstance Force
SendMode Input
SetWorkingDir %A_ScriptDir%
DetectHiddenWindows, On

; ==============================
; 【AHK 调试运行器】v3.0
; 功能：运行 AHK 脚本并捕获错误输出（包括 GUI 弹窗）
; 支持 AHK V1 和 V2 版本切换
; ==============================

global targetScript := ""
global outputText := ""
global targetPID := 0
global isMonitoring := false
global ahkV1Path := ""
global ahkV2Path := ""
global selectedVersion := "V2"

; 读取保存的路径配置
IniRead, ahkV1Path, %A_ScriptDir%\AHK调试运行器.ini, Paths, V1Path, 
IniRead, ahkV2Path, %A_ScriptDir%\AHK调试运行器.ini, Paths, V2Path, 
IniRead, selectedVersion, %A_ScriptDir%\AHK调试运行器.ini, Paths, SelectedVersion, V2

; 创建界面
Gui, Main:New, +Resize, 🔧 AHK 调试运行器 v3.0 (支持V1/V2)
Gui, Main:Font, s10

; === AHK 版本配置区 ===
Gui, Main:Add, GroupBox, x10 y10 w590 h85, AHK 版本配置

; V1 路径
Gui, Main:Add, Text, x20 y30 w60, V1 路径:
Gui, Main:Add, Edit, x85 y28 w420 h22 vAhkV1PathEdit, %ahkV1Path%
Gui, Main:Add, Button, x515 y27 w75 h24 gBrowseV1, 浏览...

; V2 路径
Gui, Main:Add, Text, x20 y58 w60, V2 路径:
Gui, Main:Add, Edit, x85 y56 w420 h22 vAhkV2PathEdit, %ahkV2Path%
Gui, Main:Add, Button, x515 y55 w75 h24 gBrowseV2, 浏览...

; === 脚本选择区 ===
Gui, Main:Add, Text, x10 y105, 选择要运行的 AHK 脚本：
Gui, Main:Add, Edit, x10 y130 w420 h25 vTargetScriptEdit ReadOnly, 
Gui, Main:Add, Button, x440 y130 w80 h25 gBrowseScript, 浏览...

; 版本选择
Gui, Main:Add, Text, x530 y108 w70, 运行版本:
if (selectedVersion = "V1") {
    Gui, Main:Add, Radio, x530 y130 w40 vVersionRadio Checked gVersionChanged, V1
    Gui, Main:Add, Radio, x575 y130 w40 gVersionChanged, V2
} else {
    Gui, Main:Add, Radio, x530 y130 w40 vVersionRadio gVersionChanged, V1
    Gui, Main:Add, Radio, x575 y130 w40 Checked gVersionChanged, V2
}

; 运行按钮
Gui, Main:Add, Button, x10 y165 w120 h35 gRunScriptDebug, 🔍 调试运行
Gui, Main:Add, Button, x140 y165 w120 h35 gStopScript, ⏹️ 停止脚本
Gui, Main:Add, Button, x270 y165 w80 h35 gClearOutput, 🗑️ 清空
Gui, Main:Add, Button, x360 y165 w80 h35 gSavePaths, 💾 保存配置
Gui, Main:Add, Text, x460 y175 vMonitorStatus cGray, 状态：就绪

; 输出区域
Gui, Main:Add, Text, x10 y210, 输出信息（可直接复制）：
Gui, Main:Add, Edit, x10 y235 w590 h290 vOutputEdit ReadOnly +HScroll,

; 复制按钮
Gui, Main:Add, Button, x10 y535 w150 h30 gCopyOutput, 📋 复制全部输出
Gui, Main:Add, Text, x180 y540 cGray, 💡 支持 V1/V2 版本切换，自动监控错误弹窗

Gui, Main:Show, w610 h580
return

; ==============================
; 版本选择变化
; ==============================
VersionChanged:
    Gui, Main:Submit, NoHide
    if (VersionRadio = 1) {
        selectedVersion := "V1"
    } else {
        selectedVersion := "V2"
    }
return

; ==============================
; 浏览选择 V1 路径
; ==============================
BrowseV1:
    FileSelectFile, selectedFile, 3, , 选择 AHK V1 主程序, AutoHotkey (*.exe)
    if (selectedFile != "") {
        ahkV1Path := selectedFile
        GuiControl, Main:, AhkV1PathEdit, %selectedFile%
    }
return

; ==============================
; 浏览选择 V2 路径
; ==============================
BrowseV2:
    FileSelectFile, selectedFile, 3, , 选择 AHK V2 主程序, AutoHotkey (*.exe)
    if (selectedFile != "") {
        ahkV2Path := selectedFile
        GuiControl, Main:, AhkV2PathEdit, %selectedFile%
    }
return

; ==============================
; 保存路径配置
; ==============================
SavePaths:
    Gui, Main:Submit, NoHide
    IniWrite, %AhkV1PathEdit%, %A_ScriptDir%\AHK调试运行器.ini, Paths, V1Path
    IniWrite, %AhkV2PathEdit%, %A_ScriptDir%\AHK调试运行器.ini, Paths, V2Path
    IniWrite, %selectedVersion%, %A_ScriptDir%\AHK调试运行器.ini, Paths, SelectedVersion
    ahkV1Path := AhkV1PathEdit
    ahkV2Path := AhkV2PathEdit
    ToolTip, ✅ 配置已保存
    SetTimer, RemoveToolTip, -1500
return

; ==============================
; 浏览选择脚本
; ==============================
BrowseScript:
    FileSelectFile, selectedFile, 3, %A_ScriptDir%, 选择 AHK 脚本, AHK 脚本 (*.ahk)
    if (selectedFile != "") {
        targetScript := selectedFile
        GuiControl, Main:, TargetScriptEdit, %selectedFile%
        
        ; 自动检测脚本版本
        FileRead, scriptContent, %selectedFile%
        if (InStr(scriptContent, "#Requires AutoHotkey v2") || InStr(scriptContent, "#Requires Autohotkey v2")) {
            ; 检测到 V2 脚本
            GuiControl, Main:, VersionRadio, 0
            GuiControl, Main:, VersionRadio, |V2
            selectedVersion := "V2"
            AppendOutput("📝 自动检测：这是 V2 脚本")
        } else if (InStr(scriptContent, "#NoEnv") || InStr(scriptContent, "SetBatchLines")) {
            ; 检测到 V1 脚本
            GuiControl, Main:, VersionRadio, 1
            selectedVersion := "V1"
            AppendOutput("📝 自动检测：这是 V1 脚本")
        }
    }
return

; ==============================
; 调试运行（监控错误弹窗）
; ==============================
RunScriptDebug:
    Gui, Main:Submit, NoHide
    
    if (targetScript = "") {
        MsgBox, 48, 提示, 请先选择要运行的脚本！
        return
    }
    
    if (!FileExist(targetScript)) {
        MsgBox, 16, 错误, 文件不存在：`n%targetScript%
        return
    }
    
    ; 根据选择的版本获取对应的 AHK 路径
    if (selectedVersion = "V1") {
        ahkPath := AhkV1PathEdit
        versionStr := "V1"
    } else {
        ahkPath := AhkV2PathEdit
        versionStr := "V2"
    }
    
    ; 检查 AHK 路径是否配置
    if (ahkPath = "" || !FileExist(ahkPath)) {
        MsgBox, 48, 提示, 请先配置 AHK %versionStr% 的路径！`n`n当前路径：%ahkPath%
        return
    }
    
    AppendOutput("========================================")
    AppendOutput("开始调试运行：" targetScript)
    AppendOutput("使用版本：AHK " versionStr)
    AppendOutput("AHK 路径：" ahkPath)
    FormatTime, timeNow,, yyyy-MM-dd HH:mm:ss
    AppendOutput("时间：" timeNow)
    AppendOutput("========================================")
    
    ; 运行脚本
    Run, "%ahkPath%" "%targetScript%", , , targetPID
    
    if (targetPID = 0) {
        AppendOutput("❌ 启动失败！")
        return
    }
    
    AppendOutput("已启动，PID: " targetPID)
    GuiControl, Main:, MonitorStatus, 状态：🟢 监控中...
    
    ; 启动错误窗口监控
    isMonitoring := true
    SetTimer, MonitorErrorWindow, 100
    ; 启动进程结束监控
    SetTimer, MonitorProcessEnd, 500
return

; ==============================
; 监控错误弹窗（核心！）
; ==============================
MonitorErrorWindow:
    if (!isMonitoring)
        return
    
    ; 检测目标进程的错误窗口
    if WinExist("ahk_class #32770 ahk_pid " targetPID) {
        SetTimer, MonitorErrorWindow, Off
        
        ; 获取错误窗口标题
        WinGetTitle, errorTitle, ahk_class #32770 ahk_pid %targetPID%
        
        ; 获取错误内容（Static1 通常包含错误信息）
        ControlGetText, errorContent, Static1, ahk_class #32770 ahk_pid %targetPID%
        
        ; 记录错误
        AppendOutput("")
        AppendOutput("【检测到错误窗口】")
        AppendOutput("窗口标题: " errorTitle)
        AppendOutput("------------------------")
        AppendOutput(errorContent)
        AppendOutput("------------------------")
        AppendOutput("")
        AppendOutput("❌ 脚本执行出错！")
        
        GuiControl, Main:, MonitorStatus, 状态：🔴 发现错误
        
        ; 自动复制到剪贴板
        Clipboard := errorContent
        
        ; 弹出提示
        MsgBox, 48, 捕获到错误, 已捕获错误信息并复制到剪贴板！`n`n点击确定关闭错误窗口。
        
        ; 关闭错误窗口
        WinClose, ahk_class #32770 ahk_pid %targetPID%
        
        isMonitoring := false
        SetTimer, MonitorProcessEnd, Off
    }
return

; ==============================
; 监控进程结束
; ==============================
MonitorProcessEnd:
    if (!isMonitoring)
        return
    
    Process, Exist, %targetPID%
    if (!ErrorLevel) {
        ; 进程已结束
        SetTimer, MonitorProcessEnd, Off
        SetTimer, MonitorErrorWindow, Off
        isMonitoring := false
        
        ; 检查是否有错误窗口（可能还没检测到）
        Sleep, 200
        if WinExist("ahk_class #32770 ahk_exe AutoHotkey.exe") {
            ; 有错误窗口，尝试获取
            ControlGetText, errorContent, Static1, ahk_class #32770 ahk_exe AutoHotkey.exe
            if (errorContent != "") {
                AppendOutput("")
                AppendOutput("【检测到错误窗口】")
                AppendOutput(errorContent)
                AppendOutput("")
                AppendOutput("❌ 脚本执行出错！")
                GuiControl, Main:, MonitorStatus, 状态：🔴 发现错误
                Clipboard := errorContent
                return
            }
        }
        
        AppendOutput("")
        AppendOutput("✅ 脚本执行完成（或已退出）")
        GuiControl, Main:, MonitorStatus, 状态：就绪
    }
return

; ==============================
; 停止脚本
; ==============================
StopScript:
    if (targetPID != 0) {
        Process, Close, %targetPID%
        AppendOutput("已停止脚本 PID: " targetPID)
        targetPID := 0
    }
    isMonitoring := false
    SetTimer, MonitorErrorWindow, Off
    SetTimer, MonitorProcessEnd, Off
    GuiControl, Main:, MonitorStatus, 状态：就绪
return

; ==============================
; 输出管理
; ==============================
AppendOutput(text) {
    global outputText
    
    FormatTime, timeStr,, HH:mm:ss
    
    ; 如果是分隔线或标题，不加时间戳
    if (InStr(text, "====") || InStr(text, "【") || InStr(text, "----") || text = "") {
        outputText .= text "`r`n"
    } else {
        outputText .= "[" timeStr "] " text "`r`n"
    }
    
    GuiControl, Main:, OutputEdit, %outputText%
    
    ; 滚动到底部
    ControlSend, Edit2, ^{End}, AHK 调试运行器
}

ClearOutput:
    outputText := ""
    GuiControl, Main:, OutputEdit,
return

CopyOutput:
    Clipboard := outputText
    ToolTip, ✅ 已复制全部输出
    SetTimer, RemoveToolTip, -1500
return

RemoveToolTip:
    ToolTip
return

; ==============================
; 拖放支持
; ==============================
GuiDropFiles:
    Loop, Parse, A_GuiEvent, `n
    {
        if (A_Index = 1) {
            droppedFile := A_LoopField
            if (SubStr(droppedFile, -3) = ".ahk") {
                targetScript := droppedFile
                GuiControl, Main:, TargetScriptEdit, %droppedFile%
            } else {
                MsgBox, 48, 提示, 请拖放 .ahk 文件！
            }
        }
        break
    }
return

; ==============================
; 关闭
; ==============================
MainGuiClose:
    ; 停止监控
    isMonitoring := false
    SetTimer, MonitorErrorWindow, Off
    SetTimer, MonitorProcessEnd, Off
    ExitApp
return
