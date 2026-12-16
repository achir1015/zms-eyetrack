extends AppPage
## 注視追蹤（平滑追視）：小球沿著 8 字形路線移動，眼睛一直跟著它。
## 視線落在小球附近的時間比例＝追視分數；可選速度。測驗眼球平滑追視能力，也是很好的眼睛運動。

var canvas: Control
var info: Label
var running := false
var t := 0.0
var dur := 30.0
var on_time := 0.0
var speed := 1.0
var trail: Array = []
var _sp_lbl: Label


func _ready() -> void:
	title("注視追蹤", "眼睛跟著移動的小球，越貼近分數越高。頭不要動喔！")
	canvas = _Canvas.new()
	canvas.app = self
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(canvas)
	var h := Ui.hbox(body, 14)
	info = Ui.label(h, "準備好就按「開始」", 28)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.button(h, "慢", func(): _speed(0.6), 26)
	Ui.button(h, "中", func(): _speed(1.0), 26)
	Ui.button(h, "快", func(): _speed(1.6), 26)
	_sp_lbl = Ui.label(h, "速度：中", 24, Ui.MUTED)
	Ui.button(h, "開始（30 秒）", start, 28, Ui.BLUE)


func _speed(v: float) -> void:
	speed = v
	_sp_lbl.text = "速度：" + {0.6: "慢", 1.0: "中", 1.6: "快"}[v]


func start() -> void:
	running = true
	t = 0.0
	on_time = 0.0
	trail.clear()
	Snd.play("chime")


func ball() -> Vector2:
	var s := canvas.size
	var k := t * 0.55 * speed
	return s / 2 + Vector2(sin(k) * s.x * 0.4, sin(k * 2.0) * s.y * 0.33)


func _process(dt: float) -> void:
	if running:
		t += dt
		var g := gaze_in(canvas)
		var near := g.x >= 0 and g.distance_to(ball()) < 70
		if near:
			on_time += dt
		trail.append([g, near])
		if trail.size() > 40:
			trail.pop_front()
		info.text = "剩 %d 秒　追視 %d%%" % [ceil(dur - t), int(on_time * 100.0 / maxf(t, 0.01))]
		if t >= dur:
			running = false
			var pct := int(on_time * 100.0 / dur)
			App.record("practice", "注視追蹤（30 秒，速度 %s）" % _sp_lbl.text.substr(3), pct, 100)
			Snd.play("success")
			info.text = "完成！追視分數 %d%%　%s" % [pct, "太厲害了！" if pct >= 80 else ("不錯喔！" if pct >= 55 else "多練習幾次會更好")]
	canvas.queue_redraw()


class _Canvas:
	extends Control
	var app

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.15, 0.4))
		var pts := PackedVector2Array()
		var save: float = app.t
		for i in 120:
			app.t = i / 120.0 * TAU / (0.55 * app.speed)
			pts.append(app.ball())
		app.t = save
		draw_polyline(pts, Color(1, 1, 1, 0.08), 3, true)
		for i in app.trail.size():
			var tr: Array = app.trail[i]
			if tr[0].x >= 0:
				draw_circle(tr[0], 5, (Ui.OK if tr[1] else Ui.BAD) * Color(1, 1, 1, float(i) / app.trail.size()))
		var b: Vector2 = app.ball()
		draw_circle(b, 70, Color(1, 1, 1, 0.06))
		draw_circle(b, 26, Color(1.0, 0.8, 0.3))
		draw_circle(b, 10, Color(1, 1, 1))
