extends AppPage
## 眼瞄星際（VR 立體版）：你坐在太空船駕駛座，隕石和無人機從前方的太空飛過來。
## 眼睛盯著目標，鎖定光圈縮小到底就自動發射雷射；也可以捏一下（或按滑鼠）立刻發射。
##   放鬆模式（預設）：被撞到只扣分，不會結束，飛得比較慢。
##   挑戰模式：護盾 5 格，撞光就結束；越後面越多、越快。
## 遊戲時間 90 秒。這個小視窗只放控制按鈕（放在下方），遊戲本身在 VR 空間裡。

const ROUND := 90.0
const LOCK := 0.45          # 盯著多久自動發射（秒）
const SPAWN_R := 9.0        # 目標出現的距離（公尺）
const HIT_R := 1.0          # 飛到這麼近就算撞到

var arena: Node3D
var center := Vector3.ZERO
var base_yaw := 0.0
var foes: Array = []        # {node, kind, vel, lock, r}
var fx: Array = []          # {node, vel, life, max}
var ring: MeshInstance3D
var hud: Label3D
var running := false
var over := false
var relax := true
var auto := false
var score := 0
var best := 0
var shots := 0
var hits := 0
var bumps := 0
var shield := 5
var spawned := 0
var t := 0.0
var _spawn_t := 0.0
var _was_press := false
var _target = null
var info: Label
var _mode_btn: Button


func _ready() -> void:
	title("眼瞄星際", "眼睛盯著隕石或無人機，光圈縮小就會自動發射雷射！")
	info = Ui.label(body, "", 30, Ui.TEAL, true)
	var h := Ui.hbox(body, 10)
	_mode_btn = Ui.button(h, "放鬆模式", _toggle_mode, 26)
	Ui.label(h, "盯著 0.45 秒自動發射，捏一下立刻發射", 22, Ui.MUTED)
	var h2 := Ui.hbox(body, 10)
	Ui.button(h2, "▶ 開始遊戲", start, 30, Ui.OK)
	Ui.button(h2, "⏸ 暫停／繼續", func(): if not over and arena: running = not running; _info(), 28)
	Ui.button(h2, "結束", stop, 28)
	best = int(App.settings.get("eyestar_best", 0))
	_info()


func on_open() -> void:
	var p := panel()
	if p:
		p.global_position += Vector3.DOWN * 0.62
		App.main.face_head(p)


func _toggle_mode() -> void:
	relax = not relax
	_mode_btn.text = "放鬆模式" if relax else "挑戰模式"
	_info()


func _info() -> void:
	var m := "放鬆模式（被撞到只扣分）" if relax else "挑戰模式（護盾撞光就結束）"
	if over:
		info.text = "任務結束！得分 %d，命中 %d／%d，最高紀錄 %d。" % [score, hits, spawned, best]
	elif running:
		info.text = "得分 %d　命中 %d　剩 %d 秒　%s" % [score, hits, int(ceil(ROUND - t)), ("被撞 %d 次" % bumps) if relax else ("護盾 %d 格" % shield)]
	elif arena:
		info.text = "暫停中。得分 %d" % score
	else:
		info.text = "%s　最高紀錄 %d 分。按「開始遊戲」，星空會出現在你周圍。" % [m, best]
	if hud:
		hud.text = "得分 %d　　%s　　%d 秒" % [score, ("被撞 %d" % bumps) if relax else ("護盾 " + "■".repeat(shield) + "□".repeat(5 - shield)), int(ceil(maxf(ROUND - t, 0)))]


# ================= 3D 場景 =================

func _pt(yaw_deg: float, pitch_deg: float, dist: float) -> Vector3:
	var y := base_yaw + deg_to_rad(yaw_deg)
	var p := deg_to_rad(pitch_deg)
	return center + Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p)) * dist


