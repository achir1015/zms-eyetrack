extends AppPage
## 卡車巡檢（VR 寫實版）：坐在左駕大卡車的高駕駛座，車子自動沿著台灣街道與山路行駛，你負責「眼睛巡檢」：
##   後照鏡：機車或汽車從後方超車時，左右後照鏡（即時後方畫面）裡會看到它 → 在時限內看一眼後照鏡。
##   儀表：水溫、胎壓、油量、煞車警示燈亮起 → 看一眼儀表。
##   路旁：前方出現警告標誌（交通部題庫的標誌圖）→ 看一眼標誌。
##   平常眼睛要放在前方路面，離開太久會提醒「請注視前方」。
## 練習分配注意力與警覺性（職業駕駛的巡檢習慣）。看到的反應時間會記錄下來。

const LOOK := 9.0           # 視線與目標夾角幾度內算「看到」
const DWELL := 0.25         # 至少看多久
var ROUNDS := {"short": 120.0, "long": 240.0}

var street: Street3D
var cab: Cockpit
var running := false
var over := false
var relax := true
var course := "short"
var auto := false
var t := 0.0
var events: Array = []      # {kind, label, node, life, dwell, born}
var seen := 0
var missed := 0
var react: Array = []
var off_road_t := 0.0
var warns := 0
var _next_ev := 4.0
var _mirror_vps: Array = []
var _mirror_cams := {}
var _sign_tex: Array = []
var info: Label
var _mode_btn: Button
var _len_btn: Button


