extends AppPage
## 注視熱點：選一張範例圖片（虛擬測試用範例），自由觀看 12 秒，記錄視線停留位置 → 畫出熱點圖與注視路徑。
## 凝視（停留 ≥ 0.1 秒、範圍 ≤ 2%）用 I-DT 方法計算。紀錄存本機並上傳伺服器（管理網頁可看）。

const SCENES := [["客廳照片", "heat_room"], ["海報設計", "heat_poster"], ["網頁畫面", "heat_web"]]
const DUR := 12.0

var img: TextureRect
var over: Control
var info: Label
var scene := 0
var state := "idle"           # idle／count／rec／done
var t := 0.0
var pts: Array = []           # [x, y, t]（0～1）
var heat_tex: ImageTexture
var fix_list: Array = []
var _replay := -1.0
var _bar: HBoxContainer


func _ready() -> void:
	title("注視熱點", "選一張圖片，按「開始錄製」後自由觀看 12 秒，看完會畫出你眼睛停留最多的地方。")
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(stack)
	img = TextureRect.new()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(img)
	over = _Over.new()
	over.app = self
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(over)
	info = Ui.label(body, "", 26, Ui.MUTED, true)
	_bar = Ui.hbox(body, 12)
	for i in SCENES.size():
		Ui.button(_bar, SCENES[i][0], _pick.bind(i), 26)
	Ui.spacer(_bar)
	Ui.button(_bar, "開始錄製（12 秒）", start, 28, Ui.BAD)
	Ui.button(_bar, "播放路徑", func(): _replay = 0.0, 26)
	_pick(0)


func _pick(i: int) -> void:
	scene = i
	img.texture = load("res://assets/samples/%s.png" % SCENES[i][1])
	state = "idle"
	heat_tex = null
	pts.clear()
	info.text = "圖片：%s。眼睛：%s" % [SCENES[i][0], Eye.source_text()]


## 圖片實際顯示的範圍（保持比例置中）
func img_rect() -> Rect2:
	var s := img.size
	var ts := img.texture.get_size() if img.texture else Vector2(16, 10)
	var k := minf(s.x / ts.x, s.y / ts.y)
	var sz := ts * k
	return Rect2((s - sz) / 2, sz)


func start() -> void:
	state = "count"
	t = 3.0
	pts.clear()
	heat_tex = null
	Snd.play("chime")


func _process(dt: float) -> void:
	if state == "count":
		t -= dt
		info.text = "%d 秒後開始，請自由觀看圖片…" % ceil(t)
		if t <= 0.0:
			state = "rec"
			t = 0.0
	elif state == "rec":
		t += dt
		var g := gaze_in(img)
		var r := img_rect()
		if g.x >= 0 and r.has_point(g):
			var n := (g - r.position) / r.size
			if pts.is_empty() or t - float(pts[-1][2]) >= 1.0 / 30.0:
				pts.append([snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(t, 0.01)])
		info.text = "錄製中… %.1f／%d 秒（%d 點）" % [t, DUR, pts.size()]
		if t >= DUR:
			_finish()
	if _replay >= 0.0:
		_replay += dt * 2.0
		if _replay > DUR:
			_replay = -1.0
	over.queue_redraw()


func _finish() -> void:
	state = "done"
	fix_list = _fixations(pts)
	_make_heat()
	App.add_gaze(SCENES[scene][0], DUR, fix_list.size(), pts, Eye.source)
	App.record("heat", "注視熱點：%s" % SCENES[scene][0], fix_list.size(), fix_list.size())
	Snd.play("success")
	var longest := 0.0
	for f in fix_list:
		longest = maxf(longest, float(f.d))
	info.text = "完成！%d 個注視點、凝視 %d 次、最久一次 %.2f 秒。紅色＝看最久，藍色＝看一下。%s" % [
		pts.size(), fix_list.size(), longest, "（已上傳伺服器）" if Net.is_online() and App.server_user() else "（存在本機）"]


