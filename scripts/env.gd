extends Node3D
## 背景環境：
##   passthrough：Quest Pro 彩色透視（看到真實房間，介面浮在房間裡）
##   room       ：虛擬客廳（電腦版預設；也是「虛擬測試用範例」的環境：沙發、電視櫃、書櫃、窗外風景）
##   stars      ：星空（專心模式）
## 全部用程式建模，不需要外部模型。

var mode := ""
var we: WorldEnvironment
var env: Environment
var room: Node3D
var stars: Node3D
var sun: DirectionalLight3D


func _ready() -> void:
	we = WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	add_child(sun)


var _saved := ""
var _imm := 0


## 沉浸式遊戲（太空、街景、飛行）：暫時關掉客廳／透視，遊戲結束再恢復
func immersive(on: bool, space := false) -> void:
	if on:
		if _imm == 0:
			_saved = mode
		_imm += 1
		apply("stars" if space else "room")
		if not space and room:
			room.visible = false
	else:
		_imm = maxi(0, _imm - 1)
		if _imm == 0 and _saved != "":
			apply(_saved)


## 通透模式開關（主畫面下方的按鈕）：遊戲中切換的話，遊戲結束後才套用
func set_passthrough(on: bool) -> void:
	var m := "passthrough" if on else "room"
	App.settings.env = m
	App.save()
	if _imm > 0:
		_saved = m
	else:
		apply(m)


func is_passthrough() -> bool:
	return (_saved if _imm > 0 else mode) == "passthrough"


var _out_prev := {}


## 戶外寫實光線（Poly Haven HDRI 天空、大氣霧、太陽陰影）；on=false 還原
func outdoor(on: bool, fog_density := 0.0016) -> void:
	var mobile := OS.has_feature("android") or OS.has_feature("mobile") or OS.has_feature("web")
	if on:
		if _out_prev.is_empty():
			_out_prev = {"fog": env.fog_enabled, "tonemap": env.tonemap_mode, "exp": env.tonemap_exposure,
				"shadow": sun.shadow_enabled, "sun_e": sun.light_energy, "sun_r": sun.rotation, "amb": env.ambient_light_source,
				"amb_e": env.ambient_light_energy, "skyc": env.ambient_light_sky_contribution}
		var path := "res://assets/sky/day.hdr"
		if ResourceLoader.exists(path):
			var pm := PanoramaSkyMaterial.new()
			pm.panorama = load(path)
			var sk := Sky.new()
			sk.sky_material = pm
			env.background_mode = Environment.BG_SKY
			env.sky = sk
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.85
		env.ambient_light_energy = 1.0
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.fog_enabled = true
		env.fog_light_color = Color(0.72, 0.8, 0.88)
		env.fog_density = fog_density
		env.fog_sky_affect = 0.0
		sun.visible = true
		sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(35), 0)
		sun.light_energy = 1.25
		sun.light_color = Color(1, 0.96, 0.9)
		sun.shadow_enabled = not mobile
		sun.directional_shadow_max_distance = 60.0
	elif not _out_prev.is_empty():
		env.fog_enabled = _out_prev.fog
		env.tonemap_mode = _out_prev.tonemap
		env.tonemap_exposure = _out_prev.exp
		env.ambient_light_source = _out_prev.amb
		env.ambient_light_energy = _out_prev.amb_e
		env.ambient_light_sky_contribution = _out_prev.skyc
		env.sky_rotation = Vector3.ZERO
		sun.shadow_enabled = _out_prev.shadow
		sun.light_energy = _out_prev.sun_e
		sun.rotation = _out_prev.sun_r
		_out_prev = {}


static func modes() -> Array:
	return [["passthrough", "真實房間（Quest 透視）"], ["room", "虛擬客廳"], ["stars", "星空"]]


func resolved(m: String) -> String:
	if m == "auto":
		return "room"              # 預設虛擬客廳（使用者要求不要預設通透）；通透模式用主畫面下方的開關打開
	if m == "passthrough" and not App.xr:
		return "room"
	return m


