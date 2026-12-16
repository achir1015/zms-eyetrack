extends AppPage
## 音樂：內建原創輕音樂（同系列自製曲目，無版權問題）。看著曲名捏一下播放。

var tracks: Array = []
var player := AudioStreamPlayer.new()
var cur := -1
var now: Label
var prog: ProgressBar
var vol: HSlider


func _ready() -> void:
	add_child(player)
	player.finished.connect(func(): play(cur + 1))
	var f := FileAccess.open("res://assets/music/tracks.json", FileAccess.READ)
	if f:
		tracks = JSON.parse_string(f.get_as_text())
	title("音樂", "看著曲名捏一下就播放")
	for i in tracks.size():
		var b := Ui.button(body, "♪  %s　—　%s" % [tracks[i].title, tracks[i].style], play.bind(i), 28)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Ui.spacer(body)
	now = Ui.label(body, "尚未播放", 28, Ui.TEAL)
	prog = ProgressBar.new()
	prog.show_percentage = false
	prog.custom_minimum_size = Vector2(0, 16)
	body.add_child(prog)
	var h := Ui.hbox(body, 12)
	Ui.button(h, "⏮", func(): play(cur - 1), 32)
	Ui.button(h, "⏯ 播放／暫停", toggle, 30, Ui.BLUE)
	Ui.button(h, "⏭", func(): play(cur + 1), 32)
	Ui.label(h, "音量", 26)
	vol = HSlider.new()
	vol.min_value = 0
	vol.max_value = 1
	vol.step = 0.01
	vol.value = float(App.settings.music_volume)
	vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol.custom_minimum_size = Vector2(0, 50)
	vol.value_changed.connect(func(v): App.settings.music_volume = v; player.volume_db = linear_to_db(maxf(v, 0.001)))
	h.add_child(vol)


func play(i: int) -> void:
	if tracks.is_empty():
		return
	cur = wrapi(i, 0, tracks.size())
	player.stream = load("res://assets/music/" + tracks[cur].file)
	player.volume_db = linear_to_db(maxf(float(App.settings.music_volume), 0.001))
	player.play()
	now.text = "正在播放：" + tracks[cur].title


func toggle() -> void:
	if cur < 0:
		play(0)
	else:
		player.stream_paused = not player.stream_paused


func _process(_dt: float) -> void:
	if player.playing and player.stream:
		prog.value = player.get_playback_position() / player.stream.get_length() * 100.0


func on_close() -> void:
	player.stop()
	App.save()
