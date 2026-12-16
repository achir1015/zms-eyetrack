extends AppPage
## 眼動紀錄器（概念參考 Unity_QuestPro_EyeTrackingRecorder，以 GDScript 重寫）：
## 即時記錄眼動資料，每秒 30 筆：時間、眼動來源、視線起點／方向、頭部位置與方向、落點、目標位置與角度誤差。
## 測試條件（虛擬測試用範例）：
##   自由觀看     ：不放目標，記錄自然看東西的眼動
##   世界固定目標 ：空間裡固定位置的小球（頭動球不動）
##   頭部固定目標 ：跟著頭的小球（像貼在畫面上，ScreenStabilized）
##   移動球追視   ：在面前 8 字形移動的小球（MovingSphere）
## 存成 CSV（Excel 可開）：Quest 在 App 資料夾，電腦在「文件\資料助秘眼動追蹤」。

const MODES := [["free", "自由觀看"], ["world", "世界固定目標"], ["head", "頭部固定目標"], ["moving", "移動球追視"]]
const HZ := 30.0

var mode := "moving"
var dur := 20.0
var rec := false
var t := 0.0
var acc := 0.0
var rows: Array = []
var target: MeshInstance3D
var _t_base := Vector3.ZERO
var info: Label
var table: Label
var stats: Label
var _mode_btns := {}
var last_file := ""


func _ready() -> void:
	title("眼動紀錄器", "選一個測試條件，按「開始紀錄」。資料每秒 30 筆，存成 CSV 表格可用 Excel 分析。")
	var h := Ui.hbox(body, 10)
	for m in MODES:
		var b := Ui.button(h, m[1], _set_mode.bind(m[0]), 26)
		_mode_btns[m[0]] = b
	var h2 := Ui.hbox(body, 10)
	Ui.label(h2, "時間：", 26)
	for s in [10, 20, 60]:
		Ui.button(h2, "%d 秒" % s, func(): dur = s; _refresh(), 24)
	Ui.spacer(h2)
	Ui.button(h2, "● 開始紀錄", start, 28, Ui.BAD)
	Ui.button(h2, "停止並儲存", stop, 26)
	stats = Ui.label(body, "", 28, Ui.TEAL, true)
	var box := Ui.boxed(body, Color(0, 0, 0, 0.3), 16)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table = Ui.label(box, "", 20, Ui.MUTED, true)
	table.add_theme_font_override("font", SystemFont.new())
	info = Ui.label(body, "", 24, Ui.MUTED, true)
	_set_mode("moving")


func _set_mode(m: String) -> void:
	mode = m
	for k in _mode_btns:
		(_mode_btns[k] as Button).modulate = Color(1, 1, 1) if k == m else Color(1, 1, 1, 0.55)
	_refresh()


func _refresh() -> void:
	stats.text = "條件：%s　時間：%d 秒　眼睛：%s" % [_mname(), dur, Eye.source_text()]
	if last_file != "":
		info.text = "上次存檔：" + last_file


func _mname() -> String:
	for m in MODES:
		if m[0] == mode:
			return m[1]
	return mode


func start() -> void:
	rows.clear()
	t = 0.0
	acc = 0.0
	rec = true
	_make_target()
	Snd.play("chime")


func _make_target() -> void:
	_kill_target()
	if mode == "free" or App.main == null:
		return
	target = Kit.sphere(App.main, 0.03, Vector3.ZERO, Kit.emit(Color(1.0, 0.75, 0.2), 3.0))
	target.top_level = true
	var u = App.main.user
	var yaw: float = u.head_yaw()
	var hp: Vector3 = u.head_pos()
	var p := panel()
	# 放在視窗旁邊（不被視窗擋住）：視窗右邊 0.5 公尺
	_t_base = hp + Vector3(-sin(yaw + 0.5), -0.05, -cos(yaw + 0.5)) * 1.6
	if p:
		_t_base = p.global_position + p.global_transform.basis.x * (p.width_m() / 2 + 0.45)
	target.global_position = _t_base


func _kill_target() -> void:
	if target and is_instance_valid(target):
		target.queue_free()
	target = null