func _build() -> void:
	_clear()
	var u = App.main.user
	center = u.head_pos()
	base_yaw = u.head_yaw()
	arena = Node3D.new()
	arena.top_level = true
	App.main.add_child(arena)
	App.main.env.immersive(true, true)
	# 星星：前方半球的小亮點（MultiMesh 一次畫完）
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 420
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	sm.radial_segments = 6
	sm.rings = 3
	var stm := StandardMaterial3D.new()
	stm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stm.vertex_color_use_as_albedo = true
	sm.material = stm
	mm.mesh = sm
	for i in mm.instance_count:
		var p := _pt(randf_range(-110, 110), randf_range(-40, 70), randf_range(14, 22))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * randf_range(0.5, 1.6)), p))
		mm.set_instance_color(i, Color(0.8, 0.9, 1.0).lerp(Color(1.0, 0.85, 0.6), randf()))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	arena.add_child(stars)
	# 太陽光（太空中只有一個方向的強光，陰影面很暗）
	var sun := DirectionalLight3D.new()
	arena.add_child(sun)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.global_transform = Transform3D(Basis(), center).looking_at(center + (Vector3(0.6, -0.35, 0.7)).rotated(Vector3.UP, base_yaw), Vector3.UP)
	# 遠方的行星：海洋、陸地、雲（雜訊貼圖）＋大氣邊緣光；月球用岩石材質
	_planet(_pt(-34, -14, 60), 22.0)
	var moon := MeshInstance3D.new()
	var mmesh := SphereMesh.new()
	mmesh.radius = 3.0
	mmesh.height = 6.0
	mmesh.radial_segments = 48
	mmesh.rings = 24
	moon.mesh = mmesh
	moon.material_override = _rock_mat(Color(0.7, 0.7, 0.72), 0.25)
	arena.add_child(moon)
	moon.global_position = _pt(44, 28, 40)
	# 駕駛艙儀表板：下方一道曲面面板＋發光邊（掃掠曲面）
	var dash := Node3D.new()
	arena.add_child(dash)
	dash.global_position = center + Vector3.DOWN * 0.55
	dash.rotation.y = base_yaw
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [Vector2(0.62, -0.03), Vector2(0.7, 0.02), Vector2(0.8, 0.03), Vector2(0.9, 0.0), Vector2(0.95, -0.12)]
	var NA := 24
	for i in NA:
		var a0 := deg_to_rad(lerpf(-55, 55, float(i) / NA))
		var a1 := deg_to_rad(lerpf(-55, 55, float(i + 1) / NA))
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var v := [Vector3(-sin(a0) * p0.x, p0.y, -cos(a0) * p0.x), Vector3(-sin(a1) * p0.x, p0.y, -cos(a1) * p0.x),
				Vector3(-sin(a1) * p1.x, p1.y, -cos(a1) * p1.x), Vector3(-sin(a0) * p1.x, p1.y, -cos(a0) * p1.x)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(v[k])
	st.generate_normals()
	var dmi := MeshInstance3D.new()
	dmi.mesh = st.commit()
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.13, 0.15, 0.19)
	dmat.metallic = 0.5
	dmat.roughness = 0.35
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dmi.material_override = dmat
	dash.add_child(dmi)
	for i in NA:
		var a0 := deg_to_rad(lerpf(-55, 55, float(i) / NA))
		var a1 := deg_to_rad(lerpf(-55, 55, float(i + 1) / NA))
		var e := Kit.box(dash, Vector3(0.9 * (a1 - a0) + 0.005, 0.008, 0.008), Vector3(-sin((a0 + a1) * 0.5) * 0.8, 0.035, -cos((a0 + a1) * 0.5) * 0.8), Kit.emit(Color(0.3, 0.9, 1.0), 2.0), false, (a0 + a1) * 0.5)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 分數看板（在儀表板上方）
	hud = Kit.label(arena, "", _pt(0, -16, 1.4), 48, Color(0.6, 0.95, 1.0), 0, 8)
	hud.pixel_size = 0.0014
	hud.outline_modulate = Color(0.02, 0.05, 0.1, 0.9)
	hud.look_at(center, Vector3.UP)
	hud.rotate_object_local(Vector3.UP, PI)
	# 鎖定光圈
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.34
	ring.mesh = tm
	ring.material_override = Kit.emit(Color(1.0, 0.85, 0.3, 0.85), 2.0)
	(ring.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.visible = false
	arena.add_child(ring)


func _clear() -> void:
	if arena and is_instance_valid(arena):
		arena.queue_free()
		App.main.env.immersive(false)
	arena = null
	hud = null
	foes.clear()
	fx.clear()


var _rocks := {}
var _rmats := {}


## 隕石：把球面用雜訊推擠成凹凸不平的岩塊（4 種造型輪流用）
func _rock_mesh(i: int) -> ArrayMesh:
	if _rocks.has(i):
		return _rocks[i]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 28
	sm.rings = 16
	var arr := sm.get_mesh_arrays()
	var noise := FastNoiseLite.new()
	noise.seed = 100 + i
	noise.frequency = 1.3
	noise.fractal_octaves = 4
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for k in verts.size():
		var v := verts[k]
		var d := 1.0 + noise.get_noise_3dv(v * 1.0) * 0.45 + noise.get_noise_3dv(v * 4.0) * 0.08
		verts[k] = v * d
	arr[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in idx:
		st.add_vertex(verts[k])
	st.generate_normals()
	_rocks[i] = st.commit()
	return _rocks[i]


func _rock_mat(c: Color, sc: float) -> StandardMaterial3D:
	var key := "%s_%.2f" % [c.to_html(), sc]
	if _rmats.has(key):
		return _rmats[key]
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/tex/cliff_diff.jpg"):
		m.albedo_texture = load("res://assets/tex/cliff_diff.jpg")
		if not OS.has_feature("android") and ResourceLoader.exists("res://assets/tex/cliff_nor.jpg"):
			m.normal_enabled = true
			m.normal_texture = load("res://assets/tex/cliff_nor.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * sc
	m.albedo_color = c
	m.roughness = 0.95
	_rmats[key] = m
	return m


## 類地行星：雜訊貼圖產生海洋／陸地／雲，加上淡藍色大氣邊緣光
func _planet(pos: Vector3, r: float) -> void:
	var tex := NoiseTexture2D.new()
	tex.width = 1024
	tex.height = 512
	tex.seamless = true
	var nz := FastNoiseLite.new()
	nz.seed = randi()
	nz.frequency = 0.004
	nz.fractal_octaves = 6
	tex.noise = nz
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.52, 0.55, 0.6, 0.72, 0.86, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.08, 0.25), Color(0.05, 0.2, 0.45), Color(0.75, 0.7, 0.5), Color(0.2, 0.42, 0.18), Color(0.3, 0.38, 0.2), Color(0.5, 0.42, 0.32), Color(0.95, 0.95, 0.97)])
	tex.color_ramp = g
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 96
	sm.rings = 48
	body.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.7
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.2
	body.material_override = m
	arena.add_child(body)
	body.global_position = pos
	body.rotation = Vector3(0.05, randf() * TAU, 0.08)
	# 雲層
	var ct := NoiseTexture2D.new()
	ct.width = 1024
	ct.height = 512
	ct.seamless = true
	var cn := FastNoiseLite.new()
	cn.seed = randi()
	cn.frequency = 0.008
	cn.fractal_octaves = 5
	ct.noise = cn
	var cg := Gradient.new()
	cg.offsets = PackedFloat32Array([0.0, 0.55, 0.75])
	cg.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.85)])
	ct.color_ramp = cg
	var cloud := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = r * 1.012
	cs.height = r * 2.024
	cs.radial_segments = 96
	cs.rings = 48
	cloud.mesh = cs
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = ct
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.roughness = 1.0
	cloud.material_override = cm
	body.add_child(cloud)
	# 大氣（背面渲染的淡藍外殼，邊緣較亮）
	var atm := MeshInstance3D.new()
	var asm := SphereMesh.new()
	asm.radius = r * 1.06
	asm.height = r * 2.12
	asm.radial_segments = 64
	asm.rings = 32
	atm.mesh = asm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, cull_front, unshaded, depth_draw_never;
