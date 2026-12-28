#Requires AutoHotkey v2.0
#SingleInstance Force

CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
CoordMode "ToolTip", "Screen"

iniFile := A_ScriptDir "\GiftSorter.ini"

; Box color = gift color (red = star, green = heart, blue = diamond)
colors := Map("red", 0xFF2338, "green", 0x07B566, "blue", 0x3584D9)
variation := 40      ; how different a color may be and still match

names := ["area1", "area2", "red", "green", "blue", "ebutton"]
prompts := [
    "1/6: Mouse on TOP-LEFT of the dark gift path (inside the doorway), press F1",
    "2/6: Mouse on BOTTOM-RIGHT of the gift path (just ABOVE the boxes), press F1",
    "3/6: Mouse on the RED box, press F1",
    "4/6: Mouse on the GREEN box, press F1",
    "5/6: Mouse on the BLUE box, press F1",
    "6/6: LEAVE the mini game. When you see the blue E button, put the mouse on it and press F1"
]

points := Map()
step := 0
running := false

; ---------- Window ----------
win := Gui("+AlwaysOnTop", "Gift Sorter")
win.Add("Text", "w200", "Seconds to wait when E shows:")
edWait := win.Add("Edit", "w200", IniRead(iniFile, "settings", "wait", "4"))
win.Add("Text", "w200", "Seconds after a click:")
edDelay := win.Add("Edit", "w200", IniRead(iniFile, "settings", "delay", "0.8"))
win.Add("Text", "w200", "Seconds to hold E:")
edHold := win.Add("Edit", "w200", IniRead(iniFile, "settings", "hold", "0.2"))
status := win.Add("Text", "w200 h70", "F1 = setup, F2 = start, F3 = stop, F4 = save Play again button")
win.OnEvent("Close", (*) => ExitApp())
win.Show("x10 y10")

; Load saved positions
for name in names {
    x := IniRead(iniFile, "points", name "x", "")
    y := IniRead(iniFile, "points", name "y", "")
    if (x != "" && y != "")
        points[name] := {x: Integer(x), y: Integer(y)}
}

px := IniRead(iniFile, "points", "againx", "")
py := IniRead(iniFile, "points", "againy", "")
if (px != "" && py != "")
    points["again"] := {x: Integer(px), y: Integer(py)}

; Put the mouse on the "Play again" button and press F4
F4:: {
    MouseGetPos &x, &y
    points["again"] := {x: x, y: y}
    IniWrite x, iniFile, "points", "againx"
    IniWrite y, iniFile, "points", "againy"
    status.Value := "Play again button saved."
}

; ---------- Setup ----------
F1:: {
    global step, running
    if running
        return
    if (step > 0) {
        MouseGetPos &x, &y
        name := names[step]
        points[name] := {x: x, y: y}
        IniWrite x, iniFile, "points", name "x"
        IniWrite y, iniFile, "points", name "y"
    }
    step += 1
    if (step > names.Length) {
        step := 0
        ToolTip
        status.Value := "Setup saved. Press F2 to start."
        return
    }
    ToolTip prompts[step], 250, 10
}

; ---------- Start / stop ----------
F3:: {
    global running
    running := false
    status.Value := "Stopped."
}

F2:: {
    global running
    if running
        return
    if (!HasAllPoints() || step > 0) {
        status.Value := "Do the setup first (F1)."
        return
    }
    if !(IsNumber(edWait.Value)
        && IsNumber(edDelay.Value) && IsNumber(edHold.Value)) {
        status.Value := "Please type numbers only."
        return
    }
    IniWrite edWait.Value, iniFile, "settings", "wait"
    IniWrite edDelay.Value, iniFile, "settings", "delay"
    IniWrite edHold.Value, iniFile, "settings", "hold"

    running := true
    presses := 0

    while running {
        ; the E button only shows when you are NOT in the mini game
        if EShown() {
            status.Value := "E button seen. Waiting " edWait.Value " sec..."
            Pause_(edWait.Value)
            if (running && EShown()) {
                Send "{e down}"
                Sleep Round(edHold.Value * 1000)
                Send "{e up}"
                presses += 1
                status.Value := "Pressed E (" presses ")"
                Pause_(1.5)
            }
            continue
        }

        if AgainShown() {
            ClickAt(points["again"])
            status.Value := "Clicked Play again"
            Pause_(1.5)
            continue
        }

        color := GiftColor()
        if (color != "") {
            ClickAt(points[color])
            Pause_(edDelay.Value)
        } else
            Sleep 60
    }
    status.Value := "Stopped."
}

; ---------- Helpers ----------
HasAllPoints() {
    for name in names
        if !points.Has(name)
            return false
    return true
}

; True if the dark "Play again" button (with cream text) is on screen
AgainShown() {
    if !points.Has("again")
        return false
    p := points["again"]
    x1 := p.x - 120, y1 := p.y - 30, x2 := p.x + 120, y2 := p.y + 30
    return PixelSearch(&x, &y, x1, y1, x2, y2, 0x12524F, 8)
        && PixelSearch(&tx, &ty, x1, y1, x2, y2, 0xFFF7DC, 10)
}

; Returns true and the position if this color is in the gift area
FindGift(color, &x, &y) {
    a := points["area1"], b := points["area2"]
    return PixelSearch(&x, &y, a.x, a.y, b.x, b.y, colors[color], variation)
}

; Returns the color of the gift on the path, or ""
GiftColor() {
    first := OneColor()
    Sleep 60
    ; need the same single color twice in a row
    return (first = OneColor()) ? first : ""
}

OneColor() {
    found := "", count := 0
    for name, rgb in colors {
        if FindGift(name, &x, &y) {
            found := name
            count += 1
        }
    }
    return (count = 1) ? found : ""
}

; True if the blue E button (with its white letter) is on screen
EShown() {
    p := points["ebutton"]
    x1 := p.x - 60, y1 := p.y - 60, x2 := p.x + 60, y2 := p.y + 60
    return PixelSearch(&x, &y, x1, y1, x2, y2, 0x296DCC, 10)
        && PixelSearch(&wx, &wy, x, y - 30, x + 50, y + 50, 0xFFFFFF, 10)
}

ClickAt(p) {
    MouseMove p.x, p.y, 2
    ; tiny extra move so games like Roblox notice the mouse
    DllCall("mouse_event", "UInt", 0x0001, "Int", 1, "Int", 1, "UInt", 0, "UPtr", 0)
    Sleep 50
    Click "Down"
    Sleep 40
    Click "Up"
}

; Sleep that F3 can stop
Pause_(seconds) {
    end := A_TickCount + Round(seconds * 1000)
    while (running && A_TickCount < end)
        Sleep 50
}
