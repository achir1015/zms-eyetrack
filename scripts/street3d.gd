class_name Street3D
extends Node3D
## 寫實台灣道路（駕照筆試、卡車巡檢、眼控賽車共用）。
## 道路是一條有曲率的路徑：城鎮段筆直（騎樓透天厝、機車、電線桿、行道樹、路口），山路段彎曲（山壁、護欄、檳榔樹、遠山）。
## 使用者不動，整個世界沿路徑移動與轉向；越遠越淡（大氣霧）。
## 材質：Poly Haven 照片材質（CC0，物件座標三面投影，跟著物件走不會滑動）；車輛、機車、電線桿、水塔等為寫實模型（assets/models）。
## 每一段的靜態幾何依材質合併成一個網格，Quest 也跑得動。
## 座標：路徑前進方向 = 本地 -Z，右側 = +X。

const SEG := 12.0           # 一段長度（公尺）
const AHEAD := 96.0         # 前方保持多遠的路
const BEHIND := 36.0        # 後方保留多遠（後照鏡看得到、超車的車從後面來）
const LANE := 3.3           # 汽車道寬
const MOTO := 1.6           # 機慢車道寬
const EDGE := LANE + MOTO   # 路面邊緣（城鎮）
const CURB_H := 0.15
const FACADE := EDGE + 1.6  # 騎樓外緣（樓上立面線）
const ARCADE := 3.0         # 騎樓深度
const SHOPS := ["早餐", "小吃", "藥局", "機車行", "自助餐", "飲料", "五金行", "診所", "麵店", "文具", "水果行", "眼鏡", "冰店", "便當", "理髮", "書局", "茶行", "米粉湯", "牙醫", "洗衣", "麵包", "電器行", "鐘錶", "中藥行"]

var speed := 0.0
var lane_x := LANE * 0.5 - 0.37   # 駕駛眼睛的橫向位置：靠右行駛、左駕（駕駛座在車子左半邊）
var eye_h := 1.2            # 眼睛離路面高度
var mountain := 0.0         # 新路段是山路的機率（0 城鎮～1 山路）
var traffic_on := true
var travelled := 0.0        # 沿路徑走了多遠
var heading := 0.0          # 目前前進方向（弧度，往右為正）
var car_yaw := 0.0          # 車頭相對路的偏角（往右為正；換車道時）

var world: Node3D           # 跟著路徑反向移動的世界
var far: Node3D             # 遠山（只跟著轉向）
var segs: Array = []        # {node, s0, k, hill, cross}
var traffic: Array = []     # {node, s, x, v, on}
var rng := RandomNumberGenerator.new()
var _end_s := 0.0
var _end_p := Vector3.ZERO
var _end_th := 0.0
var _block := 0
var _block_hill := false
var _k_target := 0.0
var _k := 0.0
var _town_count := 0
var _traffic_t := 1.0
var _mc := {}
var _sts := {}
var _cur: Dictionary
var _mobile := false
var _env_prev := {}
var _font: Font


# ======================================================================
# 建立 / 環境
# ======================================================================

func build(head: Vector3, yaw: float, seed_v := -1) -> void:
	_mobile = OS.has_feature("android") or OS.has_feature("mobile") or OS.has_feature("web")
	rng.seed = seed_v if seed_v >= 0 else int(Time.get_ticks_usec())
	_font = load("res://assets/fonts/ui_font.tres") if ResourceLoader.exists("res://assets/fonts/ui_font.tres") else null
	global_position = Vector3(head.x, head.y - eye_h, head.z)
	rotation = Vector3(0, yaw, 0)
	world = Node3D.new()
	add_child(world)
	far = Node3D.new()
	add_child(far)
	_far_mountains()
	_block = 3
	_block_hill = rng.randf() < mountain
	while _end_s < AHEAD + SEG:
		_append_seg()
	_update_world()


func _exit_tree() -> void:
	restore_env()


## 天空（Poly Haven HDRI）、霧、陽光陰影；清除時自動還原
func setup_env(env_node: Node) -> void:
	if env_node == null:
		return
	env_node.outdoor(true)
	_env_prev = {"node": env_node}


func restore_env() -> void:
	if _env_prev.is_empty():
		return
	if is_instance_valid(_env_prev.node):
		_env_prev.node.outdoor(false)
	_env_prev = {}


# ======================================================================
# 路徑幾何
# ======================================================================

## 段落本地：弧長 u、橫向 x、高度 y -> 本地座標
static func arc(k: float, u: float, x: float, y := 0.0) -> Vector3:
	var phi := k * u
	var c: Vector3
	if absf(k) < 1e-5:
		c = Vector3(0, 0, -u)
	else:
		c = Vector3((1.0 - cos(phi)) / k, 0, -sin(phi) / k)
	return c + Vector3(cos(phi), 0, sin(phi)) * x + Vector3(0, y, 0)


static func arc_xf(k: float, u: float, x: float, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -k * u), arc(k, u, x, y))


func _seg_at(s: float) -> Dictionary:
	for g in segs:
		if s >= g.s0 and s < g.s0 + SEG:
			return g
	return {}


## 路徑上 s 處、橫向 x、高度 y 的變換（world 節點座標）
func frame_at(s: float, x: float, y := 0.0) -> Transform3D:
	var g := _seg_at(s)
	if g.is_empty():
		g = segs[segs.size() - 1] if s >= _end_s - SEG else segs[0]
	return (g.node as Node3D).transform * arc_xf(g.k, s - g.s0, x, y)


