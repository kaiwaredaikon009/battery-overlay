#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; 画面右下に電池残量を小さく常時表示する (タスクバー自動隠し用)
; 終了: 通知領域の AutoHotkey アイコンを右クリック → Exit

INTERVAL_MS := 30000   ; 更新間隔
OPACITY     := 170     ; 0-255 (小さいほど薄い)
LOW_PCT     := 20      ; これ以下で赤字

; +E0x20 = クリック透過 (下のウィンドウをそのまま操作できる)
g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
g.BackColor := "000000"
g.MarginX := 4
g.MarginY := 0
g.SetFont("s9 cFFFFFF", "Segoe UI")
txt := g.AddText("w40 Right", "--%")
g.Show("NoActivate x0 y0")
WinSetTransparent(OPACITY, g)

Update()
SetTimer(Update, INTERVAL_MS)

Update() {
    ; SYSTEM_POWER_STATUS: [0]=ACLineStatus, [2]=BatteryLifePercent (255=不明)
    sps := Buffer(12, 0)
    DllCall("GetSystemPowerStatus", "Ptr", sps)
    ac  := NumGet(sps, 0, "UChar")
    pct := NumGet(sps, 2, "UChar")

    txt.SetFont((pct <= LOW_PCT && ac != 1) ? "cFF5555" : "cFFFFFF")
    txt.Text := (ac = 1 ? "+" : "") . (pct = 255 ? "--" : pct) . "%"

    ; 解像度変更や他の最前面ウィンドウに備えて、位置と最前面を毎回かけ直す
    WinGetPos(,, &w, &h, g)
    MonitorGet(MonitorGetPrimary(), &left, &top, &right, &bottom)
    WinMove(right - w, bottom - h,,, g)
    WinSetAlwaysOnTop(1, g)
}
