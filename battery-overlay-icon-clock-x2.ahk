#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; 画面右下に時刻と電池残量を常時表示する (タスクバー自動隠し用) - 時計付きアイコン版 (縦横2倍)
; 電池の形の中に残量を緑で塗り、給電中は雷マークを重ねる。その左に時刻を出す
; 終了: 通知領域の AutoHotkey アイコンを右クリック → Exit

; ---- 設定 ------------------------------------------------------------
SCALE       := 2        ; 大きさの倍率 (1 = 標準、2 = 縦横2倍)
OPACITY     := 170      ; 不透明度 0-255 (小さいほど薄い、255 で透過なし)
MARK_ON     := "AC"     ; 雷マークを出す条件: "AC" = ACアダプタ接続中 / "CHARGING" = 実際に充電している間だけ
LOW_PCT     := 20       ; これ以下で赤くする残量 % (電池駆動時のみ)
INTERVAL_MS := 30000    ; 更新間隔 (ミリ秒)。時刻もこの間隔で書き換えるので、分の切り替わりは最大でこの時間だけ遅れる

COLOR_BG    := "000000" ; 背景
COLOR_CLOCK := "FFFFFF" ; 時刻の文字
COLOR_FRAME := "E6E6E6" ; 電池の枠
COLOR_FILL  := "3CC864" ; 残量 (通常)
COLOR_LOW   := "FF5555" ; 残量 (少ないとき)
COLOR_BOLT  := "FFFFFF" ; 雷マーク
COLOR_EDGE  := "000000" ; 雷マークのふち
; ----------------------------------------------------------------------

; 寸法 (96dpi・SCALE=1 のときのピクセル数を基準に、倍率と画面の DPI を掛ける)
S     := SCALE * A_ScreenDPI / 96
PAD   := Px(3)            ; 外側の余白
BODY_W := Px(30)          ; 電池本体の幅
BODY_H := Px(14)          ; 電池本体の高さ
NUB_W := Px(3)            ; 右端の突起の幅
NUB_H := Px(6)            ; 右端の突起の高さ
LINE  := Px(1)            ; 枠線の太さ
GAP   := Px(1)            ; 枠と残量の間のすき間
PIC_W := PAD + BODY_W + NUB_W + PAD   ; 電池の絵の幅 (左右の余白を含む)
WIN_H := PAD + BODY_H + PAD

lastKey := ""

; +E0x20 = クリック透過 (下のウィンドウをそのまま操作できる)
; -DPIScale = 寸法を自前で計算しているので、AutoHotkey 側の自動拡大は切る
g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")
g.BackColor := COLOR_BG
g.MarginX := 0
g.MarginY := 0
; 時刻は Text コントロール。文字の大きさはポイント指定なので、-DPIScale でも画面の DPI に合わせて大きくなる
; 幅は指定しない。最初の文字列 ("00:00") がちょうど収まる幅になる (数字はどれも同じ幅)
; 0x200 = SS_CENTERIMAGE (文字を上下中央に置く)
g.SetFont("s" Round(9 * SCALE) " c" COLOR_CLOCK, "Segoe UI")
clock := g.AddText("x" PAD " y0 h" WIN_H " 0x200", "00:00")
clock.GetPos(,, &clockW)
WIN_W := PAD + clockW + PIC_W
pic := g.AddPicture("x" (PAD + clockW) " y0 w" PIC_W " h" WIN_H, "HBITMAP:" Render(255, false, false))
g.Show("NoActivate x0 y0 w" WIN_W " h" WIN_H)
WinSetTransparent(Min(255, Max(0, OPACITY)), g)

Update()
SetTimer(Update, INTERVAL_MS)

Update() {
    global lastKey

    clock.Text := FormatTime(, "HH:mm")

    ; SYSTEM_POWER_STATUS: [0]=ACLineStatus, [1]=BatteryFlag (8=充電中), [2]=BatteryLifePercent (255=不明)
    sps := Buffer(12, 0)
    DllCall("GetSystemPowerStatus", "Ptr", sps)
    ac   := NumGet(sps, 0, "UChar")
    flag := NumGet(sps, 1, "UChar")
    pct  := NumGet(sps, 2, "UChar")

    charging := (flag != 255) && (flag & 8)
    mark := (MARK_ON = "CHARGING") ? charging : (ac = 1)
    low  := (pct <= LOW_PCT && ac != 1)

    ; 状態が変わったときだけ描き直す
    key := pct "|" mark "|" low
    if (key != lastKey) {
        pic.Value := "HBITMAP:" Render(pct, mark, low)
        lastKey := key
    }

    ; 解像度変更や他の最前面ウィンドウに備えて、位置と最前面を毎回かけ直す
    WinGetPos(,, &w, &h, g)
    MonitorGet(MonitorGetPrimary(), &left, &top, &right, &bottom)
    WinMove(right - w, bottom - h,,, g)
    WinSetAlwaysOnTop(1, g)
}