func is_hill_at(s: float) -> bool:
	var g := _seg_at(s)
	return not g.is_empty() and g.hill


func curvature_at(s: float) -> float:
	var g := _seg_at(s)
	return 0.0 if g.is_empty() else g.k


func _update_world() -> void:
	var f := frame_at(travelled, lane_x, 0.0) * Transform3D(Basis(Vector3.UP, -car_yaw), Vector3.ZERO)
	world.transform = f.affine_inverse()
	heading = -world.transform.basis.get_euler().y
	far.rotation.y = world.transform.basis.get_euler().y
	if not _env_prev.is_empty() and is_instance_valid(_env_prev.node):
		_env_prev.node.env.sky_rotation = Vector3(0, far.rotation.y + rotation.y, 0)


# ======================================================================
# 材質
# ======================================================================

func _tex(name: String, sc: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var d := "res://assets/tex/%s_diff.jpg" % name
	if ResourceLoader.exists(d):
		m.albedo_texture = load(d)
		if not _mobile and ResourceLoader.exists("res://assets/tex/%s_nor.jpg" % name):
			m.normal_enabled = true
			m.normal_texture = load("res://assets/tex/%s_nor.jpg" % name)
		if ResourceLoader.exists("res://assets/tex/%s_rough.jpg" % name):
			m.roughness_texture = load("res://assets/tex/%s_rough.jpg" % name)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * sc
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## 材質鍵：tex:名稱:縮放:#色　col:#色:粗糙:金屬　lit:#色:亮度　glass
func _mat(key: String) -> Material:
	if _mc.has(key):
		return _mc[key]
	var p := key.split(":")
	var m: StandardMaterial3D
	match p[0]:
		"tex":
			m = _tex(p[1], float(p[2]), Color.html(p[3]) if p.size() > 3 else Color.WHITE)
		"col":
			m = StandardMaterial3D.new()
			m.albedo_color = Color.html(p[1])
			m.roughness = float(p[2]) if p.size() > 2 else 0.8
			m.metallic = float(p[3]) if p.size() > 3 else 0.0
		"lit":
			m = StandardMaterial3D.new()
			m.albedo_color = Color.html(p[1])
			m.emission_enabled = true
			m.emission = Color.html(p[1])
			m.emission_energy_multiplier = float(p[2]) if p.size() > 2 else 1.0
		"glass":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.16, 0.2, 0.24)
			m.roughness = 0.06
			m.metallic = 0.7
			m.metallic_specular = 0.9
		_:
			m = StandardMaterial3D.new()
	_mc[key] = m
	return m


# ======================================================================
# 幾何累積（同一段依材質合併）
# ======================================================================

## 每種材質一個累積器（只放頂點＋法線；材質都用三面投影不需要 UV）。
## 不用 SurfaceTool.append_from：它每次都要從顯示卡讀回網格，Quest 上一段路要上百毫秒 → 開車卡頓。
class Acc:
	var v := PackedVector3Array()
	var n := PackedVector3Array()


func _st(mk: String) -> Acc:
	if not _sts.has(mk):
		_sts[mk] = Acc.new()
	return _sts[mk]


var _proto := {}


## 形狀的原型頂點（展開成三角形清單，只算一次）
func _proto_of(pm: PrimitiveMesh) -> Array:
	var pr: Array = _proto.get(pm, [])
	if pr.is_empty():
		var arr := pm.get_mesh_arrays()
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		if ii.is_empty():
			ov = vv
			on = nn
		else:
			ov.resize(ii.size())
			on.resize(ii.size())
			for k in ii.size():
				ov[k] = vv[ii[k]]
				on[k] = nn[ii[k]]
		pr = [ov, on]
		_proto[pm] = pr
	return pr


func _append_prim(mk: String, pm: PrimitiveMesh, xf: Transform3D) -> void:
	var pr := _proto_of(pm)
	var pv: PackedVector3Array = pr[0]
	var pn: PackedVector3Array = pr[1]
	var a := _st(mk)
	var nb := xf.basis.inverse().transposed()
	var base := a.v.size()
	a.v.resize(base + pv.size())
	a.n.resize(base + pv.size())
	for k in pv.size():
		a.v[base + k] = xf * pv[k]
		a.n[base + k] = (nb * pn[k]).normalized()


var _box_mesh: BoxMesh
var _cyl_mesh: CylinderMesh
var _cyl_low: CylinderMesh
var _cone_mesh: CylinderMesh
var _sph_mesh: SphereMesh


func _box(mk: String, size: Vector3, xf: Transform3D) -> void:
	if _box_mesh == null:
		_box_mesh = BoxMesh.new()
	_append_prim(mk, _box_mesh, xf * Transform3D(Basis.from_scale(size), Vector3.ZERO))


## 在 xf 座標系中，以 (a0..a1, y0..y1, b0..b1) 範圍放一塊
func _blk(mk: String, xf: Transform3D, a0: float, a1: float, y0: float, y1: float, b0: float, b1: float) -> void:
	_box(mk, Vector3(absf(a1 - a0), absf(y1 - y0), absf(b1 - b0)), xf * Transform3D(Basis(), Vector3((a0 + a1) * 0.5, (y0 + y1) * 0.5, (b0 + b1) * 0.5)))


