extends Node
## 音效管理:2D / 3D 播放器对象池、同类音效限流、循环音(环境声、切割枪)、总音量。
## 音效文件在 res://sounds/ 里,命名为 名字_序号.wav(同名多个序号会随机选一个)。

const DIR := "res://sounds/"
const NAMES := [
	"rifle", "shotgun", "sniper", "rocket", "swing", "sledge", "cutter_loop", "place",
	"grenade_pin", "bomb_beep", "switch", "boom_big", "boom_med", "boom_small",
	"break_stone", "break_wood", "break_glass", "break_metal", "break_dirt", "break_leaf",
	"body_hit", "imp_stone", "imp_wood", "imp_glass", "imp_metal", "imp_dirt",
	"step_dirt", "step_stone", "step_wood", "step_metal", "jump", "land", "collapse",
	"ui_click", "amb_wind", "amb_subway", "amb_city",
	"pistol", "smg", "enemy_shot", "launcher", "railgun", "c4_beep", "hurt", "splash",
]

var banks := {}
var pool3d: Array = []
var pool2d: Array = []
var next3d := 0
var next2d := 0
var last_time := {}
var loops := {}
var master := 0.8
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	for n in NAMES:
		var arr: Array = []
		var i := 1
		while true:
			var path := "%s%s_%d.wav" % [DIR, n, i]
			if not ResourceLoader.exists(path):
				break
			arr.append(load(path))
			i += 1
		banks[n] = arr
	for _i in range(20):
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 110.0
		p.unit_size = 8.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		pool3d.append(p)
	for _i in range(8):
		var q := AudioStreamPlayer.new()
		add_child(q)
		pool2d.append(q)


func set_master(v: float) -> void:
	master = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	AudioServer.set_bus_mute(0, master <= 0.001)


func _gap_ms(sound: String) -> int:
	if sound.begins_with("imp_"):
		return 50
	if sound.begins_with("break_"):
		return 55
	if sound.begins_with("body_"):
		return 80
	if sound == "collapse":
		return 400
	return 0


func _allowed(sound: String) -> bool:
	var gap := _gap_ms(sound)
	if gap <= 0:
		return true
	var now := Time.get_ticks_msec()
	if now - int(last_time.get(sound, -100000)) < gap:
		return false
	last_time[sound] = now
	return true


func _pick(sound: String) -> AudioStream:
	var arr: Array = banks.get(sound, [])
	if arr.is_empty():
		return null
	return arr[rng.randi() % arr.size()]


## 3D 音效(有距离衰减)。unit 越大传得越远。
func play3d(sound: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, unit: float = 8.0) -> void:
	var s := _pick(sound)
	if s == null or not _allowed(sound):
		return
	var p: AudioStreamPlayer3D = pool3d[next3d]
	next3d = (next3d + 1) % pool3d.size()
	p.stream = s
	p.global_position = pos
	p.volume_db = vol_db
	p.unit_size = unit
	p.pitch_scale = pitch * rng.randf_range(0.94, 1.06)
	p.play()


## 2D 音效(玩家自己的枪声、脚步、界面)
func play2d(sound: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _pick(sound)
	if s == null or not _allowed(sound):
		return
	var p: AudioStreamPlayer = pool2d[next2d]
	next2d = (next2d + 1) % pool2d.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch * rng.randf_range(0.95, 1.05)
	p.play()


@warning_ignore("integer_division")
func _frames(s: AudioStreamWAV) -> int:
	var bytes_per_frame := (2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if s.stereo else 1)
	return s.data.size() / bytes_per_frame


func start_loop(key: String, sound: String, vol_db: float = 0.0) -> void:
	if loops.has(key):
		var cur: AudioStreamPlayer = loops[key]
		cur.volume_db = vol_db
		if not cur.playing:
			cur.play()
		return
	var arr: Array = banks.get(sound, [])
	if arr.is_empty():
		return
	var src := arr[0] as AudioStreamWAV
	if src == null:
		return
	var s := src.duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = _frames(s)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = vol_db
	add_child(p)
	loops[key] = p
	p.play()


func stop_loop(key: String) -> void:
	if loops.has(key):
		var p: AudioStreamPlayer = loops[key]
		p.stop()