; 電池の絵 (PIC_W x WIN_H) をメモリ上のビットマップに描いて、そのハンドルを返す
; (渡したビットマップは Picture コントロール側で破棄される)
Render(pct, mark, low) {
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", PIC_W, "Int", WIN_H, "Ptr")
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    oldBmp := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")

    ; 背景
    FillBox(hdc, 0, 0, PIC_W, WIN_H, COLOR_BG)

    ; 枠 (外側を枠の色で塗り、内側を背景色で抜く) と右端の突起
    RoundBox(hdc, PAD, PAD, BODY_W, BODY_H, LINE * 4, COLOR_FRAME)
    RoundBox(hdc, PAD + LINE, PAD + LINE, BODY_W - 2 * LINE, BODY_H - 2 * LINE, LINE * 2, COLOR_BG)
    FillBox(hdc, PAD + BODY_W, PAD + (BODY_H - NUB_H) // 2, NUB_W, NUB_H, COLOR_FRAME)

    ; 残量
    inset  := LINE + GAP
    innerW := BODY_W - 2 * inset
    innerH := BODY_H - 2 * inset
    if (pct != 255 && pct > 0) {
        fillW := Max(1, Round(innerW * Min(pct, 100) / 100))
        FillBox(hdc, PAD + inset, PAD + inset, fillW, innerH, low ? COLOR_LOW : COLOR_FILL)
    }

    ; 雷マーク (電池本体の中央、小さくても見えるように上下へ少しはみ出させる)
    if (mark) {
        over  := Px(2)
        boltH := BODY_H + 2 * over
        boltW := Round(boltH * 0.62)
        DrawBolt(hdc, PAD + (BODY_W - boltW) // 2, PAD - over, boltW, boltH)
    }

    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldBmp, "Ptr")
    DllCall("DeleteDC", "Ptr", hdc)
    return hbm
}

Px(n) => Max(1, Round(n * S))

; "RRGGBB" → GDI の COLORREF (0x00BBGGRR)
ColorRef(hex) {
    n := Integer("0x" hex)
    return ((n & 0xFF) << 16) | (n & 0xFF00) | ((n >> 16) & 0xFF)
}

FillBox(hdc, x, y, w, h, hex) {
    rc := Buffer(16)
    NumPut("Int", x, "Int", y, "Int", x + w, "Int", y + h, rc)
    brush := DllCall("CreateSolidBrush", "UInt", ColorRef(hex), "Ptr")
    DllCall("FillRect", "Ptr", hdc, "Ptr", rc, "Ptr", brush)
    DllCall("DeleteObject", "Ptr", brush)
}

RoundBox(hdc, x, y, w, h, corner, hex) {
    brush := DllCall("CreateSolidBrush", "UInt", ColorRef(hex), "Ptr")
    oldBrush := DllCall("SelectObject", "Ptr", hdc, "Ptr", brush, "Ptr")
    oldPen := DllCall("SelectObject", "Ptr", hdc, "Ptr", DllCall("GetStockObject", "Int", 8, "Ptr"), "Ptr")  ; 8 = NULL_PEN
    ; NULL_PEN のときは右端・下端が 1px 内側になるので +1 する
    DllCall("RoundRect", "Ptr", hdc, "Int", x, "Int", y, "Int", x + w + 1, "Int", y + h + 1, "Int", corner, "Int", corner)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldBrush, "Ptr")
    DllCall("DeleteObject", "Ptr", brush)
}

DrawBolt(hdc, x, y, w, h) {
    ; 幅・高さを 1 とした雷の形 (上の角から時計回り)
    static shape := [[0.66, 0.00], [0.08, 0.58], [0.46, 0.58], [0.34, 1.00], [0.92, 0.42], [0.54, 0.42]]
    pts := Buffer(8 * shape.Length)
    for i, p in shape
        NumPut("Int", x + Round(p[1] * (w - 1)), "Int", y + Round(p[2] * (h - 1)), pts, (i - 1) * 8)

    ; 先にふちの色の太線つきで描いて下地を抜き、その上に雷の色で描く
    ; (残量の緑や枠の線と重なっても形が見えるようにするため)
    FillPolygon(hdc, pts, shape.Length, COLOR_EDGE, Max(2, Round(S * 2)))
    FillPolygon(hdc, pts, shape.Length, COLOR_BOLT, 1)
}

; 多角形を 1 色で塗る (同じ色の線で輪郭も描く)
FillPolygon(hdc, pts, count, hex, lineWidth) {
    color := ColorRef(hex)
    brush := DllCall("CreateSolidBrush", "UInt", color, "Ptr")
    pen := DllCall("CreatePen", "Int", 0, "Int", lineWidth, "UInt", color, "Ptr")  ; 0 = PS_SOLID
    oldBrush := DllCall("SelectObject", "Ptr", hdc, "Ptr", brush, "Ptr")
    oldPen := DllCall("SelectObject", "Ptr", hdc, "Ptr", pen, "Ptr")
    DllCall("Polygon", "Ptr", hdc, "Ptr", pts, "Int", count)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldBrush, "Ptr")
    DllCall("DeleteObject", "Ptr", pen)
    DllCall("DeleteObject", "Ptr", brush)
}
