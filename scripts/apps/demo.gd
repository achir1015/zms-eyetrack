extends AppPage
## 控制元件示範：空間介面常見的元件，全部用「看＋捏」操作。
##   上方主題分頁（深色／復古／科幻）、左邊兩個環形量表（跟著滑桿）、中間 7 個開關、右邊「拖曳我」方塊（拖曳移動、拉角落縮放）、下方兩條滑桿。

const THEMES := {"dark": ["深色主題", Color(0.15, 0.16, 0.18, 0.9), Color(0.28, 0.86, 0.8), Color(0.95, 0.85, 0.3)],
	"retro": ["復古主題", Color(0.3, 0.2, 0.14, 0.92), Color(0.98, 0.6, 0.3), Color(0.9, 0.84, 0.6)],
	"scifi": ["科幻主題", Color(0.03, 0.08, 0.16, 0.92), Color(0.3, 0.7, 1.0), Color(0.75, 0.4, 1.0)]}

var gauges: Control
var s1: HSlider
var s2: HSlider
var drag_box: Control
var tabs := {}
var toggles: Array = []
var used := {}


func _ready() -> void:
	var top := Ui.hbox(body, 12)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in THEMES:
		tabs[k] = Ui.button(top, THEMES[k][0], _theme.bind(k), 26)
	var mid := Ui.hbox(body, 26)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauges = _Gauges.new()
	gauges.app = self
	gauges.custom_minimum_size = Vector2(300, 0)
	gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(gauges)
	var tv := Ui.vbox(mid, 4)
	tv.custom_minimum_size = Vector2(420, 0)
	for i in 7:
		var c := Ui.toggle(tv, "開關 %d" % (i + 1), i in [2, 3, 5], func(on): used["toggle"] = true; Snd.play("click", 0.4), 28)
		toggles.append(c)
	var dv := Ui.vbox(mid, 6)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(dv, "拖曳我（捏住移動；拉右下角縮放）", 22, Ui.MUTED)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	dv.add_child(area)
	drag_box = _DragBox.new()
	drag_box.app = self
	drag_box.position = Vector2(60, 60)
	drag_box.size = Vector2(240, 180)
	area.add_child(drag_box)
	s1 = _slider("滑桿 A")
	s2 = _slider("滑桿 B")
	s1.value = 49
	s2.value = 70
	_theme(str(App.settings.theme))


func _slider(name_: String) -> HSlider:
	var h := Ui.hbox(body, 16)
	Ui.label(h, name_, 26).custom_minimum_size = Vector2(140, 0)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 50)
	h.add_child(s)
	var l := Ui.label(h, "", 26)
	l.custom_minimum_size = Vector2(90, 0)
	s.value_changed.connect(func(v):
		l.text = "%d%%" % v
		used["slider"] = true
		gauges.queue_redraw())
	return s


func _theme(k: String) -> void:
	App.settings.theme = k
	App.save()
	used["theme"] = true
	var th: Array = THEMES[k]
	add_theme_stylebox_override("panel", Ui.page_style(34, th[1]))
	for t in tabs:
		(tabs[t] as Button).modulate = Color(1, 1, 1) if t == k else Color(1, 1, 1, 0.5)
	if gauges:
		gauges.queue_redraw()
	if drag_box:
		drag_box.queue_redraw()


func colors() -> Array:
	var th: Array = THEMES[str(App.settings.theme)]
	return [th[2], th[3]]


func on_close() -> void:
	if used.size() >= 2:
		App.record("demo", "控制元件示範操作（%s）" % "、".join(used.keys().map(func(k): return {"toggle": "開關", "slider": "滑桿", "theme": "主題", "drag": "拖曳", "resize": "縮放"}[k])), used.size(), 5)


class _Gauges:
	extends Control
	var app

	func _draw() -> void:
		var c: Array = app.colors()
		var vals := [app.s1.value if app.s1 else 0.0, app.s2.value if app.s2 else 0.0]
		for i in 2:
			var ctr := Vector2(size.x / 2, size.y * (0.27 + i * 0.46))
			var r := minf(size.x, size.y * 0.45) * 0.36
			draw_arc(ctr, r, PI * 0.75, PI * 2.25, 64, Color(1, 1, 1, 0.12), 26, true)
			draw_arc(ctr, r, PI * 0.75, PI * 0.75 + PI * 1.5 * vals[i] / 100.0, 64, c[i], 26, true)
			var f := get_theme_default_font()
			var s := "%d%%" % vals[i]
			draw_string(f, ctr + Vector2(-f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 2, 14), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)


class _DragBox:
	extends Control
	var app
	var _mode := ""
	var _start := Vector2.ZERO
	var _orig := Rect2()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_mode = "resize" if e.position.x > size.x - 50 and e.position.y > size.y - 50 else "move"
				_start = (get_parent() as Control).get_local_mouse_position()
				_orig = Rect2(position, size)
				app.used["resize" if _mode == "resize" else "drag"] = true
			else:
				_mode = ""
			queue_redraw()
		elif e is InputEventMouseMotion and _mode != "":
			var d: Vector2 = (get_parent() as Control).get_local_mouse_position() - _start
			var pa: Vector2 = (get_parent() as Control).size
			if _mode == "move":
				position = (_orig.position + d).clamp(Vector2.ZERO, pa - size)
			else:
				size = (_orig.size + d).clamp(Vector2(140, 100), pa - position)
			queue_redraw()

	func _draw() -> void:
		var c: Array = app.colors()
		var sb := Ui.card(Color(1, 1, 1, 0.16 if _mode == "" else 0.28), 22, 0)
		sb.border_width_left = 3
		sb.border_width_top = 3
		sb.border_width_right = 3
		sb.border_width_bottom = 3
		sb.border_color = c[0]
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var f := get_theme_default_font()
		draw_string(f, Vector2(20, size.y / 2 + 12), "拖曳我" if _mode != "resize" else "%d × %d" % [size.x, size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
		for k in 3:
			draw_line(Vector2(size.x - 14 - k * 10, size.y - 6), Vector2(size.x - 6, size.y - 14 - k * 10), c[0], 3)
