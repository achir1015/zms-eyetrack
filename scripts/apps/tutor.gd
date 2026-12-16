extends AppPage
## 使用教學：開始真人語音動態教學，或單獨看各段說明。

const TOPICS := [["看", "眼睛看著的圖示或按鈕會放大發亮，這叫「注視回饋」。"],
	["點", "看著目標，拇指和食指輕輕捏一下就是點選；手不方便可在設定打開「注視停留」或「刻意眨眼」。"],
	["捲動", "看著主畫面捏住不放，手往左右移動，就能翻頁。"],
	["搬視窗", "捏住視窗下方的橫條可以搬動；右下角的角落可以縮放；左下圓點關閉。"],
	["校正", "第一次使用請先做「眼動校正」，看 9 個點，之後視線會更準。"],
	["電腦版", "沒有頭盔時，滑鼠就是眼睛、左鍵是捏、右鍵拖曳轉頭；也可接 Tobii 眼動儀或用模擬眼動示範。"]]


func _ready() -> void:
	title("使用教學", "真人語音一步一步帶你操作")
	var b := Ui.button(body, "▶ 開始語音動態教學（約 2 分鐘）", func(): App.main.start_tutorial(), 34, Ui.WARM)
	b.custom_minimum_size = Vector2(0, 110)
	for t in TOPICS:
		var c := Ui.boxed(body, Ui.CARD, 18)
		Ui.label(c, t[0], 28, Ui.TEAL)
		Ui.label(c, t[1], 24, Ui.INK, true)