func _cyl(mk: String, r: float, h: float, xf: Transform3D, low := false, cone := false) -> void:
	var cm: CylinderMesh
	if cone:
		if _cone_mesh == null:
			_cone_mesh = CylinderMesh.new()
			_cone_mesh.top_radius = 1.25
			_cone_mesh.bottom_radius = 1.0
			_cone_mesh.height = 1.0
			_cone_mesh.radial_segments = 14
			_cone_mesh.rings = 1
		cm = _cone_mesh
	elif low:
		if _cyl_low == null:
			_cyl_low = CylinderMesh.new()
			_cyl_low.top_radius = 1.0
			_cyl_low.bottom_radius = 1.0
			_cyl_low.height = 1.0
			_cyl_low.radial_segments = 8
			_cyl_low.rings = 1
		cm = _cyl_low
	else:
		if _cyl_mesh == null:
			_cyl_mesh = CylinderMesh.new()
			_cyl_mesh.top_radius = 1.0
			_cyl_mesh.bottom_radius = 1.0
			_cyl_mesh.height = 1.0
			_cyl_mesh.radial_segments = 20
			_cyl_mesh.rings = 1
		cm = _cyl_mesh
	_append_prim(mk, cm, xf * Transform3D(Basis.from_scale(Vector3(r, h, r)), Vector3(0, h * 0.5, 0)))




func _sph(mk: String, r: Vector3, xf: Transform3D) -> void:
	if _sph_mesh == null:
		_sph_mesh = SphereMesh.new()
		_sph_mesh.radius = 1.0
		_sph_mesh.height = 2.0
		_sph_mesh.radial_segments = 14
		_sph_mesh.rings = 8
	_append_prim(mk, _sph_mesh, xf * Transform3D(Basis.from_scale(r), Vector3.ZERO))


