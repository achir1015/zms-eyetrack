extends AppPage
## 眼控賽車（VR 寫實版）：坐在左駕跑車裡，沿著台灣山區公路（山壁、護欄、檳榔樹、遠山）比賽。
## 「眼睛看哪裡，車就開去哪裡」：看著前方路面上想去的位置，車子就往那裡轉；
## 彎道要提早看向彎心，速度太快不看彎心會被甩到外側；跑出路面會減速、壓到對向車道要小心來車。
## 捏一下（或按住滑鼠）＝ 煞車。跟藍色對手比誰先跑完全程。
##   放鬆模式：對手慢、撞到只減速；挑戰模式：對手快、撞車扣 3 秒。

const LEN := {"short": 1200.0, "long": 2400.0}
const VMAX := 25.0          # 公尺／秒（90 km/h）
const ACC := 4.5
const GRIP := 6.5           # 側向抓地（公尺／秒²）

var street: Street3D
var cab: Cockpit
var rival: Node3D
var running := false
var over := false
var relax := true
var course := "short"
var auto := false
var v := 0.0
var car_x := Street3D.LANE * 0.5
var rival_s := 18.0
var rival_v := 0.0
var t := 0.0
var penalty := 0.0
var offroad_t := 0.0
var crashes := 0
var best := 0.0
var _crash_cd := 0.0
var _countdown := 0.0
var info: Label
var _mode_btn: Button
var _len_btn: Button


func _ready() -> void:
	title("眼控賽車", "台灣山區公路賽：眼睛看哪裡，車就開去哪裡；捏一下煞車")
	info = Ui.label(body, "", 28, Ui.TEAL, true)
	var h := Ui.hbox(body, 10)
	_mode_btn = Ui.button(h, "放鬆模式", _toggle_mode, 26)
	_len_btn = Ui.button(h, "短程 1.2 公里", _toggle_len, 26)
	var h2 := Ui.hbox(body, 10)
	Ui.button(h2, "▶ 開始比賽", start, 30, Ui.OK)
	Ui.button(h2, "⏸ 暫停／繼續", func(): if street and not over: running = not running; _info(), 26)
	Ui.button(h2, "結束", stop, 26)
	best = float(App.settings.get("eyerace_best_" + course, 0.0))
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
	_len_btn.text = "短程 1.2 公里" if course == "short" else "長程 2.4 公里"
	best = float(App.settings.get("eyerace_best_" + course, 0.0))
	_info()


func _fmt(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]


func _info() -> void:
	if info == null:
		return
	if over:
		info.text = "抵達終點！成績 %s（含罰秒 %.0f 秒），%s。最佳 %s" % [_fmt(t + penalty), penalty, "贏過對手" if _ahead() else "對手先到", _fmt(best) if best > 0 else "—"]
	elif street and running:
		info.text = "%d km/h　剩 %d 公尺　%s　時間 %s" % [int(v * 3.6), int(maxf(LEN[course] - street.travelled, 0)), "領先" if _ahead() else "落後", _fmt(t + penalty)]
	elif street:
		info.text = "暫停中"
	else:
		info.text = "%s・%s。最佳 %s。按「開始比賽」，你會坐進跑車駕駛座（左駕）。" % ["放鬆模式（撞到只減速）" if relax else "挑戰模式（撞車罰 3 秒）", "短程 1.2 公里" if course == "short" else "長程 2.4 公里", _fmt(best) if best > 0 else "尚無"]


func _ahead() -> bool:
	return street != null and street.travelled >= rival_s


# ================= 建立 =================

func start() -> void:
	if App.phone:
		App.main.phone_game_started()        # 手機：遊戲開始時視線轉回水平、收起面板，看前方
	_clear()
	App.main.env.immersive(true)
	street = Street3D.new()
	street.top_level = true
	App.main.add_child(street)
	street.mountain = 1.0
	street.eye_h = 1.1
	var u = App.main.user
	street.build(u.head_pos(), u.head_yaw())
	street.setup_env(App.main.env)
	cab = Cockpit.new()
	street.add_child(cab)
	cab.build("car", Color(0.55, 0.03, 0.04), street.eye_h)
	rival = Models.make("car_silver", 4.5)
	if rival:
		Models.tint(rival, Color(0.25, 0.45, 1.0))
		street.world.add_child(rival)
	car_x = Street3D.LANE * 0.5
	v = 0.0
	t = 0.0
	penalty = 0.0
	crashes = 0
	offroad_t = 0.0
	rival_s = 14.0
	rival_v = 0.0
	over = false
	running = true
	_countdown = 3.0
	Snd.play("chime")
	_info()


func _clear() -> void:
	if street and is_instance_valid(street):
		street.restore_env()
		street.queue_free()
		App.main.env.immersive(false)
	street = null
	cab = null
	rival = null


func stop() -> void:
	running = false
	over = false
	_clear()
	_info()