func _process(dt: float) -> void:
	if not rec:
		return
	t += dt
	var u = App.main.user if App.main else null
	if target and u:
		match mode:
			"head":
				target.global_position = u.head_pos() + u.head.global_transform.basis * Vector3(0.35, -0.05, -1.4)
			"moving":
				var k := t * 0.9
				var r: Vector3 = u.head.global_transform.basis.x
				r.y = 0
				r = r.normalized()
				target.global_position = _t_base + r * sin(k) * 0.35 + Vector3.UP * sin(k * 2.0) * 0.18
	acc += dt
	while acc >= 1.0 / HZ:
		acc -= 1.0 / HZ
		_sample(u)
	stats.text = "● 紀錄中　%s　%.1f／%d 秒　%d 筆（%.0f 筆/秒）" % [_mname(), t, dur, rows.size(), rows.size() / maxf(t, 0.01)]
	if rows.size() % 6 == 0:
		_show_table()
	if t >= dur:
		stop()


func _sample(u) -> void:
	var o := Eye.origin
	var d := Eye.dir
	var hp: Vector3 = u.head_pos() if u else Vector3.ZERO
	var hf: Vector3 = u.look_dir() if u else Vector3.FORWARD
	var tp := target.global_position if target else Vector3.ZERO
	var err := rad_to_deg(d.angle_to((tp - o).normalized())) if target else -1.0
	rows.append([snappedf(t, 0.001), Eye.source, o.x, o.y, o.z, d.x, d.y, d.z, hp.x, hp.y, hp.z,
		rad_to_deg(atan2(-hf.x, -hf.z)), rad_to_deg(asin(clampf(hf.y, -1, 1))), Eye.hit.x, Eye.hit.y, Eye.hit.z,
		tp.x if target else "", tp.y if target else "", tp.z if target else "", snappedf(err, 0.01) if target else ""])


const HEAD := "time_s,source,gaze_ox,gaze_oy,gaze_oz,gaze_dx,gaze_dy,gaze_dz,head_x,head_y,head_z,head_yaw_deg,head_pitch_deg,hit_x,hit_y,hit_z,target_x,target_y,target_z,error_deg"


func _show_table() -> void:
	var lines := ["時間    來源   視線方向(x,y,z)          頭部角度(水平,垂直)   誤差°"]
	for r in rows.slice(maxi(0, rows.size() - 8)):
		lines.append("%6.2f  %-5s  (%.3f, %.3f, %.3f)   (%6.1f, %5.1f)   %s" % [r[0], r[1], r[5], r[6], r[7], r[11], r[12], str(r[19])])
	table.text = "\n".join(lines)


func stop() -> void:
	if not rec:
		return
	rec = false
	_kill_target()
	if rows.is_empty():
		return
	var errs := rows.filter(func(r): return typeof(r[19]) != TYPE_STRING).map(func(r): return float(r[19]))
	var mean := 0.0
	var within := 0
	for e in errs:
		mean += e
		if e <= 3.0:
			within += 1
	if errs.size() > 0:
		mean /= errs.size()
	last_file = _save_csv()
	if errs.size() > 0:
		App.record("practice", "眼動紀錄器：%s（平均誤差 %.1f°）" % [_mname(), mean], int(within * 100.0 / errs.size()), 100)
	else:
		App.record("heat", "眼動紀錄器：%s %d 筆" % [_mname(), rows.size()], rows.size(), rows.size())
	Snd.play("success")
	_show_table()
	stats.text = "完成：%d 筆、%.1f 秒%s" % [rows.size(), t, "、平均誤差 %.2f°、3° 以內 %d%%" % [mean, int(within * 100.0 / errs.size())] if errs.size() > 0 else ""]
	info.text = "已存檔：" + last_file


func _save_csv() -> String:
	var dir := "user://recordings"
	if OS.get_name() in ["Windows", "macOS", "Linux"]:
		dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("資料助秘眼動追蹤")
	DirAccess.make_dir_recursive_absolute(dir)
	var fn := dir.path_join("眼動紀錄_%s_%s.csv" % [mode, Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")])
	if App.test_mode:
		fn = OS.get_user_data_dir().path_join("test_recording.csv")
	var f := FileAccess.open(fn, FileAccess.WRITE)
	if f == null:
		return "（無法寫入 %s）" % fn
	f.store_string("﻿" + HEAD + "\n")
	for r in rows:
		f.store_string(",".join(r.map(func(v): return ("%.5f" % v) if typeof(v) == TYPE_FLOAT else str(v))) + "\n")
	f.close()
	return ProjectSettings.globalize_path(fn)


func demo_run() -> String:
	dur = 3.0
	start()
	while rec:
		await get_tree().process_frame
	return stats.text + "｜" + last_file


func on_close() -> void:
	if rec:
		stop()
	_kill_target()