## 三角形：讓正面朝 face 方向（Godot 正面為順時針）
func _tri(st: Acc, a: Vector3, b: Vector3, c: Vector3, face: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.dot(face) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	var nn := -n.normalized()
	st.v.append(a)
	st.v.append(b)
	st.v.append(c)
	st.n.append(nn)
	st.n.append(nn)
	st.n.append(nn)


## 沿著段落的帶狀面：橫向 xa→xb、高度 ya→yb；face_up=true 朝上，否則朝向 face_side（+1 右、-1 左）
func _strip(mk: String, xa: float, ya: float, xb: float, yb: float, u0 := 0.0, u1 := SEG, face_up := true, face_side := 0.0, step := 1.5) -> void:
	var k: float = _cur.k
	var st := _st(mk)
	var n := maxi(1, int(ceil((u1 - u0) / step)))
	for i in n:
		var ua := lerpf(u0, u1, float(i) / n)
		var ub := lerpf(u0, u1, float(i + 1) / n)
		var p1 := arc(k, ua, xa, ya)
		var p2 := arc(k, ua, xb, yb)
		var p3 := arc(k, ub, xb, yb)
		var p4 := arc(k, ub, xa, ya)
		var face := Vector3.UP
		if not face_up:
			var phi := k * (ua + ub) * 0.5
			face = Vector3(cos(phi), 0, sin(phi)) * face_side
		_tri(st, p1, p2, p3, face)
		_tri(st, p1, p3, p4, face)


func _commit() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var idx := 0
	for mk in _sts:
		var a: Acc = _sts[mk]
		if a.v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a.v
		arr[Mesh.ARRAY_NORMAL] = a.n
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(idx, _mat(mk))
		idx += 1
	_sts = {}
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


# ======================================================================
# 段落產生
# ======================================================================

func _append_seg() -> void:
	if _block <= 0:
		_block_hill = rng.randf() < mountain
		_block = rng.randi_range(5, 9) if _block_hill else rng.randi_range(4, 7)
		_k_target = 0.0
	_block -= 1
	if _block_hill:
		if rng.randf() < 0.35 or absf(_k - _k_target) < 0.002:
			_k_target = rng.randf_range(1.0 / 70.0, 1.0 / 32.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		_k = move_toward(_k, _k_target, 0.012)
	else:
		_k = move_toward(_k, 0.0, 0.02)
	var g := {"s0": _end_s, "k": _k, "hill": _block_hill}
	var node := Node3D.new()
	world.add_child(node)
	node.transform = Transform3D(Basis(Vector3.UP, -_end_th), _end_p)
	g.node = node
	_cur = g
	_sts = {}
	var town := not _block_hill and absf(_k) < 0.004
	var cross := false
	if town:
		_town_count += 1
		cross = _town_count % 6 == 0
	g.cross = cross
	g.hill = not town
	_road(town, cross)
	await _pause()
	if not town:
		_hill_side(1)
		await _pause()
		_hill_side(-1)
		await _pause()
	elif cross:
		_crossing()
	else:
		for side in [-1, 1]:
			_sidewalk(side)
			await _pause()
			var u := 0.0
			while u < SEG - 2.5:
				var w := minf(rng.randf_range(4.0, 6.2), SEG - u)
				if SEG - (u + w) < 2.5:
					w = SEG - u
				_building(side, u + w * 0.5, w)
				await _pause()
				u += w
	var mi := _commit()
	node.add_child(mi)
	segs.append(g)
	_end_p = node.transform * arc(_k, SEG, 0)
	_end_th += _k * SEG
	_end_s += SEG


func _road(town: bool, cross: bool) -> void:
	var half := EDGE if town else LANE + 0.9
	_strip("tex:asphalt:0.18", -half, 0, half, 0)
	for x in [-0.09, 0.09]:
		_strip("col:#e8c440:0.6", x - 0.05, 0.006, x + 0.05, 0.006)
	for side in [-1, 1]:
		if town:
			_strip("col:#e8e8e4:0.6", side * LANE - 0.05, 0.006, side * LANE + 0.05, 0.006, 0.0 if not cross else 3.6, SEG if not cross else SEG - 3.6)
			if cross:
				continue
		_strip("col:#e8e8e4:0.6", side * (half - 0.25) - 0.06, 0.006, side * (half - 0.25) + 0.06, 0.006)
	if cross:
		for i in 12:
			var x := -EDGE + 0.4 + i * 0.8
			_strip("col:#ececec:0.6", x, 0.007, x + 0.45, 0.007, 0.6, 3.4)
			_strip("col:#ececec:0.6", x, 0.007, x + 0.45, 0.007, SEG - 3.4, SEG - 0.6)


func _sidewalk(side: int) -> void:
	var s := float(side)
	_strip("tex:concrete:0.5", s * EDGE, 0, s * EDGE, CURB_H, 0, SEG, false, -s)
	_strip("tex:concrete:0.5", s * EDGE, CURB_H, s * (EDGE + 0.25), CURB_H)
	_strip("tex:pavers:0.55", s * (EDGE + 0.25), CURB_H, s * (FACADE + ARCADE + 0.2), CURB_H)
	if rng.randf() < 0.4:
		_strip("col:#b8322a:0.6", s * (EDGE - 0.18), 0.007, s * (EDGE - 0.06), 0.007)
	if rng.randf() < 0.55:
		_photo_tree(rng.randf_range(1.5, SEG - 1.5), s * (EDGE + 0.7), CURB_H, rng.randf_range(5.5, 7.5))
	if side == 1 and int(_cur.s0 / SEG) % 3 == 0:
		_model("utility_pole", 0, 9.5, arc_xf(_cur.k, 4.0, s * (EDGE + 0.45), CURB_H), 70.0)
	if rng.randf() < 0.3:
		var car: String = ["car_white", "car_silver", "sedan", "van"][rng.randi() % 4]
		_model(car, 4.4, 0, arc_xf(_cur.k, rng.randf_range(3, SEG - 3), s * (EDGE - 0.85), 0) * Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3.ZERO), 60.0)


# ---------------- 透天厝（騎樓店屋） ----------------

func _building(side: int, uc: float, w: float) -> void:
	var s := float(side)
	var k: float = _cur.k
	var c := arc(k, uc, s * FACADE)
	var out := Vector3(cos(k * uc), 0, sin(k * uc)) * s
	var bz := out.cross(Vector3.UP)
	var B := Transform3D(Basis(out, Vector3.UP, bz), c)      # a=往外, y=上, b=沿路
	var floors := rng.randi_range(3, 5)
	var GF := 3.5
	var FH := 3.1
	var H := GF + (floors - 1) * FH
	var hw := w * 0.5 - 0.02
	var tints := ["#f2ede4", "#d9d6cf", "#e8d8c4", "#cfd8dc", "#e4dccf", "#c9c0b4", "#efe6d6", "#d7cdbf"]
	var tile: String = "tex:facade_tile:0.9:" + tints[rng.randi() % tints.size()]
	var plaster := "tex:plaster:0.6:#e6e2da"
	_blk(tile, B, 0.0, 10.0, GF, H, -hw, hw)
	_blk(plaster, B, 0.0, ARCADE + 0.1, GF - 0.18, GF, -hw, hw)
	for b in [-hw + 0.22, hw - 0.22]:
		_blk(plaster, B, 0.05, 0.5, CURB_H, GF - 0.18, b - 0.22, b + 0.22)
		_blk("tex:concrete:0.8:#9a958c", B, 0.04, 0.51, CURB_H, CURB_H + 0.3, b - 0.23, b + 0.23)
	_blk(plaster, B, ARCADE, 10.0, CURB_H, GF, -hw, -hw + 0.12)
	_blk(plaster, B, ARCADE, 10.0, CURB_H, GF, hw - 0.12, hw)
	var kind := rng.randf()
	var sw := hw - 0.15
	if kind < 0.3:
		_blk("tex:shutter:1.0:#c9ccce", B, ARCADE, ARCADE + 0.08, CURB_H, GF - 0.25, -sw, sw)
		_blk("col:#7d8186:0.5:0.6", B, ARCADE - 0.05, ARCADE + 0.1, GF - 0.55, GF - 0.18, -sw, sw)
	else:
		var warm: String = ["lit:#fff1d6:0.9", "lit:#f4f8ff:1.0", "lit:#ffe7c2:0.8"][rng.randi() % 3]
		_blk(warm, B, 8.0, 8.1, CURB_H, GF, -sw, sw)
		_blk("tex:pavers:0.9:#b8b2a8", B, ARCADE, 8.0, CURB_H, CURB_H + 0.01, -sw, sw)
		_blk("lit:#ffffff:2.0", B, ARCADE + 1.0, 7.5, GF - 0.2, GF - 0.15, -0.15, 0.15)
		_blk("col:#3b3733:0.9", B, ARCADE, 8.0, GF - 0.15, GF, -sw, sw)
		for i in rng.randi_range(2, 4):
			var b0 := rng.randf_range(-sw + 0.2, sw - 1.0)
			var pc: String = ["col:#d6d0c6:0.6", "col:#8a9aa6:0.4:0.4", "col:#b0352e:0.6", "col:#2f5f8a:0.6"][rng.randi() % 4]
			_blk(pc, B, rng.randf_range(4.0, 7.2), 7.9, CURB_H, CURB_H + rng.randf_range(0.9, 1.9), b0, b0 + rng.randf_range(0.6, 1.2))
		if kind > 0.65:
			_blk("glass", B, ARCADE, ARCADE + 0.03, CURB_H, GF - 0.3, -sw, sw)
			for b in [-sw, -sw * 0.33, sw * 0.33, sw]:
				_blk("col:#b9bdc1:0.35:0.7", B, ARCADE - 0.02, ARCADE + 0.05, CURB_H, GF - 0.3, b - 0.03, b + 0.03)
		else:
			_blk("tex:shutter:1.0:#c9ccce", B, ARCADE, ARCADE + 0.08, GF - 1.1, GF - 0.25, -sw, sw)
	# 騎樓上方橫式燈箱招牌
	var shop: String = SHOPS[rng.randi() % SHOPS.size()]
	var bc: Color = [Color(0.78, 0.12, 0.12), Color(0.1, 0.32, 0.68), Color(0.96, 0.96, 0.94), Color(0.95, 0.72, 0.08), Color(0.08, 0.5, 0.3), Color(0.55, 0.12, 0.45)][rng.randi() % 6]
	var light_text := bc.get_luminance() < 0.6
	_blk("lit:#%s:0.55" % bc.to_html(false), B, -0.22, -0.02, GF + 0.15, GF + 0.95, -hw + 0.1, hw - 0.1)
	_blk("col:#6c6f72:0.4:0.6", B, -0.24, -0.02, GF + 0.12, GF + 0.15, -hw + 0.1, hw - 0.1)
	_label(shop, B * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-0.235, GF + 0.55, 0)), 0.0065, Color(1, 1, 1) if light_text else Color(0.12, 0.1, 0.1))
	# 直式招牌（凸出立面）
	if rng.randf() < 0.65:
		var vc: Color = [Color(0.85, 0.15, 0.12), Color(0.96, 0.96, 0.94), Color(0.98, 0.78, 0.1), Color(0.1, 0.35, 0.75)][rng.randi() % 4]
		var vb := rng.randf_range(-hw + 0.5, hw - 0.5)
		var vy := GF + 1.2
		var vh := minf(2.8, H - vy - 0.3)
		_blk("lit:#%s:0.6" % vc.to_html(false), B, -1.05, -0.15, vy, vy + vh, vb - 0.09, vb + 0.09)
		_blk("col:#55585b:0.4:0.6", B, -0.15, 0.0, vy + 0.2, vy + 0.28, vb - 0.03, vb + 0.03)
		var vt := ""
		var nm: String = SHOPS[rng.randi() % SHOPS.size()]
		for i in nm.length():
			vt += nm[i] + ("\n" if i < nm.length() - 1 else "")
		var tc := Color(1, 1, 1) if vc.get_luminance() < 0.6 else Color(0.12, 0.1, 0.1)
		var px := minf(0.0058, vh / (nm.length() * 110.0))
		for face in [1.0, -1.0]:
			_label(vt, B * Transform3D(Basis(Vector3.UP, 0.0 if face > 0 else PI), Vector3(-0.6, vy + vh * 0.5, vb + 0.095 * face)), px, tc)
	# 每層：鋁窗＋鐵窗或陽台、冷氣
	for f in range(1, floors):
		var fy := GF + (f - 1) * FH
		var ww := minf(w * 0.62, 3.2)
		var wy0 := fy + 0.95
		var wy1 := fy + 2.45
		_blk("glass", B, -0.03, 0.0, wy0, wy1, -ww * 0.5, ww * 0.5)
		var frame := "col:#b5b9bc:0.35:0.7"
		_blk(frame, B, -0.06, 0.0, wy0 - 0.05, wy0, -ww * 0.5 - 0.05, ww * 0.5 + 0.05)
		_blk(frame, B, -0.06, 0.0, wy1, wy1 + 0.05, -ww * 0.5 - 0.05, ww * 0.5 + 0.05)
		for b in [-ww * 0.5, 0.0, ww * 0.5]:
			_blk(frame, B, -0.06, 0.0, wy0, wy1, b - 0.03, b + 0.03)
		var r := rng.randf()
		if r < 0.6:
			var gm: String = ["col:#5b5f63:0.5:0.6", "col:#e8e8e6:0.5:0.3", "col:#3f5e4c:0.5:0.4"][rng.randi() % 3]
			var d := 0.42
			_blk(gm, B, -d, -0.02, wy0 - 0.12, wy0 - 0.08, -ww * 0.5 - 0.1, ww * 0.5 + 0.1)
			_blk(gm, B, -d, -0.02, wy1 + 0.08, wy1 + 0.12, -ww * 0.5 - 0.1, ww * 0.5 + 0.1)
			var nb := int(ww / 0.13)
			for i in nb + 1:
				var b := -ww * 0.5 - 0.1 + (ww + 0.2) * i / nb
				_blk(gm, B, -d - 0.015, -d + 0.015, wy0 - 0.08, wy1 + 0.08, b - 0.012, b + 0.012)
			for yy in [wy0 + 0.5, wy0 + 1.0]:
				_blk(gm, B, -d - 0.02, -d + 0.02, yy - 0.012, yy + 0.012, -ww * 0.5 - 0.1, ww * 0.5 + 0.1)
		elif r < 0.85:
			_blk(plaster, B, -0.9, 0.0, fy, fy + 0.15, -hw + 0.1, hw - 0.1)
			_blk("col:#d8d8d4:0.5:0.4", B, -0.9, -0.86, fy + 0.95, fy + 1.0, -hw + 0.1, hw - 0.1)
			var nb := int((hw * 2 - 0.2) / 0.12)
			for i in nb + 1:
				var b := -hw + 0.1 + (hw * 2 - 0.2) * i / nb
				_cyl("col:#d8d8d4:0.5:0.4", 0.012, 0.8, B * Transform3D(Basis(), Vector3(-0.88, fy + 0.15, b)), true)
			for i in rng.randi_range(1, 3):
				var pb := rng.randf_range(-hw + 0.4, hw - 0.4)
				_cyl("col:#8a4b32:0.8", 0.16, 0.3, B * Transform3D(Basis(), Vector3(-0.55, fy + 0.15, pb)), true, true)
				_sph("col:#3f6b34:0.9", Vector3(0.28, 0.32, 0.28), B * Transform3D(Basis(), Vector3(-0.55, fy + 0.72, pb)))
		if rng.randf() < 0.55:
			var ab := (ww * 0.5 + 0.55) * (1.0 if rng.randf() < 0.5 else -1.0)
			if absf(ab) < hw - 0.4:
				_model("ph_aircon", 0.85, 0, B * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.32, fy + 0.4, ab)), 45.0)
	# 女兒牆、水塔或頂樓鐵皮加蓋
	_blk(tile, B, 0.0, 0.2, H, H + 1.0, -hw, hw)
	if rng.randf() < 0.45:
		var roof_c: String = ["#5d7fa8", "#d9dadb", "#8a8f94", "#b65e44"][rng.randi() % 4]
		_blk("tex:shutter:0.7:" + roof_c, B, 2.0, 9.5, H, H + 2.6, -hw + 0.3, hw - 0.3)
		_box("tex:shutter:0.7:" + roof_c, Vector3(8.2, 0.08, hw * 2 - 0.2), B * Transform3D(Basis(Vector3.BACK, 0.12), Vector3(5.75, H + 2.85, 0)))
	else:
		_model("water_tank", 0, 1.6, B * Transform3D(Basis(), Vector3(3.5, H, rng.randf_range(-hw + 1, hw - 1))), 90.0)
	# 騎樓前斜放一排機車
	if rng.randf() < 0.75:
		var n := rng.randi_range(2, 4)
		var b0 := rng.randf_range(-hw + 0.4, hw - 0.4 - n * 0.75)
		for i in n:
			var ang := deg_to_rad(rng.randf_range(55, 75))
			var tc: Color = [Color(0.92, 0.92, 0.92), Color(0.8, 0.18, 0.16), Color(0.2, 0.28, 0.5), Color(0.15, 0.15, 0.16), Color(0.7, 0.78, 0.82)][rng.randi() % 5]
			_model("scooter_parked", 1.85, 0, B * Transform3D(Basis(Vector3.UP, ang + PI / 2), Vector3(-0.9, CURB_H, b0 + i * 0.78)), 40.0, tc)


