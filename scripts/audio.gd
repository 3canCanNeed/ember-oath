class_name AudioDirector
extends Node
## 背景音乐与音效：BGM 交叉淡入淡出、循环播放，SFX 多路复用。
## 曲目由 tools/music.py 程序化合成到 assets/audio/。

const BGM := {
	"title": "res://assets/audio/bgm_title.wav",
	"village": "res://assets/audio/bgm_village.wav",
	"field": "res://assets/audio/bgm_field.wav",
	"cave": "res://assets/audio/bgm_cave.wav",
	"battle": "res://assets/audio/bgm_battle.wav",
	"boss": "res://assets/audio/bgm_boss.wav",
	"ending": "res://assets/audio/bgm_ending.wav",
}
const SFX := {
	"select": "res://assets/audio/sfx_select.wav",
	"confirm": "res://assets/audio/sfx_confirm.wav",
	"hit": "res://assets/audio/sfx_hit.wav",
	"magic": "res://assets/audio/sfx_magic.wav",
	"heal": "res://assets/audio/sfx_heal.wav",
	"chest": "res://assets/audio/sfx_chest.wav",
	"victory": "res://assets/audio/sfx_victory.wav",
	"defeat": "res://assets/audio/sfx_defeat.wav",
}
const BGM_DB := -8.0
const SFX_DB := -5.0
const SILENCE_DB := -46.0

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _current_id := ""
var _streams := {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _fade_in: Tween
var _fade_out: Tween


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Bgm%d" % i
		add_child(p)
		_players.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		add_child(p)
		_sfx_players.append(p)


func _load_stream(path: String, loop: bool) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = load(path)
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			var frames := int(round(w.get_length() * float(w.mix_rate)))
			if frames > 0:
				w.loop_end = frames
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_streams[path] = s
	return s


## 切换到指定曲目；同一首正在播放时忽略。
func play_music(id: String, fade: float = 0.8) -> void:
	if id == _current_id and _players[_active].playing:
		return
	_current_id = id
	var stream := _load_stream(BGM.get(id, ""), true)
	if stream == null:
		return
	if _fade_in != null and _fade_in.is_valid():
		_fade_in.kill()
	if _fade_out != null and _fade_out.is_valid():
		_fade_out.kill()
	var old := _players[_active]
	var nxt := _players[1 - _active]
	_active = 1 - _active
	if old.playing:
		old.set_meta("leaving", true)
		_fade_out = create_tween()
		_fade_out.tween_property(old, "volume_db", SILENCE_DB, fade * 0.7)
		_fade_out.tween_callback(func() -> void:
			if old.get_meta("leaving", false):
				old.stop()
				old.set_meta("leaving", false))
	nxt.set_meta("leaving", false)
	nxt.stream = stream
	nxt.volume_db = SILENCE_DB
	nxt.play()
	_fade_in = create_tween()
	_fade_in.tween_property(nxt, "volume_db", BGM_DB, fade)


func stop_music(fade: float = 0.5) -> void:
	_current_id = ""
	if _fade_in != null and _fade_in.is_valid():
		_fade_in.kill()
	var cur := _players[_active]
	if not cur.playing:
		return
	_fade_out = create_tween()
	_fade_out.tween_property(cur, "volume_db", SILENCE_DB, fade)
	_fade_out.tween_callback(func() -> void: cur.stop())


func play_sfx(name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _load_stream(SFX.get(name, ""), false)
	if stream == null:
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = SFX_DB + vol_db
	p.pitch_scale = pitch
	p.play()


## 退出前调用：停掉所有播放并释放引用，避免退出时残留播放对象。
func shutdown() -> void:
	_current_id = ""
	if _fade_in != null and _fade_in.is_valid():
		_fade_in.kill()
	if _fade_out != null and _fade_out.is_valid():
		_fade_out.kill()
	for p in _players:
		p.stop()
		p.stream = null
	for p in _sfx_players:
		p.stop()
		p.stream = null
	_streams.clear()
