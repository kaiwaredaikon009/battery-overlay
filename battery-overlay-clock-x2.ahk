#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; 画面右下に時刻と電池残量を常時表示する (タスクバー自動隠し用) - 時計付き文字版 (縦横2倍)
; 終了: 通知領域の AutoHotkey アイコンを右クリック → Exit

; ---- 設定 ------------------------------------------------------------
SCALE       := 2        ; 大きさの倍率 (1 = 標準、2 = 縦横2倍)
OPACITY     := 170      ; 不透明度 0-255 (小さいほど薄い、255 で透過なし)
MARK_ON     := "AC"     ; "+" を出す条件: "AC" = ACアダプタ接続中 / "CHARGING" = 実際に充電している間だけ
LOW_PCT     := 20       ; これ以下で赤字にする残量 % (電池駆動時のみ)
INTERVAL_MS := 30000    ; 更新間隔 (ミリ秒)。時刻もこの間隔で書き換えるので、分の切り替わりは最大でこの時間だけ遅れる
; ----------------------------------------------------------------------

; +E0x20 = クリック透過 (下のウィンドウをそのまま操作できる)
g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")
g.BackColor := "000000"
g.MarginX := Round(4 * SCALE)
g.MarginY := 0
g.SetFont("s" Round(9 * SCALE) " cFFFFFF", "Segoe UI")
; 時刻と残量は別のコントロールにする (残量が少ないときに赤くするのは残量だけ)
; 時刻は幅を指定しない。最初の文字列 ("00:00") がちょうど収まる幅になる (数字はどれも同じ幅)
clock := g.AddText("Right", "00:00")
txt := g.AddText("x+" Round(2 * SCALE) " yp w" Round(40 * SCALE) " Right", "--%")
g.Show("NoActivate x0 y0")
WinSetTransparent(Min(255, Max(0, OPACITY)), g)

Update()
SetTimer(Update, INTERVAL_MS)

Update() {
    clock.Text := FormatTime(, "HH:mm")

    ; SYSTEM_POWER_STATUS: [0]=ACLineStatus, [1]=BatteryFlag (8=充電中), [2]=BatteryLifePercent (255=不明)
    sps := Buffer(12, 0)
    DllCall("GetSystemPowerStatus", "Ptr", sps)
    ac   := NumGet(sps, 0, "UChar")
    flag := NumGet(sps, 1, "UChar")
    pct  := NumGet(sps, 2, "UChar")

    charging := (flag != 255) && (flag & 8)
    mark := (MARK_ON = "CHARGING") ? charging : (ac = 1)

    txt.SetFont((pct <= LOW_PCT && ac != 1) ? "cFF5555" : "cFFFFFF")
    txt.Text := (mark ? "+" : "") . (pct = 255 ? "--" : pct) . "%"

    ; 解像度変更や他の最前面ウィンドウに備えて、位置と最前面を毎回かけ直す
    WinGetPos(,, &w, &h, g)
    MonitorGet(MonitorGetPrimary(), &left, &top, &right, &bottom)
    WinMove(right - w, bottom - h,,, g)
    WinSetAlwaysOnTop(1, g)
}
