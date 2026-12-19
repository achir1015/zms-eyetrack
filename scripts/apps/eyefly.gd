extends AppPage
## 眼控飛行（VR 寫實版）：坐在輕型飛機的座艙，沿著台灣的峽谷與山中湖泊低空飛行：
##   峽谷段：兩側大理石岩壁、底下藍綠色溪水、偶爾橫跨一座紅色拱橋（太魯閣風格）。
##   湖泊段：山谷打開成寬闊的湖面，湖心小島、湖邊的塔（日月潭風格）。
## 「眼睛看哪裡，飛機就往哪裡飛」：看著前方的金色光圈，穿過去得分；撞到岩壁會減速。
## 只做平移、不翻滾不轉向，降低暈眩。捏一下＝加速。
## 遠山為程式產生的地形；岩壁、草地、水面用 Poly Haven 照片材質（CC0）。

const CH := 30.0            # 每塊地形長度
const AHEAD := 420.0
const BEHIND := 30.0
const RING_R := 3.2
var ROUND := {"short": 90.0, "long": 180.0}

var root: Node3D            # 固定在使用者位置
var world: Node3D           # 往後移動的世界
var cab: Node3D
var hud: Label3D
var chunks: Array = []      # {node, s0}
var rings: Array = []       # {node, s, x, y, done}
var running := false
var over := false
var relax := true
var course := "short"
var auto := false
var s := 0.0                # 飛行距離
var px := 0.0               # 飛機相對峽谷座標的位置
var py := 18.0
var v := 30.0
var t := 0.0
var got := 0
var passed := 0
var bumps := 0
var best := 0
var _end_s := 0.0
var _next_ring := 120.0
var _noise := FastNoiseLite.new()
var _bump_cd := 0.0
var _mc := {}
var info: Label
var _mode_btn: Button
var _len_btn: Button


func _ready() -> void:
	title("眼控飛行", "飛越台灣峽谷與湖泊：看著金色光圈，飛機就往那裡飛；捏一下加速")
	info = Ui.label(body, "", 28, Ui.TEAL, true)
	var h := Ui.hbox(body, 10)
	_mode_btn = Ui.button(h, "放鬆模式", _toggle_mode, 26)
	_len_btn = Ui.button(h, "90 秒", _toggle_len, 26)
	var h2 := Ui.hbox(body, 10)
	Ui.button(h2, "▶ 起飛", start, 30, Ui.OK)
	Ui.button(h2, "⏸ 暫停／繼續", func(): if root and not over: running = not running; _info(), 26)
	Ui.button(h2, "結束", stop, 26)
	best = int(App.settings.get("eyefly_best", 0))
	_noise.seed = 7
	_noise.frequency = 0.035
	_noise.fractal_octaves = 3
	_info()


func on_open() -> void:
	var p := panel()
	if p:
		p.global_position += p.global_basis.x * 0.95 + Vector3.DOWN * 0.35 + p.global_basis.z * 0.25
		p.rotate_object_local(Vector3.UP, deg_to_rad(-40))
		p.rotate_object_local(Vector3.RIGHT, deg_to_rad(-15))


func _toggle_mode() -> void:
	relax = not relax
	_mode_btn.text = "放鬆模式" if relax else "挑戰模式"
	_info()


func _toggle_len() -> void:
	course = "long" if course == "short" else "short"
	_len_btn.text = "90 秒" if course == "short" else "3 分鐘"
	_info()


func _info() -> void:
	if info == null:
		return
	if over:
		info.text = "降落！穿過光圈 %d／%d，撞岩壁 %d 次，最高紀錄 %d。" % [got, passed, bumps, best]
	elif root and running:
		info.text = "光圈 %d／%d　速度 %d km/h　高度 %d 公尺　剩 %d 秒" % [got, passed, int(v * 3.6), int(py), int(ROUND[course] - t)]
	elif root:
		info.text = "暫停中"
	else:
		info.text = "%s　最高紀錄 %d 個光圈。按「起飛」，你會坐進輕型飛機座艙。" % ["放鬆模式（速度慢、光圈大）" if relax else "挑戰模式（速度快）", best]


