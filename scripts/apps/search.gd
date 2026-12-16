extends AppPage
## 找找看（視覺搜尋）：一堆很像的字裡，找出唯一不一樣的那個，看著它捏一下。10 題計時。

const PAIRS := [["日", "曰"], ["未", "末"], ["土", "士"], ["己", "已"], ["人", "入"], ["大", "太"], ["王", "玉"],
	["天", "夫"], ["牛", "午"], ["木", "本"], ["千", "干"], ["田", "由"], ["刀", "力"], ["白", "百"]]

var grid: GridContainer
var info: Label
var round_ := 0
var odd := -1
var t0 := 0.0
var errors := 0
var playing := false


func _ready() -> void:
	title("找找看", "找出和其他不一樣的字，看著它捏一下。共 10 題，看看要幾秒！")
	var c := CenterContainer.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(c)
	grid = GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	c.add_child(grid)
	var h := Ui.hbox(body, 14)
	info = Ui.label(h, "按「開始」", 28)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.button(h, "開始（10 題）", start, 28, Ui.BLUE)


func start() -> void:
	round_ = 0
	errors = 0
	playing = true
	t0 = Time.get_ticks_msec() / 1000.0
	_next()


func _next() -> void:
	Ui.clear(grid)
	if round_ >= 10:
		playing = false
		var secs := Time.get_ticks_msec() / 1000.0 - t0
		var score := clampi(10 - errors, 0, 10)
		App.record("practice", "找找看（10 題，%.1f 秒）" % secs, score, 10)
		info.text = "完成！共 %.1f 秒，答錯 %d 次。" % [secs, errors]
		Snd.play("success")
		return
	var pr: Array = PAIRS[randi() % PAIRS.size()]
	var n := 28
	odd = randi() % n
	for i in n:
		var b := Ui.button(grid, pr[1] if i == odd else pr[0], _pick.bind(i), 56)
		b.custom_minimum_size = Vector2(130, 120)
	info.text = "第 %d／10 題　答錯 %d" % [round_ + 1, errors]


func _pick(i: int) -> void:
	if not playing:
		return
	if i == odd:
		Snd.play("pop")
		round_ += 1
		_next()
	else:
		errors += 1
		Snd.play("fail", 0.5)
		info.text = "第 %d／10 題　答錯 %d" % [round_ + 1, errors]
