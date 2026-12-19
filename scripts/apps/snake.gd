extends AppPage
## 眼控貪吃蛇（VR 立體版）：蛇在你周圍半徑 1.8 公尺的球面空間游動，眼睛看哪裡，蛇頭就轉向哪裡。
## 吃到發光的果子會變長加分。
##   放鬆模式（預設）：撞到自己只會變短，不會結束，適合長輩與手眼不便的人慢慢玩。
##   挑戰模式：撞到自己就結束，看能吃幾顆。
## 這個小視窗只放控制按鈕（放在下方），遊戲本身在 VR 空間裡。

const R := 1.8              # 遊戲球面半徑（公尺）
const SEG := 0.075          # 身體一節的間距
const MAX_SEG := 220
const TURN := 2.6           # 每秒最多轉幾弧度（太快會暈）

var arena: Node3D
var body_mm: MultiMeshInstance3D
var head: Node3D
var food: MeshInstance3D
var aim: MeshInstance3D
var center := Vector3.ZERO
var base_yaw := 0.0
var head_pos := Vector3.ZERO
var head_dir := Vector3.FORWARD
var path: Array = []        # 蛇頭走過的位置（新的在前），每 SEG/2 一點
var length := 6
var food_pos := Vector3.ZERO
var running := false
var over := false
var score := 0
var best := 0
var speed := 0.42
var relax := true
var auto := false           # 測試／示範：自動看向果子
var play_t := 0.0
var info: Label
var _sp_lbl: Label
var _mode_btn: Button


func _ready() -> void:
	title("眼控貪吃蛇", "眼睛看哪裡，蛇就往哪裡游。吃發光的果子會變長！")
	info = Ui.label(body, "", 30, Ui.TEAL, true)
	var h := Ui.hbox(body, 10)
	Ui.button(h, "慢", func(): _speed(0.3, "慢"), 26)
	Ui.button(h, "中", func(): _speed(0.42, "中"), 26)
	Ui.button(h, "快", func(): _speed(0.6, "快"), 26)
	_sp_lbl = Ui.label(h, "速度：中", 24, Ui.MUTED)
	Ui.spacer(h)
	_mode_btn = Ui.button(h, "放鬆模式", _toggle_mode, 26)
	var h2 := Ui.hbox(body, 10)
	Ui.button(h2, "▶ 開始遊戲", start, 30, Ui.OK)
	Ui.button(h2, "⏸ 暫停／繼續", func(): if not over: running = not running; _info(), 28)
	Ui.button(h2, "結束", stop, 28)
	best = int(App.settings.get("snake_best", 0))
	_info()


func on_open() -> void:
	# 控制視窗移到下方、往上斜，讓前方空間留給遊戲
	var p := panel()
	if p:
		p.global_position += Vector3.DOWN * 0.62
		App.main.face_head(p)


func _speed(v: float, n: String) -> void:
	speed = v
	_sp_lbl.text = "速度：" + n


func _toggle_mode() -> void:
	relax = not relax
	_mode_btn.text = "放鬆模式" if relax else "挑戰模式"
	_info()


func _info() -> void:
	var m := "放鬆模式（撞到自己只會變短）" if relax else "挑戰模式（撞到自己就結束）"
	if over:
		info.text = "遊戲結束！吃了 %d 顆，最高紀錄 %d 顆。再按「開始遊戲」重來。" % [score, best]
	elif running:
		info.text = "吃了 %d 顆　身長 %d 節　%s" % [score, length, m]
	elif arena:
		info.text = "暫停中。吃了 %d 顆" % score
	else:
		info.text = "%s　最高紀錄 %d 顆。按「開始遊戲」，蛇會出現在你前方。" % [m, best]


# ================= 3D 場景 =================

func _build() -> void:
	_clear()
	var u = App.main.user
	center = u.head_pos()
	center.y = maxf(center.y, 1.25)        # 坐得很低時球面最下緣（眼睛下方 0.9 公尺）不碰到地板
	base_yaw = u.head_yaw()
	arena = Node3D.new()
	arena.top_level = true
	App.main.add_child(arena)
	# 球面導引線：淡淡的經緯環，讓人感覺得到遊戲空間
	var guide := Kit.emit(Color(0.4, 0.85, 1.0, 0.12), 0.6)
	guide.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(-2, 3):
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var rr := R * cos(deg_to_rad(i * 15.0))
		tm.inner_radius = rr - 0.004
		tm.outer_radius = rr + 0.004
		tm.rings = 96
		ring.mesh = tm
		ring.material_override = guide
		ring.position = center + Vector3.UP * R * sin(deg_to_rad(i * 15.0))
		arena.add_child(ring)
	# 身體：MultiMesh（Quest 上一次畫完，比較省電）
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MAX_SEG
	mm.visible_instance_count = 0
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	sm.radial_segments = 16
	sm.rings = 8
	mm.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.roughness = 0.35
	bm.emission_enabled = true
	bm.emission = Color(0.1, 0.3, 0.2)
	sm.material = bm
	body_mm = MultiMeshInstance3D.new()
	body_mm.multimesh = mm
	arena.add_child(body_mm)
	# 頭：大一點的球＋兩顆眼睛
	head = Node3D.new()
	arena.add_child(head)
	Kit.sphere(head, 0.062, Vector3.ZERO, Kit.col(Color(0.2, 0.75, 0.45), 0.3))
	for s in [-1, 1]:
		Kit.sphere(head, 0.02, Vector3(0.03 * s, 0.025, -0.04), Kit.col(Color.WHITE, 0.2))
		Kit.sphere(head, 0.01, Vector3(0.03 * s, 0.027, -0.056), Kit.col(Color(0.05, 0.05, 0.05), 0.2))
	# 果子
	food = Kit.sphere(arena, 0.05, Vector3.ZERO, Kit.emit(Color(1.0, 0.45, 0.25), 2.5))
	var halo := Kit.sphere(food, 0.085, Vector3.ZERO, Kit.emit(Color(1.0, 0.6, 0.3, 0.25), 1.0))
	(halo.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# 視線落點（蛇要去的地方）
	aim = MeshInstance3D.new()
	var am := TorusMesh.new()
	am.inner_radius = 0.035
	am.outer_radius = 0.045
	aim.mesh = am
	aim.material_override = Kit.emit(Color(1, 1, 1, 0.6), 1.0)
	(aim.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	arena.add_child(aim)


func _clear() -> void:
	if arena and is_instance_valid(arena):
		arena.queue_free()
	arena = null


func _on_shell(p: Vector3) -> Vector3:
	return center + (p - center).normalized() * R


## 依「相對開始時的頭部方向」的水平角、仰角，取得球面上的點
func _shell_point(yaw_deg: float, pitch_deg: float) -> Vector3:
	var y := base_yaw + deg_to_rad(yaw_deg)
	var p := deg_to_rad(pitch_deg)
	return center + Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p)) * R