func _ready() -> void:
	title("卡車巡檢", "大卡車自動行駛，你用眼睛巡檢：後照鏡、儀表、路旁標誌")
	info = Ui.label(body, "", 28, Ui.TEAL, true)
	var h := Ui.hbox(body, 10)
	_mode_btn = Ui.button(h, "放鬆模式", _toggle_mode, 26)
	_len_btn = Ui.button(h, "2 分鐘", _toggle_len, 26)
	var h2 := Ui.hbox(body, 10)
	Ui.button(h2, "▶ 開始出車", start, 30, Ui.OK)
	Ui.button(h2, "⏸ 暫停／繼續", func(): if street and not over: running = not running; street.speed = 0.0 if not running else 13.0; _info(), 26)
	Ui.button(h2, "結束", stop, 26)
	# 路旁警告標誌：從駕照題庫挑有圖的標誌題
	var f := FileAccess.open("res://assets/drivequiz/car.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			for q in d.questions:
				if q.img != "" and str(q.q).begins_with("這個標誌") and q.o[0] != "第 1 個":
					_sign_tex.append({"img": q.img, "name": q.o[int(q.a) - 1]})
	_info()


func on_open() -> void:
	var p := panel()
	if p:
		# 放在右上方（副駕駛側），不擋儀表板和前方道路
		p.global_position += p.global_basis.x * 0.95 + Vector3.UP * 0.12 + p.global_basis.z * 0.25
		p.rotate_object_local(Vector3.UP, deg_to_rad(-40))


func _toggle_mode() -> void:
	relax = not relax
	_mode_btn.text = "放鬆模式" if relax else "挑戰模式"
	_info()


func _toggle_len() -> void:
	course = "long" if course == "short" else "short"
	_len_btn.text = "2 分鐘" if course == "short" else "4 分鐘"
	_info()


func _avg_react() -> float:
	if react.is_empty():
		return 0.0
	var s := 0.0
	for r in react:
		s += r
	return s / react.size()


func _info() -> void:
	if info == null:
		return
	if over:
		info.text = "收車！看到 %d 項、漏看 %d 項，平均反應 %.1f 秒，注視前方提醒 %d 次。" % [seen, missed, _avg_react(), warns]
	elif street and running:
		info.text = "看到 %d　漏看 %d　剩 %d 秒" % [seen, missed, int(ROUNDS[course] - t)]
	elif street:
		info.text = "暫停中"
	else:
		info.text = "%s：每項有 %d 秒可以看。按「開始出車」，你會坐上大卡車駕駛座（左駕）。" % ["放鬆模式" if relax else "挑戰模式", 6 if relax else 3]


# ================= 建立 =================

func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	_clear()
	App.main.env.immersive(true)
	street = Street3D.new()
	street.top_level = true
	App.main.add_child(street)
	street.mountain = 0.4
	street.eye_h = 2.45
	var u = App.main.user
	street.build(u.head_pos(), u.head_yaw())
	street.setup_env(App.main.env)
	cab = Cockpit.new()
	street.add_child(cab)
	cab.build("truck", Color(0.92, 0.92, 0.9), street.eye_h)
	cab.add_lamps(["水溫", "胎壓", "油量", "煞車"])
	street.lane_x = Street3D.LANE * 0.5 - cab.center_x
	# 左右後照鏡：即時後方畫面
	_mirror_vps.clear()
	_mirror_cams.clear()
	for side in ["left", "right"]:
		var m: MeshInstance3D = cab.mirrors[side]
		var mp := m.get_parent() as Node3D
		var xf := Transform3D(Basis(Vector3.UP, PI + (-0.1 if side == "left" else 0.1)), mp.position + Vector3(0, 0.05, 0))
		var cam := cab.live_mirror(side, xf, street, Vector2i(128, 208) if OS.has_feature("android") else Vector2i(192, 320))
		if cam:
			cam.transform = street.global_transform * xf
			_mirror_cams[side] = cam
			_mirror_vps.append(cam.get_parent())
	t = 0.0
	seen = 0
	missed = 0
	react.clear()
	events.clear()
	warns = 0
	off_road_t = 0.0
	_next_ev = 5.0
	over = false
	running = true
	street.speed = 13.0
	Snd.play("chime")
	_info()


func _clear() -> void:
	if street and is_instance_valid(street):
		street.restore_env()
		street.queue_free()
		App.main.env.immersive(false)
	street = null
	cab = null
	events.clear()
	_mirror_vps.clear()


func stop() -> void:
	if running and street and seen + missed > 0:
		_record()
	running = false
	over = false
	_clear()
	_info()


func _record() -> void:
	App.record("game", "卡車巡檢（%s）看到 %d／%d，反應 %.1f 秒" % ["放鬆" if relax else "挑戰", seen, seen + missed, _avg_react()], seen, maxi(seen + missed, 1))


func _end() -> void:
	running = false
	over = true
	street.speed = 0.0
	_record()
	Snd.play("success")
	_info()


# ================= 巡檢事件 =================

func _new_event() -> void:
	var life := 6.0 if relax else 3.5
	var r := randf()
	if r < 0.45:
		# 後方超車：右側機車（走機慢車道／路肩）或左側汽車（借對向車道）
		var right := randf() < 0.6
		var name: String = "scooter" if right else ["car_white", "car_red", "sedan"][randi() % 3]
		var n := Models.make(name, 1.9 if right else 4.5)
		if n == null:
			return
		street.world.add_child(n)
		var hill := street.is_hill_at(street.travelled)
		var x := (Street3D.LANE + (0.55 if hill else Street3D.MOTO * 0.5)) if right else -Street3D.LANE * 0.5
		var tr := {"node": n, "s": street.travelled - 30.0, "x": x, "v": street.speed + (5.5 if right else 7.0), "on": false}
		street.traffic.append(tr)
		events.append({"kind": "mirror", "side": "right" if right else "left", "label": "右後方機車超車" if right else "左後方汽車超車", "tr": tr, "life": 99.0, "dwell": 0.0, "born": t, "armed": false, "limit": life})
	elif r < 0.72:
		var lamp: String = ["水溫", "胎壓", "油量", "煞車"][randi() % 4]
		cab.set_lamp(lamp, true, Color(1.0, 0.2, 0.15) if lamp == "煞車" or lamp == "水溫" else Color(1.0, 0.65, 0.1))
		Snd.play("click")
		events.append({"kind": "lamp", "lamp": lamp, "label": lamp + "警示燈", "life": life + 1.0, "dwell": 0.0, "born": t})
	else:
		if _sign_tex.is_empty():
			return
		var pick: Dictionary = _sign_tex[randi() % _sign_tex.size()]
		var tex = load("res://assets/drivequiz/img/" + pick.img)
		var n := street.plant_sign(tex, 55.0)
		if n == null:
			return
		events.append({"kind": "sign", "label": "路旁標誌：" + str(pick.name), "node": n, "life": 55.0 / street.speed + 0.5, "dwell": 0.0, "born": t})


func _target_pos(e: Dictionary) -> Vector3:
	match e.kind:
		"mirror":
			return (cab.mirrors[e.side] as Node3D).global_position
		"lamp":
			return cab.to_global(cab.cluster_pos)
		"sign":
			if is_instance_valid(e.node):
				return (e.node as Node3D).to_global(Vector3(0, 2.75, 0))
	return Vector3.ZERO


func _gaze() -> Array:
	if auto and not events.is_empty():
		var e: Dictionary = events[0]
		if e.kind != "mirror" or e.armed:
			var o: Vector3 = street.to_global(Vector3(0, street.eye_h, 0))
			return [o, (_target_pos(e) - o).normalized()]
	if auto:
		var o2: Vector3 = street.to_global(Vector3(0, street.eye_h, 0))
		return [o2, street.global_transform.basis * Vector3(0, -0.12, -1).normalized()]
	return [Eye.origin, Eye.dir]


func _process(dt: float) -> void:
	if street == null or not running:
		return
	t += dt
	# 後照鏡隔幀更新（省效能）
	if Engine.get_process_frames() % (4 if OS.has_feature("android") else 2) == 0:
		for vp in _mirror_vps:
			(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	var g := _gaze()
	var go: Vector3 = g[0]
	var gd: Vector3 = g[1]
	# 事件
	_next_ev -= dt
	if _next_ev <= 0.0 and events.size() < 2:
		_new_event()
		_next_ev = randf_range(5.0, 9.0) if relax else randf_range(3.5, 6.0)
	var watching_event := false
	for i in range(events.size() - 1, -1, -1):
		var e: Dictionary = events[i]
		if e.kind == "mirror":
			# 超車的車進到後方 22 公尺內才開始計時（鏡子裡看得到）
			var tr: Dictionary = e.tr
			var gap: float = street.travelled - tr.s
			if not e.armed and gap < 22.0:
				e.armed = true
				e.born = t
				e.life = e.limit
			if not e.armed:
				continue
		e.life -= dt
		var tp := _target_pos(e)
		var ang := rad_to_deg(gd.angle_to((tp - go).normalized()))
		if ang < LOOK:
			watching_event = true
			e.dwell += dt
			if e.dwell >= DWELL:
				seen += 1
				react.append(t - e.born)
				Snd.play("pop")
				cab.set_speed(street.speed * 3.6, "✓ " + e.label)
				if e.kind == "lamp":
					cab.set_lamp(e.lamp, false)
				events.remove_at(i)
				_info()
				continue
		if e.life <= 0.0:
			missed += 1
			Snd.play("fail")
			cab.set_speed(street.speed * 3.6, "漏看：" + e.label)
			if e.kind == "lamp":
				cab.set_lamp(e.lamp, false)
			events.remove_at(i)
			_info()
	# 眼睛要放在前方路面
	var fwd: Vector3 = street.global_transform.basis * Vector3(0, -0.12, -1).normalized()
	if rad_to_deg(gd.angle_to(fwd)) > 32.0 and not watching_event:
		off_road_t += dt
		if off_road_t > (3.0 if relax else 2.0):
			off_road_t = 0.0
			warns += 1
			Snd.play("click")
			cab.set_speed(street.speed * 3.6, "請注視前方")
	else:
		off_road_t = 0.0
	if Engine.get_process_frames() % 15 == 0:
		if events.is_empty():
			cab.set_speed(street.speed * 3.6, "")
		_info()
	if t >= ROUNDS[course]:
		_end()


## 測試：自動巡檢 secs 秒
func demo_run(secs := 20.0) -> String:
	auto = true
	start()
	_next_ev = 1.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and running:
		await get_tree().process_frame
	auto = false
	return "看到 %d、漏看 %d、平均反應 %.1f 秒、走了 %.0f 公尺" % [seen, missed, _avg_react(), street.travelled if street else -1.0]


func on_close() -> void:
	stop()
