extends AppPage
## 時鐘：大字指針時鐘＋日期與星期，讓長時間戴頭盔的人知道時間。

var face: Control
var lbl: Label


func _ready() -> void:
	face = _Face.new()
	face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(face)
	lbl = Ui.label(body, "", 40)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _process(_dt: float) -> void:
	var d := Time.get_datetime_dict_from_system()
	lbl.text = "%d 年 %d 月 %d 日　星期%s\n%02d:%02d:%02d" % [d.year, d.month, d.day, "日一二三四五六"[d.weekday], d.hour, d.minute, d.second]
	face.queue_redraw()


class _Face:
	extends Control

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) * 0.45
		draw_circle(c, r, Color(1, 1, 1, 0.92))
		for i in 60:
			var a := i * TAU / 60.0
			var l := 0.12 if i % 5 == 0 else 0.05
			draw_line(c + Vector2(sin(a), -cos(a)) * r * (0.95 - l), c + Vector2(sin(a), -cos(a)) * r * 0.95, Color(0.15, 0.15, 0.17), 6 if i % 5 == 0 else 2)
		var d := Time.get_datetime_dict_from_system()
		var hands := [[(d.hour % 12 + d.minute / 60.0) / 12.0, 0.5, 14, Color(0.15, 0.15, 0.17)],
			[(d.minute + d.second / 60.0) / 60.0, 0.75, 9, Color(0.15, 0.15, 0.17)], [d.second / 60.0, 0.82, 4, Color(0.9, 0.3, 0.2)]]
		for h in hands:
			var a: float = h[0] * TAU
			draw_line(c, c + Vector2(sin(a), -cos(a)) * r * h[1], h[3], h[2], true)
		draw_circle(c, 14, Color(0.9, 0.3, 0.2))