## I-DT 凝視偵測：視窗內點的離散度 ≤ 0.02 且持續 ≥ 0.1 秒
static func _fixations(p: Array) -> Array:
	var out := []
	var i := 0
	while i < p.size():
		var j := i
		while j < p.size() and float(p[j][2]) - float(p[i][2]) < 0.1:
			j += 1
		if j >= p.size():
			break
		if _disp(p, i, j) <= 0.02:
			while j + 1 < p.size() and _disp(p, i, j + 1) <= 0.02:
				j += 1
			var cx := 0.0
			var cy := 0.0
			for k in range(i, j + 1):
				cx += float(p[k][0])
				cy += float(p[k][1])
			var n := j - i + 1
			out.append({"x": cx / n, "y": cy / n, "d": float(p[j][2]) - float(p[i][2])})
			i = j + 1
		else:
			i += 1
	return out


static func _disp(p: Array, a: int, b: int) -> float:
	var mnx := 9.0
	var mxx := -9.0
	var mny := 9.0
	var mxy := -9.0
	for k in range(a, b + 1):
		mnx = minf(mnx, float(p[k][0]))
		mxx = maxf(mxx, float(p[k][0]))
		mny = minf(mny, float(p[k][1]))
		mxy = maxf(mxy, float(p[k][1]))
	return (mxx - mnx) + (mxy - mny)


func _make_heat() -> void:
	var w := 160
	var h := 100
	var acc := PackedFloat32Array()
	acc.resize(w * h)
	var rad := 7
	for p in pts:
		var cx := int(float(p[0]) * w)
		var cy := int(float(p[1]) * h)
		for y in range(maxi(0, cy - rad), mini(h, cy + rad + 1)):
			for x in range(maxi(0, cx - rad), mini(w, cx + rad + 1)):
				var d2 := float((x - cx) * (x - cx) + (y - cy) * (y - cy))
				acc[y * w + x] += exp(-d2 / (rad * rad * 0.35))
	var mx := 0.001
	for v in acc:
		mx = maxf(mx, v)
	var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var v := acc[y * w + x] / mx
			if v < 0.05:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				var c := Color.from_hsv((1.0 - v) * 0.66, 1.0, 1.0)
				c.a = clampf(0.25 + v * 0.6, 0, 0.85)
				im.set_pixel(x, y, c)
	heat_tex = ImageTexture.create_from_image(im)


## 測試：用模擬資料（虛擬眼動）填一段熱點
func demo_fill() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	pts.clear()
	var hot := [Vector2(0.3, 0.45), Vector2(0.7, 0.35), Vector2(0.5, 0.75)]
	var tt := 0.0
	while tt < DUR:
		var c: Vector2 = hot[rng.randi() % 3] + Vector2(rng.randfn(0, 0.04), rng.randfn(0, 0.04))
		for k in rng.randi_range(6, 20):
			pts.append([clampf(c.x + rng.randfn(0, 0.006), 0, 1), clampf(c.y + rng.randfn(0, 0.006), 0, 1), tt])
			tt += 1.0 / 30.0
	_finish()
	return info.text


class _Over:
	extends Control
	var app

	func _draw() -> void:
		var r: Rect2 = app.img_rect()
		if app.heat_tex:
			draw_texture_rect(app.heat_tex, r, false)
		if app.state == "done" or app._replay >= 0.0:
			var last := Vector2(-1, -1)
			var lim: float = app._replay if app._replay >= 0.0 else 999.0
			for p in app.pts:
				if float(p[2]) > lim:
					break
				var q := r.position + Vector2(p[0], p[1]) * r.size
				if last.x >= 0:
					draw_line(last, q, Color(1, 1, 1, 0.5), 2)
				last = q
			if app._replay >= 0.0 and last.x >= 0:
				draw_circle(last, 16, Color(1, 1, 0.3, 0.9))
			var i := 1
			for f in app.fix_list:
				var q := r.position + Vector2(f.x, f.y) * r.size
				draw_circle(q, 8 + float(f.d) * 30, Color(1, 1, 1, 0.25))
				draw_string(get_theme_default_font(), q + Vector2(-8, 8), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
				i += 1
		if app.state == "count":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
			draw_string(get_theme_default_font(), size / 2 - Vector2(30, -40), str(ceili(app.t)), HORIZONTAL_ALIGNMENT_LEFT, -1, 120, Color.WHITE)
		if app.state == "rec":
			draw_circle(Vector2(30, 30), 14, Color(1, 0.2, 0.2, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)))
