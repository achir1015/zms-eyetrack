class_name Cockpit
extends Node3D
## 左駕車內（台灣車輛為左駕、靠右行駛）：曲面儀表板、引擎蓋、A 柱、車頂、方向盤（在左邊）、儀表、車內後照鏡。
## kind = "car"（轎車／賽車）或 "truck"（大卡車：座位高、儀表板寬、左右大後視鏡）。
## 座標原點 = 駕駛眼睛正下方的路面；駕駛眼睛在 (0, eye, 0)；車身中心線在 x = +center_x。
## 曲面都用掃掠（sweep）產生，再算平滑法線，不是方塊拼湊。

var kind := "car"
var eye := 1.2
var center_x := 0.37
var wheel: Node3D
var speedo: Label3D
var info: Label3D
var mirrors := {}           # "left"/"right"/"rear" -> MeshInstance3D（鏡面）
var lamps := {}             # 儀表警示燈：名稱 -> Label3D
var cluster_pos := Vector3.ZERO
var _paint := Color(0.75, 0.08, 0.08)
var _mobile := false


func build(k: String, paint: Color, eye_h: float) -> void:
	kind = k
	_paint = paint
	eye = eye_h
	_mobile = OS.has_feature("android") or OS.has_feature("mobile")
	var T := kind == "truck"
	center_x = 0.62 if T else 0.37
	var half := 1.2 if T else 0.86              # 車寬一半
	var xl := center_x - half
	var xr := center_x + half
	var e := eye
	# 相對眼睛的高度
	var dash_top := e - (0.5 if T else 0.27)
	var ws_z := -1.3 if T else -1.32              # 擋風玻璃底部（儀表板後緣約在眼前 0.7 公尺）
	var roof_y := e + (0.45 if T else 0.3)
	var roof_z := -1.12 if T else -0.48            # 擋風玻璃頂部
	var leather := _leather(Color(0.12, 0.12, 0.13))
	var plastic := _plastic(Color(0.16, 0.16, 0.17), 0.7)
	var trim := _plastic(Color(0.32, 0.32, 0.34), 0.45, 0.3)
	# --- 儀表板：曲面掃掠（側面輪廓沿車寬方向） ---
	var prof := [
		Vector2(ws_z - 0.05, dash_top - 0.02),
		Vector2(ws_z + 0.12, dash_top + 0.02),
		Vector2(ws_z + 0.32, dash_top + 0.04),
		Vector2(ws_z + 0.46, dash_top + 0.01),
		Vector2(ws_z + 0.55, dash_top - 0.06),
		Vector2(ws_z + 0.6, dash_top - 0.18),
		Vector2(ws_z + 0.58, dash_top - 0.42),
		Vector2(ws_z + 0.48, dash_top - 0.7),
	]
	_mesh(_sweep_x(prof, xl + 0.05, xr - 0.05, 0.035), leather)
	# 駕駛前方的儀表罩（拱形）
	var hood_prof := []
	for i in 9:
		var a := PI * i / 8.0
		hood_prof.append(Vector2(-cos(a) * 0.2, sin(a) * 0.09))
	var cl := MeshInstance3D.new()
	cl.mesh = _sweep_z(hood_prof, ws_z + 0.38, ws_z + 0.62)
	cl.material_override = leather
	cl.position = Vector3(0, dash_top + 0.0, 0)
	add_child(cl)
	# 儀表（數位）
	var cluster := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.34, 0.11)
	cluster.mesh = qm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.02, 0.03, 0.05)
	cm.roughness = 0.2
	cluster.material_override = cm
	cluster.position = Vector3(0, dash_top + 0.02, ws_z + 0.6)
	cluster.rotation.x = deg_to_rad(-18)
	add_child(cluster)
	cluster_pos = cluster.position
	speedo = _text("0", Vector3(0, dash_top + 0.03, ws_z + 0.605), 0.00045, Color(0.6, 0.95, 1.0))
	speedo.rotation.x = deg_to_rad(-18)
	info = _text("", Vector3(0, dash_top - 0.012, ws_z + 0.607), 0.00026, Color(0.85, 0.9, 0.95))
	info.rotation.x = deg_to_rad(-18)
	# 中控螢幕（車身中央）
	var scr := MeshInstance3D.new()
	var sm := QuadMesh.new()
	sm.size = Vector2(0.26, 0.16) if not T else Vector2(0.3, 0.2)
	scr.mesh = sm
	var scm := StandardMaterial3D.new()
	scm.albedo_color = Color(0.05, 0.08, 0.12)
	scm.emission_enabled = true
	scm.emission = Color(0.1, 0.25, 0.4)
	scm.emission_energy_multiplier = 0.4
	scm.roughness = 0.15
	scr.mesh = sm
	scr.material_override = scm
	scr.position = Vector3(center_x, dash_top - 0.12, ws_z + 0.6)
	scr.rotation.x = deg_to_rad(-12)
	add_child(scr)
	# --- 引擎蓋（轎車看得到，卡車是平頭看不到）---
	if not T:
		_mesh(_hood(xl + 0.08, xr - 0.08, ws_z - 0.02, ws_z - 1.55, dash_top - 0.03), _paint_mat())
	# --- A 柱、車頂前緣、車門窗台 ---
	for sx in [xl + 0.06, xr - 0.06]:
		_tube(Vector3(sx, dash_top, ws_z - 0.02), Vector3(sx + (0.08 if sx < center_x else -0.08), roof_y, roof_z), 0.035 if not T else 0.05, plastic)
	var head_l := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(xr - xl - 0.1, 0.04, 1.6)
	head_l.mesh = hb
	head_l.material_override = _plastic(Color(0.62, 0.6, 0.57), 0.95)
	head_l.position = Vector3(center_x, roof_y + 0.02, roof_z + 0.8)
	add_child(head_l)
	_tube(Vector3(xl + 0.12, roof_y, roof_z), Vector3(xr - 0.12, roof_y, roof_z), 0.03, plastic)
	for side in [-1, 1]:
		var x := xl + 0.02 if side < 0 else xr - 0.02
		_mesh(_sweep_z([Vector2(x, dash_top - 0.55), Vector2(x - 0.03 * side, dash_top - 0.05), Vector2(x - 0.08 * side, dash_top - 0.02)], ws_z + 0.3, 0.6), leather)
	# --- 方向盤（左邊，駕駛正前方） ---
	wheel = Node3D.new()
	add_child(wheel)
	wheel.position = Vector3(0, e - (0.62 if T else 0.38), -0.62 if T else -0.5)
	wheel.rotation.x = deg_to_rad(-38 if T else -68)
	var tor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.165 if not T else 0.215
	tm.outer_radius = 0.2 if not T else 0.25
	tm.rings = 40
	tm.ring_segments = 14
	tor.mesh = tm
	tor.material_override = leather
	wheel.add_child(tor)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.055
	hm.bottom_radius = 0.065
	hm.height = 0.05
	hub.mesh = hm
	hub.material_override = plastic
	wheel.add_child(hub)
	for a in [PI * 0.5, PI * 1.5, PI]:
		var sp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(tm.inner_radius, 0.02, 0.035)
		sp.mesh = bm
		sp.material_override = trim
		sp.position = Vector3(cos(a), 0, sin(a)) * tm.inner_radius * 0.5
		sp.rotation.y = -a
		wheel.add_child(sp)
	_tube(wheel.position + Vector3(0, -0.03, -0.04), Vector3(0, dash_top - 0.25, ws_z + 0.55), 0.04, plastic)
	# --- 後照鏡 ---
	if T:
		mirrors.left = _mirror(Vector3(xl - 0.35, e - 0.05, -0.95), Vector2(0.22, 0.42), deg_to_rad(28))
		mirrors.right = _mirror(Vector3(xr + 0.35, e - 0.05, -1.05), Vector2(0.22, 0.42), deg_to_rad(-24))
	else:
		mirrors.rear = _mirror(Vector3(center_x - 0.05, roof_y - 0.1, roof_z - 0.12), Vector2(0.24, 0.07), deg_to_rad(12))
		mirrors.left = _mirror(Vector3(xl - 0.12, dash_top + 0.04, ws_z + 0.05), Vector2(0.17, 0.11), deg_to_rad(22))
		mirrors.right = _mirror(Vector3(xr + 0.12, dash_top + 0.04, ws_z + 0.05), Vector2(0.17, 0.11), deg_to_rad(-22))