# ---------------- 路口 ----------------

func _crossing() -> void:
	var k: float = _cur.k
	for side in [-1, 1]:
		var s := float(side)
		_strip("tex:concrete:0.5", s * EDGE, 0, s * EDGE, CURB_H, 0, 0.6, false, -s)
		_strip("tex:pavers:0.55", s * EDGE, CURB_H, s * (FACADE + ARCADE), CURB_H, 0, 0.6)
		_strip("tex:concrete:0.5", s * EDGE, 0, s * EDGE, CURB_H, SEG - 0.6, SEG, false, -s)
		_strip("tex:pavers:0.55", s * EDGE, CURB_H, s * (FACADE + ARCADE), CURB_H, SEG - 0.6, SEG)
		_strip("tex:asphalt:0.18", s * EDGE, 0, s * 60.0, 0, 0.6, SEG - 0.6)
		_strip("col:#e8c440:0.6", s * EDGE, 0.006, s * 60.0, 0.006, SEG * 0.5 - 0.14, SEG * 0.5 - 0.04)
		_strip("col:#e8c440:0.6", s * EDGE, 0.006, s * 60.0, 0.006, SEG * 0.5 + 0.04, SEG * 0.5 + 0.14)
	_model("traffic_light", 0, 5.5, arc_xf(k, 0.3, EDGE + 0.4, CURB_H), 90.0)
	_model("traffic_light", 0, 5.5, arc_xf(k, SEG - 0.3, -(EDGE + 0.4), CURB_H) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 90.0)