# ================= 峽谷路徑 =================

## 峽谷中心線的橫向位置、谷寬一半、地區（0 峽谷～1 湖泊）
func _cx(z: float) -> float:
	return 26.0 * sin(z / 190.0) + 11.0 * sin(z / 71.0 + 1.3)


func _lake(z: float) -> float:
	var ph := fmod(z, 1500.0)
	return clampf(minf(ph - 900.0, 1400.0 - ph) / 120.0, 0.0, 1.0)


func _half_w(z: float) -> float:
	var gorge := 16.0 + 6.0 * sin(z / 53.0) + 3.0 * sin(z / 17.0)
	return lerpf(gorge, 150.0, _lake(z))


func _wall_x(z: float, side: float, h: float) -> float:
	# 岩壁橫向位置：越高越往外，加上岩面起伏
	var w := _half_w(z)
	var out := 0.0
	if h < 55.0:
		out = h * 0.12
	else:
		out = 6.6 + (h - 55.0) * 1.4
	var bumpy := _noise.get_noise_2d(z * 0.6, h * 0.5 + side * 100.0) * 4.0
	return _cx(z) + side * (w + out + bumpy)


# ================= 建立 =================

func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	_clear()
	App.main.env.immersive(true)
	App.main.env.outdoor(true, 0.0012)
	var u = App.main.user
	root = Node3D.new()
	root.top_level = true
	App.main.add_child(root)
	root.global_position = u.head_pos()
	root.rotation.y = u.head_yaw()
	world = Node3D.new()
	root.add_child(world)
	var far := Street3D.far_mountains(randi(), 600.0, 2.2)
	root.add_child(far)
	_canopy()
	s = 0.0
	px = _cx(0.0)
	py = 18.0
	v = 26.0 if relax else 36.0
	t = 0.0
	got = 0
	passed = 0
	bumps = 0
	_end_s = 0.0
	_next_ring = 90.0
	chunks.clear()
	rings.clear()
	while _end_s < AHEAD:
		_add_chunk()
	over = false
	running = true
	Snd.play("chime")
	_info()


func _clear() -> void:
	if root and is_instance_valid(root):
		root.queue_free()
		App.main.env.outdoor(false)
		App.main.env.immersive(false)
	root = null
	world = null
	chunks.clear()
	rings.clear()


func stop() -> void:
	if running and root and passed > 0:
		_record()
	running = false
	over = false
	_clear()
	_info()


func _record() -> void:
	best = maxi(best, got)
	App.settings.eyefly_best = best
	App.record("game", "眼控飛行（%s）光圈 %d／%d" % ["放鬆" if relax else "挑戰", got, passed], got, maxi(passed, 1))


func _end() -> void:
	running = false
	over = true
	_record()
	Snd.play("success")
	_info()


# ================= 地形塊 =================

func _mat(key: String) -> StandardMaterial3D:
	if _mc.has(key):
		return _mc[key]
	var m := StandardMaterial3D.new()
	var mobile := OS.has_feature("android") or OS.has_feature("mobile")
	match key:
		"cliff", "grass":
			m.albedo_texture = load("res://assets/tex/%s_diff.jpg" % key)
			if not mobile:
				m.normal_enabled = true
				m.normal_texture = load("res://assets/tex/%s_nor.jpg" % key)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * (0.06 if key == "cliff" else 0.08)
			m.albedo_color = Color(0.86, 0.85, 0.82) if key == "cliff" else Color(0.62, 0.78, 0.55)
			m.roughness = 0.95
			m.vertex_color_use_as_albedo = key == "cliff"
		"water":
			m.albedo_color = Color(0.12, 0.42, 0.45)
			m.roughness = 0.08
			m.metallic = 0.35
			m.metallic_specular = 0.8
		"red":
			m.albedo_color = Color(0.72, 0.1, 0.08)
			m.roughness = 0.45
		"stone":
			m.albedo_color = Color(0.72, 0.7, 0.66)
			m.roughness = 0.8
		"ring":
			m.albedo_color = Color(1.0, 0.8, 0.25)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.72, 0.15)
			m.emission_energy_multiplier = 1.6
			m.metallic = 0.6
			m.roughness = 0.25
		"ring_done":
			m.albedo_color = Color(0.4, 1.0, 0.5)
			m.emission_enabled = true
			m.emission = Color(0.3, 1.0, 0.45)
			m.emission_energy_multiplier = 1.2
	_mc[key] = m
	return m


