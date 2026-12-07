#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
;@Ahk2Exe-SetName Folder Creator
;@Ahk2Exe-SetDescription Folder Creator
;@Ahk2Exe-SetProductName Folder Creator
;@Ahk2Exe-SetVersion 2.0.1
;@Ahk2Exe-SetCompanyName Ahmed Abdulla
;@Ahk2Exe-SetCopyright Ahmed Abdulla

; ---------------------------------------------------------------------------
;  Folder Creator
;  Press a shortcut inside any Explorer folder (or right-click > "Create
;  project folders") and a fixed set of folders is created right there.
;
;  Command line:
;    (no args)          start in the tray and open Settings
;    /startup           start in the tray silently (used by Windows startup)
;    /create "<path>"   create the folders in <path> and exit (right-click menu)
;    /uninstall         remove startup + right-click entries and exit
; ---------------------------------------------------------------------------

global APP := "Folder Creator"
global APP_ID := "FolderCreator"
global CFG_DIR := A_AppData "\FolderCreator"
global CFG := CFG_DIR "\settings.ini"
global MSG_SHOW := 0x5A11
global DEFAULT_FOLDERS := ["Assets", "PSD + AI", "Ae", "Pr", "Render", "Music", "Sfx", "VO"]
global DEFAULT_KEY := "^+f"
global RUN_KEY := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
global MENU_KEYS := ["HKCU\Software\Classes\Directory\Background\shell\FolderCreator"
                   , "HKCU\Software\Classes\Directory\shell\FolderCreator"]

global Folders := []
global CurKey := ""
global ShowConfirm := false
global StartupOn := true
global MenuOn := true
global FirstRun := false
global SettingsGui := ""
global Notified := false

; ----------------------------- entry point ---------------------------------
mode := A_Args.Length ? StrLower(A_Args[1]) : ""

if (mode = "/create") {
    LoadSettings()
    target := A_Args.Length >= 2 ? A_Args[2] : ""
    ; Explorer passes "D:\" for a drive root; the trailing \" can arrive as a stray quote.
    target := Trim(target, ' "')
    CreateIn(target)
    if Notified
        Sleep(1600)
    ExitApp()
}

if (mode = "/uninstall") {
    SetStartup(false)
    SetContextMenu(false)
    ExitApp()
}

; Already running? Ask that copy to open its Settings, then quit.
if (other := FindOtherInstance()) {
    if (mode != "/startup")
        DllCall("PostMessage", "ptr", other, "uint", MSG_SHOW, "ptr", 0, "ptr", 0)
    ExitApp()
}

Persistent()
LoadSettings()
if FirstRun
    StoreSettings(Folders, StartupOn, MenuOn, ShowConfirm)
else {
    ; Re-apply so the paths stay correct after an update or reinstall.
    SetStartup(StartupOn)
    SetContextMenu(MenuOn)
}
if !ApplyHotkey(CurKey) {
    CurKey := ""
    ApplyHotkey(DEFAULT_KEY)
}
SetupTray()
OnMessage(MSG_SHOW, (*) => (ShowSettings(), 0))
if (mode != "/startup")
    ShowSettings()
return

; ----------------------------- folder creation -----------------------------
CreateIn(path) {
    if (path = "" || !DirExist(path)) {
        Notify("Open a normal folder first, then press the shortcut.")
        return
    }
    sep := (SubStr(path, -1) = "\") ? "" : "\"
    made := 0, failed := 0
    for name in Folders {
        full := path sep name
        if DirExist(full)
            continue
        try {
            DirCreate(full)
            made++
        } catch {
            failed++
        }
    }
    if failed
        Notify("Couldn't create " failed " folder(s) here. Check that you can write to this folder.")
    else if ShowConfirm
        Notify(made ? "✓ " made " folders created" : "All folders already exist here")
}

OnHotkey(*) {
    CreateIn(GetTargetPath())
}

; The folder the user is looking at right now.
GetTargetPath() {
    if (hwnd := WinActive("ahk_class CabinetWClass") || WinActive("ahk_class ExploreWClass"))
        return ExplorerPath(hwnd)
    if (WinActive("ahk_class Progman") || WinActive("ahk_class WorkerW"))
        return A_Desktop
    return ""
}

; Works with Windows 11 Explorer tabs: only the tab that is visible counts.
ExplorerPath(hwnd) {
    static IID_IShellBrowser := "{000214E2-0000-0000-C000-000000000046}"
    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", hwnd)
    for w in ComObject("Shell.Application").Windows() {
        try {
            if (w.hwnd != hwnd)
                continue
            if activeTab {
                sb := ComObjQuery(w, IID_IShellBrowser, IID_IShellBrowser)
                ComCall(3, sb, "uint*", &thisTab := 0)
                if (thisTab != activeTab)
                    continue
            }
            return w.Document.Folder.Self.Path
        }
    }
    return ""
}

; The shortcut only works while Explorer or the desktop is in front,
; so it never steals the same keys from Photoshop, After Effects, etc.
ExplorerIsActive(*) {
    return WinActive("ahk_class CabinetWClass") || WinActive("ahk_class ExploreWClass")
        || WinActive("ahk_class Progman") || WinActive("ahk_class WorkerW")
}

ApplyHotkey(newKey) {
    global CurKey
    if (newKey = "")
        return false
    HotIf(ExplorerIsActive)
    try {
        ; "$" = use the keyboard hook, so this app gets the keys first even if
        ; another program (e.g. an old version) has grabbed the same shortcut.
        Hotkey("$" newKey, OnHotkey, "On")
    } catch {
        HotIf()
        return false
    }
    if (CurKey != "" && CurKey != newKey)
        try Hotkey("$" CurKey, "Off")
    HotIf()
    CurKey := newKey
    return true
}

Notify(text) {
    global Notified := true
    ToolTip(text)
    SetTimer(() => ToolTip(), -1500)
}

; ----------------------------- settings ------------------------------------
LoadSettings() {
    global Folders, CurKey, ShowConfirm, StartupOn, MenuOn, FirstRun
    FirstRun := !FileExist(CFG)
    raw := IniRead(CFG, "Settings", "Folders", "")
    Folders := []
    for n in StrSplit(raw, "|") {
        n := Trim(n)
        if (n != "")
            Folders.Push(n)
    }
    if !Folders.Length
        Folders := DEFAULT_FOLDERS.Clone()
    CurKey := IniRead(CFG, "Settings", "Hotkey", DEFAULT_KEY)
    ShowConfirm := IniRead(CFG, "Settings", "Confirm", "0") = "1"
    StartupOn := IniRead(CFG, "Settings", "Startup", "1") = "1"
    MenuOn := IniRead(CFG, "Settings", "ContextMenu", "1") = "1"
}

StoreSettings(list, startup, menu, confirm) {
    global Folders, ShowConfirm, StartupOn, MenuOn, FirstRun
    Folders := list.Clone()
    StartupOn := !!startup, MenuOn := !!menu, ShowConfirm := !!confirm
    joined := ""
    for n in Folders
        joined .= (A_Index > 1 ? "|" : "") n
    DirCreate(CFG_DIR)
    if !FileExist(CFG)
        FileAppend("", CFG, "UTF-16")   ; UTF-16 so Arabic folder names save correctly
    IniWrite(joined, CFG, "Settings", "Folders")
    IniWrite(CurKey, CFG, "Settings", "Hotkey")
    IniWrite(ShowConfirm ? 1 : 0, CFG, "Settings", "Confirm")
    IniWrite(StartupOn ? 1 : 0, CFG, "Settings", "Startup")
    IniWrite(MenuOn ? 1 : 0, CFG, "Settings", "ContextMenu")
    FirstRun := false
    SetStartup(StartupOn)
    SetContextMenu(MenuOn)
}

LaunchCommand() {
    return A_IsCompiled ? '"' A_ScriptFullPath '"' : '"' A_AhkPath '" "' A_ScriptFullPath '"'
}

SetStartup(on) {
    if on
        RegWrite(LaunchCommand() " /startup", "REG_SZ", RUN_KEY, APP_ID)
    else
        try RegDelete(RUN_KEY, APP_ID)
}

SetContextMenu(on) {
    if !on {
        for k in MENU_KEYS
            try RegDeleteKey(k)
        return
    }
    icon := A_IsCompiled ? A_ScriptFullPath : A_AhkPath
    args := [' /create "%V"', ' /create "%1"']
    for i, k in MENU_KEYS {
        RegWrite("Create project folders", "REG_SZ", k)
        RegWrite(icon, "REG_SZ", k, "Icon")
        RegWrite(LaunchCommand() args[i], "REG_SZ", k "\command")
    }
}

FindOtherInstance() {
    DetectHiddenWindows(true)
    for hwnd in WinGetList(A_ScriptFullPath " ahk_class AutoHotkey")
        if (hwnd != A_ScriptHwnd)
            return hwnd
    return 0
}

; ----------------------------- tray ----------------------------------------
SetupTray() {
    A_IconHidden := false
    A_IconTip := APP
    t := A_TrayMenu
    t.Delete()
    t.Add("Settings", (*) => ShowSettings())
    t.Add()
    t.Add("Exit", (*) => ExitApp())
    t.Default := "Settings"
}

; ----------------------------- settings window -----------------------------
ShowSettings() {
    global SettingsGui
    if IsObject(SettingsGui) {
        SettingsGui.Show()
        return
    }
    work := Folders.Clone()

    g := Gui(, APP)
    SettingsGui := g
    g.SetFont("s10", "Segoe UI")
    g.MarginX := 18, g.MarginY := 16

    g.SetFont("s10 bold")
    g.Add("Text", "xm", "Shortcut")
    g.SetFont("s10 norm")
    g.Add("Text", "xm y+2 cGray", "Click the box, then press the keys you want (use Ctrl or Alt).")
    hk := g.Add("Hotkey", "xm y+8 w372")
    hk.Value := CurKey

    g.SetFont("s10 bold")
    g.Add("Text", "xm y+20", "Folders")
    g.SetFont("s10 norm")
    g.Add("Text", "xm y+2 cGray", "Created inside the folder you are in. Double-click a name to rename it.")
    lb := g.Add("ListBox", "xm y+8 w258 r11", work)
    lb.GetPos(&lx, &ly, &lw, &lh)
    g.Add("Button", "x+10 yp w104", "Add").OnEvent("Click", AddItem)
    g.Add("Button", "xp y+6 w104", "Rename").OnEvent("Click", RenameItem)
    g.Add("Button", "xp y+6 w104", "Remove").OnEvent("Click", RemoveItem)
    g.Add("Button", "xp y+16 w104", "Move up").OnEvent("Click", (*) => MoveItem(-1))
    g.Add("Button", "xp y+6 w104", "Move down").OnEvent("Click", (*) => MoveItem(1))
    g.Add("Button", "xp y+16 w104", "Reset").OnEvent("Click", ResetItems)
    lb.OnEvent("DoubleClick", RenameItem)

    cbStart := g.Add("CheckBox", "xm y" (ly + lh + 18) " Checked" StartupOn, "Start automatically with Windows")
    cbMenu := g.Add("CheckBox", "xm y+8 Checked" MenuOn, 'Add "Create project folders" to the right-click menu')
    cbConfirm := g.Add("CheckBox", "xm y+8 Checked" ShowConfirm, "Show a small confirmation after creating folders")

    btnSave := g.Add("Button", "xm y+22 w120 Default", "Save")
    btnClose := g.Add("Button", "x+10 yp w100", "Close")
    btnSave.OnEvent("Click", SaveIt)
    btnClose.OnEvent("Click", CloseIt)
    g.OnEvent("Close", CloseIt)
    g.OnEvent("Escape", CloseIt)

    g.Show()
    lb.Focus()   ; keep stray key presses out of the shortcut box
    return

    Refresh(sel := 0) {
        lb.Delete()
        lb.Add(work)
        if sel
            lb.Choose(sel)
    }

    HasName(name, skip := 0) {
        for i, n in work
            if (i != skip && n = name)
                return true
        return false
    }

    AskName(title, def := "") {
        g.Opt("+OwnDialogs")
        loop {
            r := InputBox("Folder name:", title, "w340 h130", def)
            if (r.Result != "OK")
                return ""
            name := Trim(r.Value)
            if (name = "")
                return ""
            if RegExMatch(name, '[\\/:*?"<>|]') {
                MsgBox('A folder name cannot contain any of these:   \ / : * ? " < > |', APP, "Icon!")
                def := name
                continue
            }
            return name
        }
    }

    AddItem(*) {
        name := AskName("Add folder")
        if (name = "")
            return
        if HasName(name) {
            g.Opt("+OwnDialogs")
            MsgBox('"' name '" is already in the list.', APP, "Icon!")
            return
        }
        work.Push(name)
        Refresh(work.Length)
    }

    RenameItem(*) {
        i := lb.Value
        if !i
            return
        name := AskName("Rename folder", work[i])
        if (name = "")
            return
        if HasName(name, i) {
            g.Opt("+OwnDialogs")
            MsgBox('"' name '" is already in the list.', APP, "Icon!")
            return
        }
        work[i] := name
        Refresh(i)
    }

    RemoveItem(*) {
        i := lb.Value
        if !i
            return
        work.RemoveAt(i)
        Refresh(Min(i, work.Length))
    }

    MoveItem(d) {
        i := lb.Value
        j := i + d
        if (!i || j < 1 || j > work.Length)
            return
        t := work[i], work[i] := work[j], work[j] := t
        Refresh(j)
    }

    ResetItems(*) {
        work.Length := 0
        work.Push(DEFAULT_FOLDERS*)
        Refresh()
    }

    SaveIt(*) {
        g.Opt("+OwnDialogs")
        newKey := hk.Value
        if (newKey = "") {
            MsgBox("Please set a shortcut first.", APP, "Icon!")
            return
        }
        if !RegExMatch(newKey, "[\^!]") {
            MsgBox("Please include Ctrl or Alt in the shortcut (for example Ctrl + Shift + F), so it doesn't get in the way of normal typing.", APP, "Icon!")
            return
        }
        if !work.Length {
            MsgBox("Add at least one folder.", APP, "Icon!")
            return
        }
        if !ApplyHotkey(newKey) {
            MsgBox("Windows didn't accept that shortcut. Please try another one.", APP, "Icon!")
            return
        }
        StoreSettings(work, cbStart.Value, cbMenu.Value, cbConfirm.Value)
        CloseIt()
    }

    CloseIt(*) {
        CloseSettings()
    }
}

CloseSettings() {
    global SettingsGui
    if IsObject(SettingsGui)
        SettingsGui.Destroy()
    SettingsGui := ""
}