func _finish() -> void:
	running = false
	over = true
	var total := t + penalty
	if best <= 0.0 or total < best:
		best = total
		App.settings["eyerace_best_" + course] = best
	App.record("game", "眼控賽車（%s・%s）%s" % ["放鬆" if relax else "挑戰", "短程" if course == "short" else "長程", "勝" if _ahead() else "負"], int(LEN[course] / maxf(total, 1.0) * 3.6), int(VMAX * 3.6))
	Snd.play("success" if _ahead() else "chime")
	_info()


# ================= 每格 =================

## 視線落在前方路面的橫向位置（路面座標 x）與距離
func _gaze_target() -> Vector2:
	if auto:
		var ahead := 14.0
		var k0 := street.curvature_at(street.travelled + ahead)
		return Vector2(Street3D.LANE * 0.5 - k0 * 25.0, ahead)
	var inv := street.global_transform.affine_inverse()
	var o: Vector3 = inv * Eye.origin
	var d: Vector3 = inv.basis * Eye.dir
	if d.y > -0.02:
		return Vector2(car_x, 30.0)
	var dist := -o.y / d.y
	var p := o + d * dist
	var z := clampf(-p.z, 3.0, 60.0)
	# 曲率修正：前方 z 公尺處路中心的橫向偏移 ≈ k z² / 2；再加上車頭偏角
	var k2 := street.curvature_at(street.travelled + z * 0.5)
	var lateral := p.x + street.lane_x - 0.5 * k2 * z * z + z * street.car_yaw
	return Vector2(lateral, z)


func _process(dt: float) -> void:
	if street == null or not running:
		return
	if _countdown > 0.0:
		var before := ceilf(_countdown)
		_countdown -= dt
		if ceilf(_countdown) != before:
			Snd.play("click" if _countdown > 0.0 else "success")
		cab.set_speed(0, "%d" % int(ceilf(maxf(_countdown, 0))) if _countdown > 0 else "出發！")
		return
	t += dt
	_crash_cd = maxf(0.0, _crash_cd - dt)
	var press: bool = App.main.user.pressing if App.main.user else false
	var target_v := 6.0 if press else VMAX
	v = move_toward(v, target_v, (ACC if v < target_v else 9.0) * dt)
	# 眼睛看哪裡 → 車往那裡
	var g := _gaze_target()
	var want := clampf(g.x, -Street3D.LANE - 0.6, Street3D.LANE + 0.6)
	var lat_v := clampf((want - car_x) * 1.6, -3.2, 3.2) * clampf(v / 8.0, 0.2, 1.0)
	# 彎道太快會被甩到外側
	var k := street.curvature_at(street.travelled)
	var need := v * v * absf(k)
	if need > GRIP:
		lat_v += signf(-k) * (need - GRIP) * 0.25
	car_x += lat_v * dt
	street.car_yaw = lerpf(street.car_yaw, atan2(lat_v, maxf(v, 1.0)), clampf(dt * 6.0, 0, 1))
	cab.set_steer(clampf(street.car_yaw * 6.0 + k * 40.0, -2.5, 2.5))
	# 出界
	var edge := Street3D.LANE + 0.75
	if absf(car_x) > edge:
		offroad_t += dt
		v = move_toward(v, 7.0, 14.0 * dt)
		if absf(car_x) > edge + 0.6:
			car_x = signf(car_x) * (edge + 0.6)
			if _crash_cd <= 0.0:
				_crash("撞到護欄！")
	street.lane_x = car_x - 0.37
	street.speed = v
	# 與其他車碰撞（對向來車、同向機車）
	for tr in street.traffic:
		if absf(tr.s - street.travelled) < 2.6 and absf(tr.x - car_x) < 1.5 and _crash_cd <= 0.0:
			_crash("小心來車！")
	# 對手
	var rk := absf(street.curvature_at(rival_s + 4.0))
	var rv_max := 20.0 if relax else 24.5
	if rk > 0.001:
		rv_max = minf(rv_max, sqrt(GRIP * 0.95 / rk))
	rival_v = move_toward(rival_v, rv_max, ACC * dt)
	rival_s += rival_v * dt
	if rival:
		rival.visible = rival_s > street.travelled - 14.0 and rival_s < street.travelled + Street3D.AHEAD - 4.0
		if rival.visible:
			rival.transform = street.frame_at(rival_s, Street3D.LANE * 0.5, 0)
	cab.set_speed(v * 3.6, "剩 %d m　%s" % [int(maxf(LEN[course] - street.travelled, 0)), "領先" if _ahead() else "落後 %d m" % int(rival_s - street.travelled)])
	if street.travelled >= LEN[course]:
		_finish()
		return
	if Engine.get_process_frames() % 10 == 0:
		_info()


func _crash(msg: String) -> void:
	_crash_cd = 2.0
	crashes += 1
	v *= 0.35
	if not relax:
		penalty += 3.0
	Snd.play("fail")
	cab.set_speed(v * 3.6, msg)


## 測試：自動駕駛 secs 秒
func demo_run(secs := 12.0) -> String:
	auto = true
	start()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0 and running:
		await get_tree().process_frame
	auto = false
	return "跑了 %.0f 公尺，%d km/h，撞 %d 次，%s" % [street.travelled if street else -1.0, int(v * 3.6), crashes, "領先" if _ahead() else "落後"]


func on_close() -> void:
	stop()