func _add_chunk() -> void:
	var z0 := _end_s
	var node := Node3D.new()
	world.add_child(node)
	var cliff := SurfaceTool.new()
	cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	var STEP := 3.0
	var HS := [0.0, 4.0, 10.0, 18.0, 28.0, 40.0, 55.0, 62.0, 75.0]
	var n := int(CH / STEP)
	for side in [-1.0, 1.0]:
		var rows := []
		for i in n + 1:
			var z := z0 + i * STEP
			var row := []
			for hh in HS:
				var lake := _lake(z)
				var y: float = hh * lerpf(1.0, 0.35, lake)
				row.append(Vector3(_wall_x(z, side, hh), y, -z))
			rows.append(row)
		for i in n:
			for j in HS.size() - 1:
				var a: Vector3 = rows[i][j]
				var b: Vector3 = rows[i + 1][j]
				var c: Vector3 = rows[i + 1][j + 1]
				var d: Vector3 = rows[i][j + 1]
				var st: SurfaceTool = grass if j >= 6 else cliff
				var shade := 0.75 + 0.25 * float(j) / HS.size()
				for tri in [[a, b, c], [a, c, d]]:
					var p0: Vector3 = tri[0]
					var p1: Vector3 = tri[1]
					var p2: Vector3 = tri[2]
					# 正面朝向峽谷中央（順時針）
					var nrm := (p1 - p0).cross(p2 - p0)
					var inward := Vector3(-side, 0.3, 0)
					if nrm.dot(inward) > 0:
						var tmp := p1
						p1 = p2
						p2 = tmp
					var nn := -((p1 - p0).cross(p2 - p0)).normalized()
					for p in [p0, p1, p2]:
						st.set_color(Color(shade, shade, shade))
						st.set_normal(nn)
						st.add_vertex(p)
	# 溪水／湖面
	for i in n:
		var za := z0 + i * STEP
		var zb := za + STEP
		var a := Vector3(_wall_x(za, -1, 0) - 2.0, 0.3, -za)
		var b := Vector3(_wall_x(za, 1, 0) + 2.0, 0.3, -za)
		var c := Vector3(_wall_x(zb, 1, 0) + 2.0, 0.3, -zb)
		var d := Vector3(_wall_x(zb, -1, 0) - 2.0, 0.3, -zb)
		for tri in [[a, c, b], [a, d, c]]:
			for p in tri:
				water.set_normal(Vector3.UP)
				water.add_vertex(p)
	for pair in [[cliff, "cliff"], [grass, "grass"], [water, "water"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = _mat(pair[1])
		node.add_child(mi)
	# 地標
	var zc := z0 + CH * 0.5
	if _lake(zc) < 0.05 and int(z0 / CH) % 9 == 4:
		_bridge(node, zc)
	if _lake(zc) > 0.95 and int(z0 / CH) % 6 == 2:
		_island(node, zc)
	# 山頂的樹（照片樹）
	for i in 3:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := z0 + randf() * CH
		var x := _wall_x(z, side, 62.0) + side * randf_range(2, 18)
		_tree(node, Vector3(x, 62.0 * lerpf(1.0, 0.35, _lake(z)), -z), randf_range(8, 13))
	chunks.append({"node": node, "s0": z0})
	_end_s += CH
	# 光圈
	while _next_ring < _end_s:
		var rz := _next_ring
		var hw := _half_w(rz)
		var rx := _cx(rz) + randf_range(-1.0, 1.0) * minf(hw * 0.45, 25.0)
		var ry := randf_range(10.0, 30.0)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r := RING_R * (1.25 if relax else 1.0)
		tm.inner_radius = r
		tm.outer_radius = r + 0.35
		tm.rings = 48
		tm.ring_segments = 12
		ring.mesh = tm
		ring.material_override = _mat("ring")
		ring.rotation.x = PI / 2
		ring.position = Vector3(rx, ry, -rz)
		world.add_child(ring)
		rings.append({"node": ring, "s": rz, "x": rx, "y": ry, "r": r, "done": false})
		_next_ring += randf_range(70.0, 110.0)


func _bridge(node: Node3D, z: float) -> void:
	var h := 24.0
	var xl := _wall_x(z, -1, h * 0.8) + 1.0
	var xr := _wall_x(z, 1, h * 0.8) - 1.0
	var w := xr - xl
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 6.0, 0.8, 6.0)
	deck.mesh = bm
	deck.material_override = _mat("stone")
	deck.position = Vector3((xl + xr) * 0.5, h, -z)
	node.add_child(deck)
	# 紅色拱：只有橋面下方的半圓拱（從兩側岩壁升起，拱頂托住橋面）
	var R := w * 0.5
	var cxm := (xl + xr) * 0.5
	for dz in [-2.6, 2.6]:
		for i in 14:
			var a0 := PI * i / 14.0
			var a1 := PI * (i + 1) / 14.0
			_tube(node, Vector3(cxm + cos(a0) * R, h - 0.6 - R * 0.55 + sin(a0) * R * 0.55, -z + dz), Vector3(cxm + cos(a1) * R, h - 0.6 - R * 0.55 + sin(a1) * R * 0.55, -z + dz), 0.5, _mat("red"))
		for i in 5:
			var xx := cxm + (i - 2) * R * 0.35
			var yy := h - 0.6 - R * 0.55 + sqrt(maxf(0.0, 1.0 - pow((xx - cxm) / R, 2))) * R * 0.55
			_tube(node, Vector3(xx, yy, -z + dz), Vector3(xx, h - 0.3, -z + dz), 0.22, _mat("red"))
		# 欄杆
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(w + 6.0, 1.0, 0.25)
		rail.mesh = rm
		rail.material_override = _mat("red")
		rail.position = Vector3((xl + xr) * 0.5, h + 0.9, -z + dz * 1.1)
		node.add_child(rail)


func _island(node: Node3D, z: float) -> void:
	var x := _cx(z) + randf_range(-40, 40)
	var isl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 9.0
	sm.height = 6.0
	sm.radial_segments = 20
	sm.rings = 8
	isl.mesh = sm
	isl.material_override = _mat("grass")
	isl.position = Vector3(x, -0.5, -z)
	node.add_child(isl)
	for i in 4:
		_tree(node, Vector3(x + randf_range(-5, 5), 1.5, -z + randf_range(-5, 5)), randf_range(6, 9))
	# 湖邊的塔（多層八角塔）
	var tx := _wall_x(z, 1.0 if randf() < 0.5 else -1.0, 30.0)
	for lv in 7:
		var floor_m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6 - lv * 0.25
		cm.bottom_radius = 2.8 - lv * 0.25
		cm.height = 2.6
		cm.radial_segments = 8
		floor_m.mesh = cm
		floor_m.material_override = _mat("stone")
		floor_m.position = Vector3(tx, 10.5 + 1.3 + lv * 3.0, -z)
		node.add_child(floor_m)
		var roof := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 1.6 - lv * 0.2
		rm.bottom_radius = 3.6 - lv * 0.28
		rm.height = 0.6
		rm.radial_segments = 8
		roof.mesh = rm
		roof.material_override = _mat("red")
		roof.position = Vector3(tx, 10.5 + 2.9 + lv * 3.0, -z)
		node.add_child(roof)


var _tree_m: StandardMaterial3D


func _tree(node: Node3D, pos: Vector3, h: float) -> void:
	if _tree_m == null:
		if not ResourceLoader.exists("res://assets/tex/tree_a_0.png"):
			return
		_tree_m = StandardMaterial3D.new()
		_tree_m.albedo_texture = load("res://assets/tex/tree_a_0.png")
		_tree_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_tree_m.alpha_scissor_threshold = 0.45
		_tree_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_tree_m.roughness = 0.95
	for ang in [0.0, PI * 0.5]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(h * 0.9, h)
		q.mesh = qm
		q.material_override = _tree_m
		q.position = pos + Vector3(0, h * 0.5, 0)
		q.rotation.y = ang
		node.add_child(q)


# ================= 座艙 =================

func _canopy() -> void:
	cab = Node3D.new()
	root.add_child(cab)
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.2, 0.21, 0.23)
	frame.metallic = 0.5
	frame.roughness = 0.4
	# 座艙罩骨架：前方弧形窗框（在眼睛上方與兩側，不擋視線）＋兩側窗框往後延伸
	var arc_pts := []
	for i in 17:
		var a := lerpf(-1.3, 1.3, i / 16.0)
		arc_pts.append(Vector3(sin(a) * 0.95, -0.3 + cos(a) * 0.85, -1.0 + (1.0 - cos(a)) * 0.25))
	for i in arc_pts.size() - 1:
		_tube(cab, arc_pts[i], arc_pts[i + 1], 0.02, frame)
	for sx in [-1.0, 1.0]:
		var e: Vector3 = arc_pts[0] if sx < 0 else arc_pts[arc_pts.size() - 1]
		_tube(cab, e, Vector3(sx * 0.9, -0.28, 0.3), 0.02, frame)
	# 儀表板（曲面）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 16
	for i in N:
		var a0 := lerpf(-1.1, 1.1, float(i) / N)
		var a1 := lerpf(-1.1, 1.1, float(i + 1) / N)
		var p := [Vector3(sin(a0) * 0.6, -0.34, -0.62 + (1.0 - cos(a0)) * 0.3), Vector3(sin(a1) * 0.6, -0.34, -0.62 + (1.0 - cos(a1)) * 0.3)]
		var q := [p[0] + Vector3(0, -0.02, 0.22), p[1] + Vector3(0, -0.02, 0.22)]
		var r := [p[0] + Vector3(0, -0.35, 0.18), p[1] + Vector3(0, -0.35, 0.18)]
		for tri in [[p[0], p[1], q[1]], [p[0], q[1], q[0]], [q[0], q[1], r[1]], [q[0], r[1], r[0]]]:
			for pt in tri:
				st.add_vertex(pt)
	st.generate_normals()
	var dash := MeshInstance3D.new()
	dash.mesh = st.commit()
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.1, 0.1, 0.11)
	dm.roughness = 0.8
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dash.material_override = dm
	cab.add_child(dash)
	# 抬頭顯示器（HUD）
	hud = Label3D.new()
	hud.pixel_size = 0.0009
	hud.font_size = 48
	hud.modulate = Color(0.45, 1.0, 0.6, 0.9)
	hud.outline_size = 0
	hud.shaded = false
	if ResourceLoader.exists("res://assets/fonts/ui_font.tres"):
		hud.font = load("res://assets/fonts/ui_font.tres")
	hud.position = Vector3(0, -0.24, -1.6)
	cab.add_child(hud)