func _new_food() -> void:
	for i in 30:
		food_pos = _shell_point(randf_range(-55, 55), randf_range(-22, 30))
		if food_pos.distance_to(head_pos) > 0.6:
			break
	food.global_position = food_pos


func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	_build()
	score = 0
	length = 6
	over = false
	running = true
	play_t = 0.0
	head_pos = _shell_point(0, -8)
	head_dir = (_shell_point(10, -8) - head_pos).normalized()
	path = [head_pos]
	_new_food()
	Snd.play("chime")
	_info()


func stop() -> void:
	if arena and (running or over) and score > 0 and not over:
		_record()
	running = false
	over = false
	_clear()
	_info()


func _record() -> void:
	best = maxi(best, score)
	App.settings.snake_best = best
	App.record("game", "眼控貪吃蛇（%s，%s）" % ["放鬆" if relax else "挑戰", _sp_lbl.text.substr(3)], score, maxi(score, 1))


func _game_over() -> void:
	running = false
	over = true
	_record()
	Snd.play("fail")
	_info()


# ================= 每格更新 =================

func _process(dt: float) -> void:
	if arena == null:
		return
	var tp: Vector3
	if auto:
		tp = food_pos
	else:
		tp = _on_shell(Eye.origin + Eye.dir * R)
	aim.global_position = tp
	if not tp.is_equal_approx(center):
		aim.look_at(center, Vector3.UP)
	aim.rotate_object_local(Vector3.RIGHT, PI / 2)
	food.scale = Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() / 180.0))
	if not running:
		return
	play_t += dt
	# 轉向：朝視線落點，但每秒最多轉 TURN 弧度
	var radial := (head_pos - center).normalized()
	var want := tp - head_pos
	want -= radial * want.dot(radial)
	if want.length() > 0.04:
		want = want.normalized()
		var ang := head_dir.angle_to(want)
		if ang > 0.001:
			head_dir = head_dir.slerp(want, minf(1.0, TURN * dt / ang))
	head_dir -= radial * head_dir.dot(radial)
	head_dir = head_dir.normalized()
	head_pos = _on_shell(head_pos + head_dir * speed * dt)
	if head_pos.distance_to(path[0]) >= SEG * 0.5:
		path.push_front(head_pos)
		if path.size() > MAX_SEG * 2 + 4:
			path.resize(MAX_SEG * 2 + 4)
	# 把蛇留在前方視野內（左右 ±75°、上下 -35°～+45°），碰到邊界就被輕輕推回來
	var rel := head_pos - center
	var yaw := rad_to_deg(wrapf(atan2(-rel.x, -rel.z) - base_yaw, -PI, PI))
	var pit := rad_to_deg(asin(clampf(rel.y / R, -1, 1)))
	if absf(yaw) > 75 or pit < -35 or pit > 45:
		var back := (_shell_point(clampf(yaw, -70, 70), clampf(pit, -30, 40)) - head_pos)
		if back.length() > 0.001:
			head_dir = head_dir.slerp(back.normalized(), minf(1.0, 5.0 * dt))
	# 畫身體
	var mm := body_mm.multimesh
	var n := mini(length, (path.size() + 1) / 2)
	mm.visible_instance_count = n
	for i in n:
		var p: Vector3 = path[mini(i * 2, path.size() - 1)]
		var k := float(i) / maxf(length, 1)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * lerpf(1.0, 0.55, k)), p))
		mm.set_instance_color(i, Color(0.25, 0.8, 0.45).lerp(Color(0.15, 0.5, 0.75), k) if i % 2 == 0 else Color(0.35, 0.88, 0.55).lerp(Color(0.25, 0.6, 0.85), k))
	head.global_position = head_pos
	head.look_at(head_pos + head_dir, radial)
	# 吃果子
	if head_pos.distance_to(food_pos) < 0.12:
		score += 1
		length = mini(length + 3, MAX_SEG)
		Snd.play("pop")
		_new_food()
		_info()
	# 撞到自己（跳過靠近頭的幾節）
	for i in range(8, n):
		var p: Vector3 = path[mini(i * 2, path.size() - 1)]
		if head_pos.distance_to(p) < SEG * 0.75:
			if relax:
				length = maxi(6, i)
				Snd.play("fail", 0.4)
				_info()
			else:
				_game_over()
			break


## 測試：自動看向果子玩 N 秒，回報吃了幾顆
func demo_run(secs := 10.0) -> String:
	auto = true
	start()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
	auto = false
	var s := "吃了 %d 顆，身長 %d 節" % [score, length]
	return s


func on_close() -> void:
	stop()
