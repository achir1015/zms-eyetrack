extends AppPage
## 設定：點選方式（捏合／注視停留／刻意眨眼）、停留時間、視線平滑、注視回饋、電腦版眼動來源、音量、語音字幕、教學。

var box: VBoxContainer
var _tobii_lbl: Label


func _ready() -> void:
	title("設定", "")
	var sc := Ui.scroll(body)
	box = Ui.vbox(sc, 12)
	_build()


func _sec(t: String) -> void:
	Ui.label(box, t, 28, Ui.TEAL)


func _slider(t: String, key: String, lo: float, hi: float, step: float, fmt: String) -> void:
	var h := Ui.hbox(box, 14)
	Ui.label(h, t, 26).custom_minimum_size = Vector2(300, 0)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(App.settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 50)
	h.add_child(s)
	var l := Ui.label(h, fmt % s.value, 26)
	l.custom_minimum_size = Vector2(110, 0)
	s.value_changed.connect(func(v):
		App.settings[key] = v
		l.text = fmt % v
		App.save())


func _tog(t: String, key: String) -> void:
	Ui.toggle(box, t, bool(App.settings[key]), func(on): App.settings[key] = on; App.save(), 26)


func _build() -> void:
	_sec("點選方式（可同時打開）")
	_tog("捏合手指（拇指碰食指）／手把板機", "click_pinch")
	_tog("注視停留（看著不動就點）", "click_dwell")
	_tog("刻意眨眼（閉眼約半秒再張開，需 Quest Pro 臉部追蹤）", "click_blink")
	_tog("沒偵測到手時自動改用注視停留（完全不用手也能操作）", "auto_dwell")
	_slider("停留時間", "dwell", 0.5, 2.5, 0.1, "%.1f 秒")
	_sec("視線")
	_slider("視線平滑（越大越穩但越慢）", "gaze_smooth", 0.0, 0.9, 0.05, "%.2f")
	_tog("注視回饋（看著的按鈕會放大發亮）", "hover_fx")
	_tog("顯示視線光點", "show_gaze")
	if not App.xr and not App.phone:
		_sec("電腦版的「眼睛」")
		var h := Ui.hbox(box, 10)
		for m in [["mouse", "滑鼠"], ["sim", "模擬眼動（示範）"], ["tobii", "Tobii 眼動儀（眼動鼠）"]]:
			var b := Ui.button(h, m[1], _pc.bind(m[0]), 24)
			b.modulate = Color(1, 1, 1) if App.settings.pc_gaze == m[0] else Color(1, 1, 1, 0.5)
		_tobii_lbl = Ui.label(box, "", 22, Ui.MUTED, true)
	if App.phone:
		_sec("手機的「眼睛」")
		_tog("轉動／傾斜手機＝轉頭（陀螺儀）", "phone_tilt")
		Ui.label(box, "手指點哪裡就是看哪裡；手指放開約 1.5 秒後，改用畫面中央的準心當視線（像戴頭盔用頭瞄準）。兩指拖曳也能轉頭。", 22, Ui.MUTED, true)
		Ui.button(box, "◎ 視線回正", func(): App.main.recenter_view(), 24)
	_sec("聲音")
	_slider("音效音量", "volume", 0.0, 1.0, 0.05, "%.2f")
	_slider("音樂音量", "music_volume", 0.0, 1.0, 0.05, "%.2f")
	_tog("語音教學（真人語音）", "voice_on")
	_tog("字幕", "subtitles")
	_sec("其他")
	var h2 := Ui.hbox(box, 10)
	Ui.button(h2, "重新播放語音教學", func(): App.main.start_tutorial(), 24, Ui.WARM)
	Ui.button(h2, "重設各 App 語音簡介", func(): App.settings.app_intro = {}; App.save(); Snd.play("click"), 24)
	Ui.button(h2, "主畫面轉回正前方", func(): App.main.launcher.recenter(), 24)


func _pc(m: String) -> void:
	App.settings.pc_gaze = m
	App.save()
	if m != "tobii":
		Eye.stop_tobii()
	Ui.clear(box)
	_build()


func _process(_dt: float) -> void:
	if _tobii_lbl:
		_tobii_lbl.text = "目前：%s%s" % [Eye.source_text(), "　" + Eye.tobii_msg if App.settings.pc_gaze == "tobii" else "　（Tobii 需先開「眼動鼠」並打開遊戲連線，本程式連 127.0.0.1:47961）"]