func _tube(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b) + r
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat
	parent.add_child(mi)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


# ================= 每格 =================

func _gaze_offset() -> Vector2:
	if auto:
		for rg in rings:
			if not rg.done and rg.s > s + 5.0:
				var k := clampf(30.0 / maxf(rg.s - s, 1.0), 0.0, 1.0)
				return Vector2(rg.x - px, rg.y - py) * k
		return Vector2(_cx(s + 30.0) - px, 18.0 - py) * 0.3
	var inv := root.global_transform.affine_inverse()
	var o: Vector3 = inv * Eye.origin
	var d: Vector3 = inv.basis * Eye.dir
	if d.z > -0.05:
		return Vector2.ZERO
	var k2 := 30.0 / -d.z
	var p := o + d * k2
	return Vector2(p.x, p.y)


func _process(dt: float) -> void:
	if root == null or not running:
		return
	t += dt
	_bump_cd = maxf(0.0, _bump_cd - dt)
	var press: bool = App.main.user.pressing if App.main.user else false
	var cruise := 26.0 if relax else 36.0
	v = move_toward(v, cruise * (1.6 if press else 1.0), 10.0 * dt)
	var g := _gaze_offset()
	var rate := 1.25
	px += clampf(g.x * rate, -14.0, 14.0) * dt
	py += clampf(g.y * rate, -9.0, 9.0) * dt
	py = clampf(py, 4.0, 48.0)
	s += v * dt
	# 撞岩壁
	var hw := _half_w(s)
	var lim := hw + py * 0.12 - 2.5
	if absf(px - _cx(s)) > lim:
		px = _cx(s) + signf(px - _cx(s)) * lim
		if _bump_cd <= 0.0:
			_bump_cd = 1.5
			bumps += 1
			v *= 0.5
			Snd.play("fail")
	world.position = Vector3(-px, -py, -s)
	world.position.z = s
	# 光圈判定
	for rg in rings:
		if rg.done or rg.s > s:
			continue
		rg.done = true
		passed += 1
		var dd := Vector2(px - rg.x, py - rg.y).length()
		if dd < rg.r:
			got += 1
			(rg.node as MeshInstance3D).material_override = _mat("ring_done")
			Snd.play("pop")
		else:
			Snd.play("click")
	# 產生與回收地形
	while _end_s < s + AHEAD:
		_add_chunk()
	while chunks.size() > 2 and chunks[0].s0 + CH < s - BEHIND:
		(chunks[0].node as Node3D).queue_free()
		chunks.pop_front()
	for i in range(rings.size() - 1, -1, -1):
		if rings[i].s < s - BEHIND:
			(rings[i].node as Node3D).queue_free()
			rings.remove_at(i)
	if hud:
		hud.text = "%d km/h　高度 %d m　光圈 %d／%d　%d 秒" % [int(v * 3.6), int(py), got, passed, int(maxf(ROUND[course] - t, 0))]
	if Engine.get_process_frames() % 12 == 0:
		_info()
	if t >= ROUND[course]:
		_end()


## 測試：自動飛行 secs 秒
func demo_run(secs := 15.0) -> String:
	auto = true
	start()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and running:
		await get_tree().process_frame
	auto = false
	return "飛了 %.0f 公尺，光圈 %d／%d，撞 %d 次" % [s, got, passed, bumps]


func on_close() -> void:
	stop()


## 測試：直接跳到湖泊段飛 secs 秒（截圖用）
func demo_lake(secs := 6.0) -> String:
	auto = true
	start()
	for c in chunks:
		(c.node as Node3D).queue_free()
	for rg in rings:
		(rg.node as Node3D).queue_free()
	chunks.clear()
	rings.clear()
	s = 940.0
	px = _cx(s)
	py = 22.0
	_end_s = s - BEHIND
	_next_ring = s + 60.0
	while _end_s < s + AHEAD:
		_add_chunk()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and running:
		await get_tree().process_frame
	return "湖泊段 %.0f 公尺，光圈 %d／%d" % [s, got, passed]