## 儀表下方一排警示燈（平常暗灰，亮起時變色）
func add_lamps(names: Array) -> void:
	for i in names.size():
		var x := (i - (names.size() - 1) * 0.5) * 0.075
		var l := _text("● " + str(names[i]), cluster_pos + Vector3(x, -0.04, 0.012), 0.00022, Color(0.25, 0.27, 0.3))
		l.rotation.x = deg_to_rad(-18)
		lamps[names[i]] = l


func set_lamp(name: String, on: bool, c := Color(1.0, 0.55, 0.1)) -> void:
	if lamps.has(name):
		(lamps[name] as Label3D).modulate = c if on else Color(0.25, 0.27, 0.3)


## 方向盤轉動（弧度）、儀表文字
func set_steer(a: float) -> void:
	if wheel:
		wheel.rotation.y = -a


func set_speed(kmh: float, line2 := "") -> void:
	if speedo:
		speedo.text = "%d km/h" % int(round(kmh))
	if info:
		info.text = line2


# ---------------------------------------------------------------- 材質

func _leather(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/tex/leather_diff.jpg"):
		m.albedo_texture = load("res://assets/tex/leather_diff.jpg")
		if not _mobile and ResourceLoader.exists("res://assets/tex/leather_nor.jpg"):
			m.normal_enabled = true
			m.normal_texture = load("res://assets/tex/leather_nor.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 3.0
	m.albedo_color = c * 1.4
	m.roughness = 0.75
	return m


func _plastic(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _paint_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = _paint
	m.metallic = 0.3
	m.roughness = 0.32
	m.clearcoat_enabled = not _mobile
	m.clearcoat = 0.8
	return m


# ---------------------------------------------------------------- 幾何

func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## 輪廓 (z, y) 沿 x 方向掃掠；round>0 時兩端做圓角收邊
func _sweep_x(prof: Array, x0: float, x1: float, round_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 16
	var cols := []
	for i in N + 1:
		var t := float(i) / N
		var x := lerpf(x0, x1, t)
		var shrink := 0.0
		if round_r > 0.0:
			var d := minf(x - x0, x1 - x)
			shrink = round_r * (1.0 - clampf(d / (round_r * 3.0), 0, 1))
		var col := []
		for p in prof:
			col.append(Vector3(x, p.y - shrink, p.x + shrink * 0.5))
		cols.append(col)
	for i in N:
		for j in prof.size() - 1:
			var a: Vector3 = cols[i][j]
			var b: Vector3 = cols[i + 1][j]
			var c: Vector3 = cols[i + 1][j + 1]
			var d: Vector3 = cols[i][j + 1]
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(d)
	st.index()
	st.generate_normals()
	var m := st.commit()
	return m


## 輪廓 (x, y) 沿 z 方向掃掠
func _sweep_z(prof: Array, z0: float, z1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in prof.size() - 1:
		var p: Vector2 = prof[j]
		var q: Vector2 = prof[j + 1]
		var a := Vector3(p.x, p.y, z0)
		var b := Vector3(q.x, q.y, z0)
		var c := Vector3(q.x, q.y, z1)
		var d := Vector3(p.x, p.y, z1)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(d)
	st.index()
	st.generate_normals()
	return st.commit()


## 引擎蓋：左右拱起、往前下斜的曲面
func _hood(x0: float, x1: float, z0: float, z1: float, y0: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 14
	var NZ := 8
	var g := []
	for i in NX + 1:
		var row := []
		var tx := float(i) / NX
		for j in NZ + 1:
			var tz := float(j) / NZ
			var x := lerpf(x0, x1, tx)
			var z := lerpf(z0, z1, tz)
			var dome := sin(tx * PI) * 0.07
			var y := y0 + dome - tz * tz * 0.16 - pow(absf(tx - 0.5) * 2.0, 6.0) * 0.08
			row.append(Vector3(x, y, z))
		g.append(row)
	for i in NX:
		for j in NZ:
			var a: Vector3 = g[i][j]
			var b: Vector3 = g[i + 1][j]
			var c: Vector3 = g[i + 1][j + 1]
			var d: Vector3 = g[i][j + 1]
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(a)
			st.add_vertex(d)
			st.add_vertex(c)
	st.index()
	st.generate_normals()
	return st.commit()


func _tube(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 1.15
	cm.height = a.distance_to(b)
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	add_child(mi)
	var mid := (a + b) * 0.5
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), mid)


func _mirror(pos: Vector3, size: Vector2, yaw: float) -> MeshInstance3D:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = pos
	holder.rotation.y = yaw
	var house := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.03, size.y + 0.03, 0.05)
	house.mesh = bm
	house.material_override = _plastic(Color(0.1, 0.1, 0.11), 0.6)
	house.position = Vector3(0, 0, -0.03)
	holder.add_child(house)
	var glass := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	glass.mesh = qm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.62, 0.7)
	gm.metallic = 0.9
	gm.roughness = 0.05
	glass.material_override = gm
	holder.add_child(glass)
	return glass


## 鏡面改成即時後方畫面（卡車巡檢用）：cam_parent 為相機所在的節點
func live_mirror(name: String, cam_xf: Transform3D, cam_parent: Node3D, res := Vector2i(256, 384)) -> Camera3D:
	if not mirrors.has(name):
		return null
	var vp := SubViewport.new()
	vp.size = res
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_3d = get_viewport().world_3d
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 38
	cam.far = 140
	vp.add_child(cam)
	cam.set_meta("follow", cam_parent)
	cam.set_meta("xf", cam_xf)
	var m := StandardMaterial3D.new()
	m.albedo_texture = vp.get_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.uv1_scale = Vector3(-1, 1, 1)          # 鏡像
	m.uv1_offset = Vector3(1, 0, 0)
	(mirrors[name] as MeshInstance3D).material_override = m
	return cam


func _text(t: String, pos: Vector3, px: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.pixel_size = px
	l.font_size = 64
	l.modulate = c
	l.outline_size = 0
	l.shaded = false
	if ResourceLoader.exists("res://assets/fonts/ui_font.tres"):
		l.font = load("res://assets/fonts/ui_font.tres")
	l.position = pos
	add_child(l)
	return l