# ---------------- 山路 ----------------

func _hill_side(side: int) -> void:
	var half := LANE + 0.9
	var k: float = _cur.k
	if side < 0:
		# 左：混凝土排水溝＋岩石山壁＋上方草坡與樹林
		_strip("tex:concrete:0.5", -half, 0, -half - 0.5, -0.25)
		_strip("tex:concrete:0.5", -half - 0.5, -0.25, -half - 0.8, 0.1)
		_strip("tex:cliff:0.12:#a39d92", -half - 0.8, 0.1, -half - 6.0, 7.5, 0, SEG, true, 0, 1.0)
		_strip("tex:grass:0.25:#9fb58a", -half - 6.0, 7.5, -half - 30.0, 13.0, 0, SEG, true, 0, 2.0)
		for i in rng.randi_range(2, 4):
			var x := -half - rng.randf_range(6.5, 14.0)
			_photo_tree(rng.randf_range(0.5, SEG - 0.5), x, 7.5 + (absf(x) - half - 6.0) * 0.23 - 0.2, rng.randf_range(7, 11))
	else:
		# 右：路肩、鋼板護欄、往下的草坡、檳榔樹
		_strip("tex:grass:0.25:#a7b98e", half, 0, half + 1.0, -0.05)
		var gx := half + 0.45
		var u := 0.0
		while u <= SEG - 0.1:
			_cyl("col:#9a9ea2:0.5:0.6", 0.05, 0.75, arc_xf(k, u, gx + 0.1, 0), true)
			u += 2.0
		_strip("col:#d9dcdf:0.35:0.7", gx, 0.45, gx, 0.75, 0, SEG, false, -1.0)
		_strip("col:#d9dcdf:0.35:0.7", gx, 0.75, gx + 0.08, 0.75)
		_strip("tex:grass:0.25:#93ab7a", half + 1.0, -0.05, half + 22.0, -9.0, 0, SEG, true, 0, 2.0)
		if rng.randf() < 0.8:
			for i in rng.randi_range(1, 3):
				var x := half + rng.randf_range(2.0, 9.0)
				var y := -0.05 - (x - half - 1.0) * 0.43
				_model("tree_palm", 0, rng.randf_range(7.0, 10.0), arc_xf(k, rng.randf_range(0.5, SEG - 0.5), x, y) * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3.ZERO), 75.0)
		for i in 2:
			var x := half + rng.randf_range(9.0, 18.0)
			_photo_tree(rng.randf_range(0.5, SEG - 0.5), x, -0.05 - (x - half - 1.0) * 0.43, rng.randf_range(7, 10))


