extends AppPage
## 駕照筆試（VR 台灣街景版）：題目全部取自交通部公路局公開的「駕照筆試題庫」（機車 808 題、汽車 1090 題）。
## 你坐在車上沿著台灣街道慢慢開，路邊出現交通標誌就停車作答；看著答案（注視停留）或捏一下選擇。
##   練習：10 題；標誌題：只考有圖的標誌、標線、號誌題；模擬考：50 題、85 分及格（和正式筆試一樣）；
##   錯題複習：只考以前答錯的題目。
## 題庫由 tools/make_drivequiz.py 從公路局 PDF 轉出（依著作權法第 9 條，考試試題不受著作權保護）。

const PASS := 85

var bank := {"moto": [], "car": []}
var ver := {"moto": "", "car": ""}
var kind := "moto"
var mode := "sign"          # sign 標誌題、all 全部、exam 模擬考、wrong 錯題
var quiz: Array = []
var qi := -1
var right := 0
var answered := false
var street: Street3D
var _sign: Node3D
var _goal := 0.0            # 街景跑到這個距離就停車出題
var _state := ""            # drive／ask／feedback／done
var _fb_t := 0.0
var auto := false

var info: Label
var setup: VBoxContainer
var play: VBoxContainer
var stem: Label
var pic: TextureRect
var opts: Array = []
var fb: Label
var prog: Label
var _kind_btns := {}
var _mode_btns := {}


