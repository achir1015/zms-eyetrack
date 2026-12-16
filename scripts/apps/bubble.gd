extends AppPage
## 注視泡泡：泡泡在畫面上隨機冒出，看著它（泡泡會發亮）再捏一下＝戳破。
## 「看久就破」模式（手不方便的人）：看著 0.8 秒自動破。60 秒內戳越多分數越高。

var canvas: Control
var info: Label
var bar: HBoxContainer
var bubbles: Array = []        # {p, r, v, life, gaze}
var running := false
var left := 60.0
var score := 0
var missed := 0
var spawn_t := 0.0
var dwell_mode := false
var _pops: Array = []          # 破掉的動畫 {p, t}


func _ready() -> void:
	title("注視泡泡", "看著泡泡，再捏一下手指（電腦按左鍵）把它戳破！")
	canvas = _Canvas.new()
	canvas.app = self
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.gui_input.connect(_on_input)
	body.add_child(canvas)
	var h := Ui.hbox(body, 14)
	info = Ui.label(h, "", 28)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar = Ui.hbox(h, 12)
	Ui.toggle(bar, "看久就破", dwell_mode, func(on): dwell_mode = on, 24)
	Ui.button(bar, "開始（60 秒）", start, 28, Ui.BLUE)
	_info()


func _info() -> void:
	info.text = "剩 %d 秒　戳破 %d　飛走 %d" % [ceil(left), score, missed] if running else ("上一場：戳破 %d 顆" % score if score > 0 else "準備好就按「開始」")


func start() -> void:
	running = true
	left = 60.0
	score = 0
	missed = 0
	bubbles.clear()
	Snd.play("chime")


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and running:
		var g := gaze_in(canvas)
		for b in bubbles:
			if g.distance_to(b.p) < b.r + 18:
				_pop(b)
				return


func _pop(b: Dictionary) -> void:
	bubbles.erase(b)
	_pops.append({"p": b.p, "t": 0.0, "r": b.r})
	score += 1
	Snd.play("pop", 0.7)


func _process(dt: float) -> void:
	for p in _pops.duplicate():
		p.t += dt
		if p.t > 0.35:
			_pops.erase(p)
	if not running:
		canvas.queue_redraw()
		return
	left -= dt
	spawn_t -= dt
	if spawn_t <= 0.0 and bubbles.size() < 6:
		spawn_t = randf_range(0.5, 1.1)
		var r := randf_range(40, 80)
		bubbles.append({"p": Vector2(randf_range(r, canvas.size.x - r), canvas.size.y + r), "r": r,
			"v": Vector2(randf_range(-30, 30), -randf_range(70, 150)), "gaze": 0.0, "ph": randf() * TAU})
	var g := gaze_in(canvas)
	for b in bubbles.duplicate():
		b.p += b.v * dt
		b.p.x += sin(Time.get_ticks_msec() / 400.0 + b.ph) * 20.0 * dt
		var on: bool = g.distance_to(b.p) < b.r + 18
		b.gaze = b.gaze + dt if on else 0.0
		if dwell_mode and b.gaze > 0.8:
			_pop(b)
		elif b.p.y < -b.r:
			bubbles.erase(b)
			missed += 1
	if left <= 0.0:
		running = false
		bubbles.clear()
		App.record("practice", "注視泡泡（60 秒）", score, maxi(score + missed, 1))
		Snd.play("success")
	_info()
	canvas.queue_redraw()


class _Canvas:
	extends Control
	var app

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.1, 0.2, 0.35))
		var g: Vector2 = app.gaze_in(self)
		for b in app.bubbles:
			var on: bool = g.distance_to(b.p) < b.r + 18
			var c := Color(0.6, 0.85, 1.0, 0.35 if not on else 0.6)
			draw_circle(b.p, b.r, c)
			draw_arc(b.p, b.r, 0, TAU, 48, Color(1, 1, 1, 0.9 if on else 0.6), 4 if on else 2)
			draw_arc(b.p - Vector2(b.r, b.r) * 0.3, b.r * 0.35, PI, PI * 1.6, 16, Color(1, 1, 1, 0.8), 4)
			if app.dwell_mode and b.gaze > 0:
				draw_arc(b.p, b.r + 10, -PI / 2, -PI / 2 + TAU * clampf(b.gaze / 0.8, 0, 1), 40, Ui.TEAL, 6)
		for p in app._pops:
			var k: float = p.t / 0.35
			for i in 8:
				var a := i * TAU / 8
				draw_circle(p.p + Vector2(cos(a), sin(a)) * p.r * (0.8 + k), 6 * (1 - k), Color(1, 1, 1, 1 - k))
