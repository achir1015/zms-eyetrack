extends AppPage
## 眼控鍵盤：大按鍵，看著捏一下（或注視停留）就打字。分頁：注音符號、英文數字、常用詞。
## 打好的字可「存到備忘錄」或大字顯示。

const ZHUYIN := ["ㄅ", "ㄆ", "ㄇ", "ㄈ", "ㄉ", "ㄊ", "ㄋ", "ㄌ", "ㄍ", "ㄎ", "ㄏ", "ㄐ", "ㄑ", "ㄒ", "ㄓ", "ㄔ", "ㄕ", "ㄖ", "ㄗ", "ㄘ", "ㄙ",
	"ㄧ", "ㄨ", "ㄩ", "ㄚ", "ㄛ", "ㄜ", "ㄝ", "ㄞ", "ㄟ", "ㄠ", "ㄡ", "ㄢ", "ㄣ", "ㄤ", "ㄥ", "ㄦ", "ˊ", "ˇ", "ˋ", "˙"]
const EN := "1234567890QWERTYUIOPASDFGHJKLZXCVBNM.,?!@"
const WORDS := ["我", "你", "他", "要", "不要", "想", "喝", "吃", "水", "飯", "痛", "睡覺", "廁所", "醫生", "護理師",
	"媽媽", "爸爸", "謝謝", "對不起", "早安", "晚安", "今天", "明天", "現在", "快", "慢", "冷", "熱", "開", "關", "電視", "手機"]

var text := ""
var disp: Label
var keys: GridContainer
var tab := "zhuyin"


func _ready() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Ui.card(Color(0, 0, 0, 0.35), 20, 16))
	body.add_child(pc)
	disp = Ui.label(pc, "", 46, Color.WHITE, true)
	var h := Ui.hbox(body, 10)
	for t in [["zhuyin", "注音符號"], ["en", "英文數字"], ["words", "常用詞"]]:
		Ui.button(h, t[1], _tab.bind(t[0]), 26)
	Ui.spacer(h)
	Ui.button(h, "空白", func(): _key(" "), 26)
	Ui.button(h, "⌫ 刪除", func(): text = text.substr(0, maxi(0, text.length() - 1)); _show(), 26)
	Ui.button(h, "清除", func(): text = ""; _show(), 26)
	Ui.button(h, "存到備忘錄", _save, 26, Ui.OK)
	keys = GridContainer.new()
	keys.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(keys)
	_tab("zhuyin")
	_show()


func _tab(t: String) -> void:
	tab = t
	Ui.clear(keys)
	var arr: Array = ZHUYIN if t == "zhuyin" else (Array(EN.split("")) if t == "en" else WORDS)
	keys.columns = 11 if t != "words" else 8
	for k in arr:
		var b := Ui.button(keys, k, _key.bind(k), 40 if t != "words" else 32)
		b.custom_minimum_size = Vector2(112 if t != "words" else 160, 96)


func _key(k: String) -> void:
	text += k
	_show()


func _show() -> void:
	disp.text = text + "｜"


func _save() -> void:
	if text.strip_edges() == "":
		return
	var n: Array = App.settings.notes
	n.append("%s　%s" % [Time.get_datetime_string_from_system(false, true).substr(11, 5), text.strip_edges()])
	App.save()
	Snd.play("success")
	disp.text = "已存到備忘錄：" + text
	text = ""
