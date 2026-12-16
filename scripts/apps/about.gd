extends AppPage
## 關於與更新：版本、檢查更新（Windows 自動下載安裝；Quest／Mac 開下載頁）、署名、隱私說明。

var st: Label
var bar: ProgressBar
var upd: Button


func _ready() -> void:
	var h := Ui.hbox(body, 20)
	var ic := TextureRect.new()
	ic.texture = load("res://icon.png")
	ic.custom_minimum_size = Vector2(150, 150)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.add_child(ic)
	var v := Ui.vbox(h, 6)
	Ui.label(v, App.APP_NAME, 44)
	Ui.label(v, "版本 %s（%s）" % [Updater.current_version(), Updater.platform_name() if not App.xr else "Meta Quest"], 26, Ui.MUTED)
	Ui.label(v, "開發：吳玉柱 先生 與 Claude AI Opus 5.5", 26, Ui.TEAL)
	Ui.label(body, "用 Meta Quest Pro 的眼動追蹤＋手勢捏合，體驗空間運算介面：看著就選取、捏一下就點選。內建眼動校正、注視練習遊戲、眼控貪吃蛇、注視熱點分析、眼動紀錄器（可匯出 CSV），以及給說話不方便的人用的常用語與眼控鍵盤。", 24, Ui.INK, true)
	Ui.label(body, "隱私：眼動資料只存在本機，連線您自己單位的管理伺服器時才上傳到該電腦，不會傳到網路上的其他地方。", 22, Ui.MUTED, true)
	Ui.spacer(body)
	st = Ui.label(body, "", 26, Ui.INK, true)
	bar = ProgressBar.new()
	bar.visible = false
	bar.custom_minimum_size = Vector2(0, 20)
	body.add_child(bar)
	var h2 := Ui.hbox(body, 12)
	Ui.button(h2, "檢查更新", func(): st.text = "檢查中…"; Updater.check(), 28, Ui.BLUE)
	upd = Ui.button(h2, "下載並更新", func(): Updater.apply_update(), 28, Ui.OK)
	upd.visible = false
	Ui.button(h2, "官方網站", func(): OS.shell_open(Updater.SITE), 26)
	Updater.checked.connect(_on_checked)
	Updater.progress.connect(func(r, t): bar.visible = true; bar.value = r * 100; st.text = t)
	Updater.failed.connect(func(m): st.text = "更新失敗：" + m)


func _on_checked(has: bool, latest: String, notes: String) -> void:
	if has:
		st.text = "有新版本 %s！\n%s" % [latest, notes]
		upd.visible = true
	else:
		st.text = "已經是最新版（%s）。" % Updater.current_version()