func _ready() -> void:
	title("駕照筆試", "交通部公路局題庫・台灣街景路上作答。看著答案或捏一下選擇")
	for k in ["moto", "car"]:
		var f := FileAccess.open("res://assets/drivequiz/%s.json" % k, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				bank[k] = d.questions
				ver[k] = d.version
	# 設定區
	setup = Ui.vbox(body, 14)
	info = Ui.label(setup, "", 26, Ui.TEAL, true)
	var h := Ui.hbox(setup, 10)
	Ui.label(h, "題庫", 26, Ui.MUTED)
	_kind_btns.moto = Ui.button(h, "機車", func(): _pick_kind("moto"), 28)
	_kind_btns.car = Ui.button(h, "汽車", func(): _pick_kind("car"), 28)
	var h2 := Ui.hbox(setup, 10)
	Ui.label(h2, "範圍", 26, Ui.MUTED)
	for it in [["sign", "標誌題 10 題"], ["all", "綜合 10 題"], ["exam", "模擬考 50 題"], ["wrong", "錯題複習"]]:
		var m: String = it[0]
		_mode_btns[m] = Ui.button(h2, it[1], func(): _pick_mode(m), 26)
	var h3 := Ui.hbox(setup, 10)
	Ui.button(h3, "▶ 上路開始", start, 32, Ui.OK)
	# 作答區
	play = Ui.vbox(body, 12)
	play.visible = false
	var top := Ui.hbox(play, 10)
	prog = Ui.label(top, "", 24, Ui.MUTED)
	Ui.spacer(top)
	Ui.button(top, "結束", stop, 24)
	var row := Ui.hbox(play, 18)
	pic = TextureRect.new()
	pic.custom_minimum_size = Vector2(260, 220)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	stem = Ui.label(row, "", 34, Ui.INK, true)
	for i in 3:
		var k := i + 1
		var b := Ui.button(play, "", func(): _answer(k), 30)
		b.custom_minimum_size = Vector2(0, 92)
		b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		opts.append(b)
	fb = Ui.label(play, "", 28, Ui.TEAL, true)
	kind = str(App.settings.get("drive_kind", "moto"))
	_pick_kind(kind)
	_pick_mode("sign")


func on_open() -> void:
	# 視窗移到左前下方，右前方留給道路和路標
	var p := panel()
	if p:
		p.global_position += -p.global_basis.x * 0.32 + Vector3.DOWN * 0.22
		p.rotate_object_local(Vector3.UP, deg_to_rad(14))
		p.rotate_object_local(Vector3.RIGHT, deg_to_rad(-10))


func _pick_kind(k: String) -> void:
	kind = k
	App.settings.drive_kind = k
	for kk in _kind_btns:
		_kind_btns[kk].modulate = Color(1, 1, 1) if kk == k else Color(1, 1, 1, 0.45)
	_info()


func _pick_mode(m: String) -> void:
	mode = m
	for mm in _mode_btns:
		_mode_btns[mm].modulate = Color(1, 1, 1) if mm == m else Color(1, 1, 1, 0.45)
	_info()


func _wrong_list() -> Array:
	return App.settings.get("drive_wrong_" + kind, [])


func _info() -> void:
	if info == null:
		return
	var n: int = bank[kind].size()
	var ns: int = bank[kind].filter(func(q): return q.img != "").size()
	info.text = "%s：共 %d 題（有圖 %d 題），錯題 %d 題。\n來源：交通部公路局 %s" % ["機車" if kind == "moto" else "汽車", n, ns, _wrong_list().size(), ver[kind]]


# ================= 出題 =================

func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	var pool: Array = bank[kind]
	match mode:
		"sign":
			pool = pool.filter(func(q): return q.img != "")
		"wrong":
			var w := _wrong_list()
			pool = pool.filter(func(q): return w.has(int(q.n)))
	if pool.is_empty():
		info.text = "沒有題目可以考（錯題複習要先有答錯的題目）。"
		return
	pool = pool.duplicate()
	pool.shuffle()
	quiz = pool.slice(0, mini(50 if mode == "exam" else 10, pool.size()))
	qi = -1
	right = 0
	setup.visible = false
	play.visible = true
	_build_street()
	_next()


func _build_street() -> void:
	_clear_street()
	street = Street3D.new()
	street.top_level = true
	App.main.add_child(street)
	App.main.env.immersive(true)
	var u = App.main.user
	street.mountain = 0.25 if kind == "moto" else 0.35
	street.build(u.head_pos(), u.head_yaw())
	street.setup_env(App.main.env)
	street.speed = 0.0


func _clear_street() -> void:
	if street and is_instance_valid(street):
		street.restore_env()
		street.queue_free()
		App.main.env.immersive(false)
	street = null
	_sign = null


func _next() -> void:
	qi += 1
	if qi >= quiz.size():
		_done()
		return
	var q: Dictionary = quiz[qi]
	answered = false
	_state = "drive"
	stem.text = "開車中……前方路口準備作答"
	pic.texture = null
	for b in opts:
		b.visible = false
	fb.text = ""
	prog.text = "第 %d／%d 題　答對 %d" % [qi + 1, quiz.size(), right]
	var drive := 14.0 if qi > 0 else 8.0
	_goal = street.travelled + drive
	if q.img != "":
		var tex = load("res://assets/drivequiz/img/" + q.img)
		_sign = street.plant_sign(tex, drive + 9.0)
	street.speed = 3.0


func _ask() -> void:
	_state = "ask"
	var q: Dictionary = quiz[qi]
	stem.text = q.q
	pic.texture = load("res://assets/drivequiz/img/" + q.img) if q.img != "" else null
	pic.visible = q.img != ""
	for i in 3:
		var b: Button = opts[i]
		b.visible = true
		b.text = "（%d）%s" % [i + 1, q.o[i]]
		b.modulate = Color.WHITE
		b.disabled = false
	Snd.play("chime", 0.6)
	if auto:
		_answer(int(q.a) if randf() < 0.85 else (int(q.a) % 3) + 1)


func _answer(k: int) -> void:
	if _state != "ask" or answered:
		return
	answered = true
	var q: Dictionary = quiz[qi]
	var ok := k == int(q.a)
	var w: Array = _wrong_list().duplicate()
	if ok:
		right += 1
		w.erase(int(q.n))
		fb.text = "答對了！"
		fb.add_theme_color_override("font_color", Ui.OK)
		Snd.play("success")
	else:
		if not w.has(int(q.n)):
			w.append(int(q.n))
		fb.text = "答錯了，正確答案是（%d）%s" % [int(q.a), q.o[int(q.a) - 1]]
		fb.add_theme_color_override("font_color", Ui.BAD)
		Snd.play("fail")
	App.settings["drive_wrong_" + kind] = w
	for i in 3:
		var b: Button = opts[i]
		b.disabled = true
		if i + 1 == int(q.a):
			b.modulate = Color(0.6, 1.0, 0.65)
		elif i + 1 == k:
			b.modulate = Color(1.0, 0.55, 0.55)
		else:
			b.modulate = Color(1, 1, 1, 0.4)
	prog.text = "第 %d／%d 題　答對 %d" % [qi + 1, quiz.size(), right]
	_state = "feedback"
	_fb_t = 1.4 if ok else 3.2
	if auto:
		_fb_t = 0.2


func _done() -> void:
	_state = "done"
	street.speed = 0.0
	var pct := int(round(100.0 * right / maxf(quiz.size(), 1)))
	var name := "駕照筆試（%s・%s）" % ["機車" if kind == "moto" else "汽車", {"sign": "標誌題", "all": "綜合", "exam": "模擬考", "wrong": "錯題複習"}[mode]]
	App.record("practice", name, right, quiz.size())
	stem.text = "完成！答對 %d／%d 題，%d 分。" % [right, quiz.size(), pct]
	if mode == "exam":
		stem.text += "\n" + ("恭喜及格！（85 分及格）" if pct >= PASS else "還差一點，85 分及格，再練習一下！")
	pic.texture = null
	for b in opts:
		b.visible = false
	fb.text = "錯題已記下，可以選「錯題複習」再練。"
	fb.add_theme_color_override("font_color", Ui.TEAL)
	Snd.play("success" if pct >= PASS else "chime")


func stop() -> void:
	_state = ""
	_clear_street()
	setup.visible = true
	play.visible = false
	_info()


func _process(dt: float) -> void:
	if street == null:
		return
	match _state:
		"drive":
			var left := _goal - street.travelled
			street.speed = clampf(left * 0.9, 0.6, 3.0)
			if left <= 0.05:
				street.speed = 0.0
				_ask()
		"feedback":
			_fb_t -= dt
			if _fb_t <= 0:
				_next()


## 測試：自動作答（約 85% 答對）N 題，回報結果
func demo_run(n := 5) -> String:
	auto = true
	mode = "sign"
	start()
	quiz = quiz.slice(0, n)
	var t0 := Time.get_ticks_msec()
	while _state != "done" and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	auto = false
	return "答對 %d／%d，走了 %.0f 公尺" % [right, quiz.size(), street.travelled if street else -1.0]


## 測試：停在第一題作答畫面（截圖用）
func demo_ask() -> String:
	mode = "sign"
	start()
	var t0 := Time.get_ticks_msec()
	while _state != "ask" and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	return "第 %d 題：%s" % [quiz[qi].n, quiz[qi].q]


func on_close() -> void:
	stop()


## 測試：只看山路街景（截圖用）
func demo_hill(secs := 14.0) -> String:
	_build_street()
	street.mountain = 1.0
	street._block = 0
	street.speed = 15.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
	street.speed = 0.0
	return "山路 %.0f 公尺，彎度 %.3f" % [street.travelled, street.curvature_at(street.travelled)]
