extends AppPage
## 常用語備忘：看著常用語捏一下（或注視停留），就會用大字顯示給旁邊的人看，並存進備忘錄。
## 設計給說話不方便的人（例如漸凍人、插管病人）：只要眼睛就能表達需求。

const PHRASES := ["我想喝水", "我想休息", "請幫我翻身", "我會痛", "我不舒服", "請叫護理師", "我想上廁所", "我很冷",
	"我很熱", "謝謝你", "好", "不要", "我想看電視", "請調整枕頭", "我想見家人", "我很好"]

var big: Label
var notes_box: VBoxContainer


func _ready() -> void:
	title("常用語備忘", "看著一句話捏一下，會大字顯示並記在備忘錄。手不方便可在「設定」打開「注視停留」。")
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Ui.card(Color(1, 1, 1, 0.92), 26, 20))
	body.add_child(pc)
	big = Ui.label(pc, "（請選一句話）", 64, Color(0.1, 0.1, 0.12))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var g := GridContainer.new()
	g.columns = 4
	body.add_child(g)
	for p in PHRASES:
		var b := Ui.button(g, p, _say.bind(p), 32)
		b.custom_minimum_size = Vector2(290, 82)
	var h := Ui.hbox(body, 10)
	Ui.label(h, "備忘錄（最近 6 筆）", 26, Ui.MUTED)
	Ui.spacer(h)
	Ui.button(h, "清除備忘錄", func(): App.settings.notes = []; App.save(); _notes(), 22)
	notes_box = Ui.vbox(body, 4)
	_notes()


func _say(p: String) -> void:
	big.text = p
	Snd.play("chime", 0.5)
	var n: Array = App.settings.notes
	n.append("%s　%s" % [Time.get_datetime_string_from_system(false, true).substr(11, 5), p])
	if n.size() > 50:
		n.pop_front()
	App.save()
	_notes()


func add_note(text: String) -> void:
	_say(text)


func _notes() -> void:
	Ui.clear(notes_box)
	var n: Array = App.settings.notes
	for s in n.slice(maxi(0, n.size() - 6)):
		Ui.label(notes_box, s, 24, Ui.MUTED)