func apply(m: String) -> void:
	m = resolved(m)
	mode = m
	if room:
		room.visible = m == "room"
	if stars:
		stars.visible = m == "stars"
	var vp := get_viewport()
	var want_pt := m == "passthrough"
	App.passthrough = false
	if App.xr:
		var xri := XRServer.find_interface("OpenXR") as OpenXRInterface
		if want_pt and xri and XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in xri.get_supported_environment_blend_modes():
			xri.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
			App.passthrough = true
		elif xri:
			xri.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
		if want_pt and not App.passthrough:
			m = "room"            # 這台頭盔不支援透視 → 改用虛擬客廳
			mode = m
	vp.transparent_bg = App.passthrough
	if App.passthrough:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.8, 0.8, 0.8)
		sun.visible = false
	elif m == "stars":
		if stars == null:
			_build_stars()
		stars.visible = true
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.03, 0.07)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.3, 0.32, 0.4)
		sun.visible = false
	else:
		if room == null:
			_build_room()
		room.visible = true
		var sky := ProceduralSkyMaterial.new()
		sky.sky_top_color = Color(0.45, 0.65, 0.9)
		sky.sky_horizon_color = Color(0.82, 0.88, 0.94)
		sky.ground_horizon_color = Color(0.7, 0.72, 0.7)
		var s := Sky.new()
		s.sky_material = sky
		env.background_mode = Environment.BG_SKY
		env.sky = s
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.62, 0.6, 0.56)
		env.ambient_light_energy = 1.0
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		sun.visible = true