# ---------------- 遠山（環狀地形，只跟著轉向） ----------------

func _far_mountains() -> void:
	far.add_child(far_mountains(rng.randi()))


## 環狀遠山地形（220～800 公尺），給街景與飛行共用
static func far_mountains(seed_v: int, base_r := 220.0, scale_h := 1.0) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.9
	noise.fractal_octaves = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NA := 160
	var radii := []
	for r0 in [1.0, 1.36, 1.82, 2.36, 2.95, 3.64]:
		radii.append(base_r * r0)
	var verts := []
	for ri in radii.size():
		var row := []
		for ai in NA + 1:
			var a := TAU * ai / NA
			var dir := Vector3(sin(a), 0, -cos(a))
			var r: float = radii[ri]
			var hn := noise.get_noise_2d(cos(a) * 3.0 + ri * 0.35, sin(a) * 3.0 + ri * 0.35) * 0.5 + 0.5
			var h := 0.0
			if ri > 0:
				h = (pow(hn, 1.6) * (60.0 + ri * 45.0) + ri * 12.0) * scale_h
			row.append(dir * r + Vector3(0, h - 3.0, 0))
		verts.append(row)
	for ri in radii.size() - 1:
		for ai in NA:
			var a: Vector3 = verts[ri][ai]
			var b: Vector3 = verts[ri][ai + 1]
			var c: Vector3 = verts[ri + 1][ai + 1]
			var d: Vector3 = verts[ri + 1][ai]
			for t in [[a, b, c], [a, c, d]]:
				var p0: Vector3 = t[0]
				var p1: Vector3 = t[1]
				var p2: Vector3 = t[2]
				var cr := (p1 - p0).cross(p2 - p0)
				if cr.y > 0:          # 正面朝上（順時針）
					var tmp := p1
					p1 = p2
					p2 = tmp
				var n := -((p1 - p0).cross(p2 - p0)).normalized()
				for v in [p0, p1, p2]:
					var hh: float = (v as Vector3).y
					st.set_color(Color(0.17, 0.29, 0.16).lerp(Color(0.27, 0.37, 0.24), clampf(hh / 250.0, 0, 1)))
					st.set_normal(n)
					st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	if ResourceLoader.exists("res://assets/tex/grass_diff.jpg"):
		m.albedo_texture = load("res://assets/tex/grass_diff.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.04
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ---------------- 模型、照片樹、文字 ----------------

func _model(name: String, length: float, height: float, xf: Transform3D, vis := 60.0, tint := Color(-1, 0, 0)) -> Node3D:
	var n := Models.make(name, length, height)
	if n == null:
		return null
	_cur.node.add_child(n)
	n.transform = xf
	for mi in Models._meshes(n):
		(mi as GeometryInstance3D).visibility_range_end = vis
		(mi as GeometryInstance3D).visibility_range_end_margin = 4.0
		if _mobile and vis < 50.0:
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint.r >= 0.0:
		Models.tint(n, tint)
	return n


var _tree_mats := []


func _photo_tree(u: float, x: float, y: float, h: float) -> void:
	if _tree_mats.is_empty():
		for nm in ["tree_a", "tree_b"]:
			var tp := "res://assets/tex/%s_0.png" % nm
			if not ResourceLoader.exists(tp):
				continue
			var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tex/%s.json" % nm))
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(tp)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.45
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.95
			m.backlight_enabled = true
			m.backlight = Color(0.35, 0.4, 0.25)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_tree_mats.append([m, float(meta.get("aspect_0", 1.0)) if typeof(meta) == TYPE_DICTIONARY else 1.0])
	if _tree_mats.is_empty():
		return
	var pick: Array = _tree_mats[rng.randi() % _tree_mats.size()]
	var w := h * float(pick[1])
	var root := Node3D.new()
	_cur.node.add_child(root)
	root.transform = arc_xf(_cur.k, u, x, y) * Transform3D(Basis(Vector3.UP, rng.randf() * PI), Vector3.ZERO)
	for ang in [0.0, PI * 0.5]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w, h)
		q.mesh = qm
		q.material_override = pick[0]
		q.position = Vector3(0, h * 0.5, 0)
		q.rotation.y = ang
		q.visibility_range_end = 90.0
		root.add_child(q)


