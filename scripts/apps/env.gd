extends AppPage
## 環境：Quest 真實房間透視（彩色）、虛擬客廳、星空。

func _ready() -> void:
	title("環境", "選擇背景。Quest Pro 預設看得到真實房間（彩色透視）。")
	for m in preload("res://scripts/env.gd").modes():
		var dis: bool = m[0] == "passthrough" and not App.xr
		var b := Ui.button(body, m[1] + ("（只有頭盔上可用）" if dis else ""), _choose.bind(m[0]), 32)
		b.disabled = dis
		b.custom_minimum_size = Vector2(0, 100)
	Ui.button(body, "自動（頭盔＝透視、電腦＝客廳）", _choose.bind("auto"), 28)


func _choose(m: String) -> void:
	App.settings.env = m
	App.save()
	App.main.env.apply(m)
	Snd.play("click")
