extends AppPage
## 範例相簿（虛擬測試用範例：8 張程式產生的風景圖）。
## 看著左右兩側的箭頭區 1 秒就會自動換張（不用捏）；也可以捏一下按鈕或縮圖。

var list: Array = []
var idx := 0
var view: TextureRect
var cap: Label
var thumbs: HBoxContainer
var edge: Control
var _edge_t := 0.0
var _edge_side := 0


func _ready() -> void:
	var f := FileAccess.open("res://assets/samples/photos.json", FileAccess.READ)
	if f:
		list = JSON.parse_string(f.get_as_text())
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(stack)
	view = TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(view)
	edge = _Edge.new()
	edge.app = self
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(edge)
	var h := Ui.hbox(body, 12)
	Ui.button(h, "‹ 上一張", func(): show_idx(idx - 1), 28)
	cap = Ui.label(h, "", 30)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ui.button(h, "下一張 ›", func(): show_idx(idx + 1), 28)
	thumbs = Ui.hbox(body, 10)
	thumbs.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in list.size():
		var b := Button.new()
		b.icon = load("res://assets/samples/" + list[i].file)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(140, 88)
		b.pressed.connect(show_idx.bind(i))
		thumbs.add_child(b)
	show_idx(0)


func show_idx(i: int) -> void:
	if list.is_empty():
		return
	idx = wrapi(i, 0, list.size())
	view.texture = load("res://assets/samples/" + list[idx].file)
	cap.text = "%s（%d／%d）" % [list[idx].title, idx + 1, list.size()]


func _process(dt: float) -> void:
	var g := gaze_in(view)
	var side := 0
	if g.x >= 0 and g.y >= 0 and g.y <= view.size.y:
		if g.x < view.size.x * 0.1:
			side = -1
		elif g.x > view.size.x * 0.9:
			side = 1
	if side != _edge_side:
		_edge_side = side
		_edge_t = 0.0
	if side != 0:
		_edge_t += dt
		if _edge_t >= 1.0:
			_edge_t = -0.5
			show_idx(idx + side)
			Snd.play("click", 0.4)
	edge.queue_redraw()


class _Edge:
	extends Control
	var app

	func _draw() -> void:
		for s in [-1, 1]:
			var on: bool = app._edge_side == s
			var x := 0.0 if s < 0 else size.x * 0.9
			draw_rect(Rect2(x, 0, size.x * 0.1, size.y), Color(1, 1, 1, 0.12 if on else 0.03))
			var c := Vector2(x + size.x * 0.05, size.y / 2)
			draw_string(get_theme_default_font(), c - Vector2(14, -20), "‹" if s < 0 else "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 70, Color(1, 1, 1, 0.8 if on else 0.35))
			if on and app._edge_t > 0:
				draw_arc(c, 46, -PI / 2, -PI / 2 + TAU * clampf(app._edge_t, 0, 1), 40, Ui.TEAL, 6)