void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(0.35, 0.6, 1.0) * pow(f, 3.0) * 1.4;
}"""
	var sm2 := ShaderMaterial.new()
	sm2.shader = sh
	atm.material_override = sm2
	body.add_child(atm)


func _spawn() -> void:
	var kind := "drone" if randf() < 0.35 else "rock"
	var n := Node3D.new()
	arena.add_child(n)
	var r := 0.0
	if kind == "rock":
		r = randf_range(0.22, 0.38)
		var m := MeshInstance3D.new()
		m.mesh = _rock_mesh(randi() % 4)
		m.material_override = _rock_mat(Color(0.62, 0.56, 0.5).lerp(Color(0.75, 0.72, 0.68), randf()), 2.5)
		m.scale = Vector3(randf_range(0.85, 1.2), randf_range(0.7, 1.0), randf_range(0.85, 1.2)) * r
		n.add_child(m)
	else:
		r = 0.22
		Kit.sphere(n, 0.13, Vector3.ZERO, Kit.col(Color(0.75, 0.78, 0.82), 0.3, 0.7))
		Kit.sphere(n, 0.06, Vector3(0, 0, 0.11), Kit.emit(Color(1.0, 0.25, 0.2), 3.0))
		var rg := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.21
		rg.mesh = tm
		rg.material_override = Kit.emit(Color(1.0, 0.3, 0.25), 1.6)
		n.add_child(rg)
	var from := _pt(randf_range(-48, 48), randf_range(-12, 28), SPAWN_R)
	var to := _pt(randf_range(-14, 14), randf_range(-10, 10), 0.3)
	n.global_position = from
	var lvl := t / ROUND
	var spd := randf_range(0.9, 1.3) * (0.75 if relax else 1.0) * (1.0 + lvl * (0.5 if relax else 1.0))
	if kind == "drone":
		spd *= 1.25
	foes.append({"node": n, "kind": kind, "vel": (to - from).normalized() * spd, "lock": 0.0, "r": r,
		"spin": Vector3(randf(), randf(), randf()).normalized() * randf_range(0.5, 2.0)})
	spawned += 1


func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	_build()
	score = 0
	shots = 0
	hits = 0
	bumps = 0
	shield = 5
	spawned = 0
	t = 0.0
	_spawn_t = 0.6
	over = false
	running = true
	Snd.play("chime")
	_info()


func stop() -> void:
	if arena and running and score > 0:
		_record()
	running = false
	over = false
	_clear()
	_info()


func _record() -> void:
	best = maxi(best, score)
	App.settings.eyestar_best = best
	App.record("game", "眼瞄星際（%s）命中 %d／%d" % ["放鬆" if relax else "挑戰", hits, spawned], score, maxi(spawned * 2, 1))


func _end() -> void:
	running = false
	over = true
	ring.visible = false
	_record()
	Snd.play("success" if relax or shield > 0 else "fail")
	_info()


# ================= 每格更新 =================

func _gaze() -> Array:
	if auto:
		var best_f = null
		var bd := 1e9
		for f in foes:
			var d: float = (f.node.global_position - center).length()
			if d < bd:
				bd = d
				best_f = f
		if best_f:
			return [center, (best_f.node.global_position - center).normalized()]
	return [Eye.origin, Eye.dir]


func _boom(pos: Vector3, c: Color) -> void:
	for i in 10:
		var s := Kit.sphere(arena, 0.04, pos, Kit.emit(c, 3.0))
		fx.append({"node": s, "vel": Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized() * randf_range(0.6, 1.6), "life": 0.55, "max": 0.55})


func _laser(to: Vector3) -> void:
	var from := center + Vector3.DOWN * 0.35 + (to - center).normalized() * 0.3
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = from.distance_to(to)
	cm.radial_segments = 8
	cm.rings = 1
	beam.mesh = cm
	beam.material_override = Kit.emit(Color(0.4, 1.0, 1.0), 4.0)
	arena.add_child(beam)
	beam.global_position = (from + to) * 0.5
	var y := (to - from).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	beam.global_basis = Basis(x, y, x.cross(y))
	fx.append({"node": beam, "vel": Vector3.ZERO, "life": 0.12, "max": 0.12})


func _fire(f: Dictionary) -> void:
	shots += 1
	hits += 1
	var pos: Vector3 = f.node.global_position
	_laser(pos)
	_boom(pos, Color(1.0, 0.55, 0.2) if f.kind == "rock" else Color(1.0, 0.3, 0.3))
	score += 1 if f.kind == "rock" else 2
	Snd.play("pop")
	f.node.queue_free()
	foes.erase(f)
	_info()


func _process(dt: float) -> void:
	if arena == null:
		return
	# 特效（爆炸碎片、雷射）
	for e in fx.duplicate():
		e.life -= dt
		if e.life <= 0 or not is_instance_valid(e.node):
			if is_instance_valid(e.node):
				e.node.queue_free()
			fx.erase(e)
			continue
		e.node.global_position += e.vel * dt
		if e.vel != Vector3.ZERO:
			e.node.scale = Vector3.ONE * (e.life / e.max)
	if not running:
		return
	t += dt
	if t >= ROUND:
		_end()
		return
	# 生成目標：越後面越密
	_spawn_t -= dt
	if _spawn_t <= 0:
		_spawn()
		var gap := lerpf(2.2, 1.1, t / ROUND) if relax else lerpf(1.6, 0.6, t / ROUND)
		_spawn_t = gap * randf_range(0.8, 1.2)
	# 找視線最接近的目標
	var g := _gaze()
	var go: Vector3 = g[0]
	var gd: Vector3 = g[1]
	var tgt = null
	var ta := 1e9
	for f in foes:
		var to: Vector3 = f.node.global_position - go
		var ang := rad_to_deg(gd.angle_to(to))
		var lim := 5.0 + rad_to_deg(atan2(f.r, to.length())) * 1.4
		if ang < lim and ang < ta:
			ta = ang
			tgt = f
	# 移動、撞擊
	for f in foes.duplicate():
		f.node.global_position += f.vel * dt
		f.node.rotate(f.spin.normalized(), dt * f.spin.length())
		if f != tgt:
			f.lock = maxf(0.0, f.lock - dt * 2.0)
		if f.node.global_position.distance_to(center) < HIT_R:
			_boom(f.node.global_position, Color(0.5, 0.8, 1.0))
			f.node.queue_free()
			foes.erase(f)
			bumps += 1
			Snd.play("fail", 0.5)
			if relax:
				score = maxi(0, score - 1)
			else:
				shield -= 1
				if shield <= 0:
					_end()
					return
			_info()
	# 鎖定與發射
	var press: bool = App.main.user.pressing if App.main.user else false
	var tapped := press and not _was_press
	_was_press = press
	if tgt and is_instance_valid(tgt.node):
		tgt.lock += dt
		var k := clampf(tgt.lock / LOCK, 0, 1)
		ring.visible = true
		ring.global_position = tgt.node.global_position
		ring.look_at(center, Vector3.UP)
		ring.rotate_object_local(Vector3.RIGHT, PI / 2)
		ring.scale = Vector3.ONE * (tgt.r / 0.3) * lerpf(2.2, 1.0, k)
		if k >= 1.0 or tapped:
			ring.visible = false
			_fire(tgt)
	else:
		ring.visible = false
		if tapped:
			shots += 1
			_laser(go + gd * 6.0)
	if hud and Engine.get_process_frames() % 10 == 0:
		_info()


## 測試：自動看向最近的目標玩 N 秒，回報得分
func demo_run(secs := 12.0) -> String:
	auto = true
	start()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and running:
		await get_tree().process_frame
	auto = false
	return "得分 %d，命中 %d／%d，被撞 %d" % [score, hits, spawned, bumps]


func on_close() -> void:
	stop()
