extends AppPage
## 環境：Quest 真實房間透視（彩色）、虛擬客廳、星空。

func _ready() -> void:
	title("環境", "選擇背景。預設是虛擬客廳；主畫面下方也有「通透模式」開關。")
	for m in preload("res://scripts/env.gd").modes():
		var dis: bool = m[0] == "passthrough" and not App.xr
		var b := Ui.button(body, m[1] + ("（只有頭盔上可用）" if dis else ""), _choose.bind(m[0]), 32)
		b.disabled = dis
		b.custom_minimum_size = Vector2(0, 100)
	


func _choose(m: String) -> void:
	App.settings.env = m
	App.save()
	App.main.env.apply(m)
	App.main.refresh_pt_btn()
	Snd.play("click")