func _label(text: String, xf: Transform3D, px: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 110
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 0
	l.double_sided = false
	l.shaded = false
	l.line_spacing = -10
	l.visibility_range_end = 55.0
	if _font:
		l.font = _font
	_cur.node.add_child(l)
	l.transform = xf
	return l


# ======================================================================
# 車流
# ======================================================================

func _spawn_traffic() -> void:
	if not traffic_on or traffic.size() >= 6:
		return
	var oncoming := rng.randf() < 0.7
	var kinds := ["car_white", "car_silver", "car_red", "sedan", "van", "bus", "scooter", "scooter"]
	var name: String = kinds[rng.randi() % kinds.size()]
	var lens := {"bus": 11.0, "van": 4.8, "scooter": 1.9}
	var s := travelled + AHEAD - 6.0
	var v := -rng.randf_range(8.0, 13.0)
	var x := -LANE * 0.5
	if not oncoming:
		s = travelled + rng.randf_range(30.0, 55.0)
		v = rng.randf_range(4.0, 7.0)
		x = LANE * 0.5
		if name != "scooter" or absf(lane_x - x) < 1.0 and name != "scooter":
			return          # 同向只放機車（不擋住自己的車道）
	var hill := is_hill_at(s)
	if name == "scooter":
		if hill:
			x = (LANE * 0.8) * (1.0 if not oncoming else -1.0)
		else:
			x = (LANE + MOTO * 0.5) * (1.0 if not oncoming else -1.0)
	var n := Models.make(name, lens.get(name, 4.5))
	if n == null:
		return
	world.add_child(n)
	traffic.append({"node": n, "s": s, "x": x, "v": v, "on": oncoming})


func _move_traffic(dt: float) -> void:
	_traffic_t -= dt
	if _traffic_t <= 0:
		_traffic_t = rng.randf_range(1.5, 4.0)
		_spawn_traffic()
	for i in range(traffic.size() - 1, -1, -1):
		var t: Dictionary = traffic[i]
		t.s += t.v * dt
		if t.s < travelled - BEHIND or t.s > _end_s - 1.0:
			(t.node as Node3D).queue_free()
			traffic.remove_at(i)
			continue
		var xf := frame_at(t.s, t.x, 0)
		if t.on:
			xf = xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		(t.node as Node3D).transform = xf


# ======================================================================
# 每格
# ======================================================================

## 分幀產生：一段路拆成好幾幀做（每幀最多一棟房子／一側路邊），避免開車時一頓一頓
var _slicing := false
var _gen_busy := false


func _pause() -> void:
	if _slicing and is_inside_tree():
		await get_tree().process_frame


func _gen_async() -> void:
	_gen_busy = true
	_slicing = true
	await _append_seg()
	if not is_instance_valid(self):
		return
	_slicing = false
	_gen_busy = false


func _process(dt: float) -> void:
	if world == null:
		return
	travelled += speed * dt
	if not _gen_busy and _end_s < travelled + AHEAD:
		_gen_async()
	while segs.size() > 2 and segs[0].s0 + SEG < travelled - BEHIND:
		(segs[0].node as Node3D).queue_free()
		segs.pop_front()
	_move_traffic(dt)
	_update_world()


## 在前方 dist 公尺處的路旁立一支交通標誌（圖片外圍白色已去背）
func plant_sign(tex: Texture2D, dist: float) -> Node3D:
	var s := travelled + dist
	var g := _seg_at(s)
	if g.is_empty():
		return null
	var hill: bool = g.hill
	var x := (LANE + 1.35) if hill else (EDGE + 0.45)
	var y := 0.0 if hill else CURB_H
	var n := Node3D.new()
	(g.node as Node3D).add_child(n)
	n.transform = arc_xf(g.k, s - g.s0, x, y) * Transform3D(Basis(Vector3.UP, -0.3), Vector3.ZERO)
	var asp := float(tex.get_width()) / maxf(tex.get_height(), 1) if tex else 1.0
	var sz := Vector2(0.9 * asp, 0.9)
	if asp > 1.0:
		sz = Vector2(minf(0.9 * asp, 2.2), minf(0.9 * asp, 2.2) / asp)
	var top := 2.3 + sz.y
	var pole := StandardMaterial3D.new()
	pole.albedo_color = Color(0.68, 0.7, 0.72)
	pole.metallic = 0.7
	pole.roughness = 0.35
	var pm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.038
	cm.bottom_radius = 0.038
	cm.height = top + 0.1
	cm.radial_segments = 14
	pm.mesh = cm
	pm.material_override = pole
	pm.position = Vector3(0, (top + 0.1) * 0.5, -0.05)
	n.add_child(pm)
	for back in [false, true]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = sz
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.45
		if back:
			m.albedo_color = Color(0.55, 0.57, 0.6)
			m.metallic = 0.6
			q.rotation.y = PI
		else:
			m.emission_enabled = true
			m.emission_texture = tex
			m.emission_energy_multiplier = 0.35
		q.material_override = m
		q.position = Vector3(0, 2.3 + sz.y * 0.5, 0.0 if not back else -0.012)
		n.add_child(q)
	return n