# ---------------------------------------------------------- 虛擬客廳
func _build_room() -> void:
	room = Node3D.new()
	room.name = "Room"
	add_child(room)
	var wood := Kit.col(Color(0.52, 0.36, 0.24), 0.7)
	var wall := Kit.col(Color(0.86, 0.83, 0.78), 0.95)
	var dark := Kit.col(Color(0.12, 0.12, 0.13), 0.5)
	var w := 7.0
	var d := 7.0
	var h := 2.9
	# 地板（木紋條）
	for i in 14:
		var c := Color(0.5, 0.35, 0.23).lerp(Color(0.58, 0.41, 0.27), float(i % 3) / 3.0)
		Kit.box(room, Vector3(w / 14.0 - 0.01, 0.04, d), Vector3(-w / 2 + (i + 0.5) * w / 14.0, -0.02, 0), Kit.col(c, 0.65), false)
	Kit.box(room, Vector3(w, 0.05, d), Vector3(0, h, 0), Kit.col(Color(0.95, 0.95, 0.94)), false)
	# 牆：前方（使用者面前，-Z）、左、右、後
	Kit.box(room, Vector3(w, h, 0.1), Vector3(0, h / 2, -d / 2), wall, false)
	Kit.box(room, Vector3(0.1, h, d), Vector3(-w / 2, h / 2, 0), wall, false)
	Kit.box(room, Vector3(w, h, 0.1), Vector3(0, h / 2, d / 2), wall, false)
	# 右牆開大窗（窗外遠山）
	Kit.box(room, Vector3(0.1, h, 1.6), Vector3(w / 2, h / 2, -2.7), wall, false)
	Kit.box(room, Vector3(0.1, h, 1.6), Vector3(w / 2, h / 2, 2.7), wall, false)
	Kit.box(room, Vector3(0.1, 0.8, 3.8), Vector3(w / 2, 0.4, 0), wall, false)
	Kit.box(room, Vector3(0.1, 0.5, 3.8), Vector3(w / 2, h - 0.25, 0), wall, false)
	for z in [-1.9, 0.0, 1.9]:
		Kit.box(room, Vector3(0.12, 1.6, 0.06), Vector3(w / 2, 1.6, z), Kit.col(Color(0.95, 0.95, 0.95)), false)
	var view := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(16, 6)
	view.mesh = q
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.albedo_texture = load("res://assets/samples/photo_2.png")
	view.material_override = vm
	view.position = Vector3(w / 2 + 5.0, 1.8, 0)
	view.rotation_degrees.y = -90
	room.add_child(view)
	# 前方：電視櫃（矮櫃＋書）與牆上畫
	Kit.box(room, Vector3(2.6, 0.5, 0.45), Vector3(0, 0.25, -d / 2 + 0.3), dark, false)
	for i in 9:
		var bc := Color.from_hsv(randf(), 0.4, 0.6)
		Kit.box(room, Vector3(0.06, 0.32, 0.24), Vector3(0.6 + i * 0.075, 0.2, -d / 2 + 0.25), Kit.col(bc), false)
	Kit.box(room, Vector3(1.6, 0.92, 0.05), Vector3(0, 1.0, -d / 2 + 0.12), Kit.col(Color(0.05, 0.05, 0.06), 0.3), false)
	var art := MeshInstance3D.new()
	var aq := QuadMesh.new()
	aq.size = Vector2(1.1, 0.7)
	art.mesh = aq
	var am := StandardMaterial3D.new()
	am.albedo_texture = load("res://assets/samples/photo_1.png")
	art.material_override = am
	art.position = Vector3(2.0, 1.75, -d / 2 + 0.06)
	room.add_child(art)
	# 左側：沙發、茶几、落地燈、植物
	var sofa := Kit.col(Color(0.34, 0.45, 0.55), 0.9)
	Kit.box(room, Vector3(0.9, 0.42, 2.2), Vector3(-w / 2 + 0.6, 0.21, 0.3), sofa, false)
	Kit.box(room, Vector3(0.25, 0.8, 2.2), Vector3(-w / 2 + 0.2, 0.4, 0.3), sofa, false)
	Kit.box(room, Vector3(0.9, 0.6, 0.22), Vector3(-w / 2 + 0.6, 0.3, -0.85), sofa, false)
	Kit.box(room, Vector3(0.9, 0.6, 0.22), Vector3(-w / 2 + 0.6, 0.3, 1.45), sofa, false)
	Kit.box(room, Vector3(0.7, 0.04, 1.1), Vector3(-1.6, 0.42, 0.3), wood, false)
	for p in [Vector3(-1.9, 0.2, -0.15), Vector3(-1.3, 0.2, -0.15), Vector3(-1.9, 0.2, 0.75), Vector3(-1.3, 0.2, 0.75)]:
		Kit.box(room, Vector3(0.04, 0.4, 0.04), p, wood, false)
	Kit.cyl(room, 0.02, 1.5, Vector3(-w / 2 + 0.4, 0, -1.6), dark)
	var lamp := Kit.cyl(room, 0.2, 0.28, Vector3(-w / 2 + 0.4, 1.5, -1.6), Kit.emit(Color(1, 0.9, 0.7), 1.2), false, 0.12)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.light(room, Vector3(-w / 2 + 0.4, 1.6, -1.6), 0.8, 5.0)
	Kit.cyl(room, 0.18, 0.4, Vector3(2.6, 0, -2.8), Kit.col(Color(0.9, 0.88, 0.84)))
	for i in 7:
		var lf := Kit.sphere(room, randf_range(0.18, 0.28), Vector3(2.6 + randf_range(-0.2, 0.2), 0.6 + i * 0.12, -2.8 + randf_range(-0.2, 0.2)), Kit.col(Color(0.22, 0.5, 0.28)))
		lf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 地毯
	Kit.box(room, Vector3(2.4, 0.01, 2.0), Vector3(-1.0, 0.005, 0.3), Kit.col(Color(0.78, 0.72, 0.62), 1.0), false)
	Kit.light(room, Vector3(0, 2.6, 0), 1.0, 9.0, Color(1.0, 0.96, 0.9))


# ---------------------------------------------------------- 星空
func _build_stars() -> void:
	stars = Node3D.new()
	stars.name = "Stars"
	add_child(stars)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 6
	sm.rings = 3
	mm.mesh = sm
	mm.instance_count = 1600
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in mm.instance_count:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(40, 70)
		var s := rng.randf_range(0.5, 2.2)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), v))
		mm.set_instance_color(i, Color(1, 1, 1).lerp(Color(0.7, 0.8, 1.0), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	stars.add_child(mi)
	var floor_ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.9
	tm.outer_radius = 1.95
	floor_ring.mesh = tm
	floor_ring.material_override = Kit.emit(Color(0.3, 0.7, 1.0), 2.0)
	stars.add_child(floor_ring)
