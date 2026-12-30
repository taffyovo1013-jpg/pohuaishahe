extends CharacterBody3D
## 可驾驶载具:摇杆前后=油门/倒车,左右=转向,跳=刹车,开火=主炮/喇叭
const TYPES := [
	{"name": "超级跑车", "speed": 45.0, "acc": 22.0, "turn": 2.2, "size": Vector3(1.9, 0.45, 4.2), "color": Color(0.85, 0.05, 0.05), "wheel": 0.36},
	{"name": "电动超级跑车", "speed": 52.0, "acc": 40.0, "turn": 2.3, "size": Vector3(1.95, 0.42, 4.3), "color": Color(0.92, 0.95, 1.0), "wheel": 0.36},
	{"name": "越野车", "speed": 30.0, "acc": 14.0, "turn": 1.9, "size": Vector3(2.0, 0.8, 4.0), "color": Color(0.9, 0.55, 0.05), "wheel": 0.55},
	{"name": "皮卡", "speed": 26.0, "acc": 11.0, "turn": 1.8, "size": Vector3(2.0, 0.7, 5.0), "color": Color(0.1, 0.25, 0.6), "wheel": 0.45},
	{"name": "摩托车", "speed": 40.0, "acc": 25.0, "turn": 2.8, "size": Vector3(0.45, 0.45, 2.0), "color": Color(0.08, 0.08, 0.09), "wheel": 0.34},
	{"name": "装甲车", "speed": 20.0, "acc": 8.0, "turn": 1.4, "size": Vector3(2.6, 1.3, 5.6), "color": Color(0.25, 0.32, 0.2), "wheel": 0.55, "gun": 0.6, "reload": 0.25, "ram": 1.2},
	{"name": "坦克", "speed": 14.0, "acc": 6.0, "turn": 1.2, "size": Vector3(3.2, 1.0, 6.0), "color": Color(0.33, 0.33, 0.2), "wheel": 0.0, "gun": 2.2, "reload": 1.8, "ram": 1.6},
	{"name": "轿车", "speed": 28.0, "acc": 13.0, "turn": 2.0, "size": Vector3(1.9, 0.6, 4.4), "color": Color(0.35,0.4,0.45), "wheel": 0.4, "parts": [[Vector3(1.7, 0.6, 2.2), Vector3(0, 0.3, 0.2), Color(0.15, 0.3, 0.45)]]},
	{"name": "警车", "speed": 38.0, "acc": 18.0, "turn": 2.1, "size": Vector3(1.9, 0.6, 4.5), "color": Color(0.06,0.06,0.08), "wheel": 0.4, "parts": [[Vector3(1.7, 0.6, 2.2), Vector3(0, 0.3, 0.2), Color(0.95, 0.95, 0.95)], [Vector3(0.5, 0.18, 0.3), Vector3(-0.3, 0.7, 0.2), Color(0.9, 0.05, 0.05)], [Vector3(0.5, 0.18, 0.3), Vector3(0.3, 0.7, 0.2), Color(0.1, 0.3, 1.0)]]},
	{"name": "出租车", "speed": 27.0, "acc": 12.0, "turn": 2.0, "size": Vector3(1.9, 0.6, 4.4), "color": Color(0.9,0.1,0.1), "wheel": 0.4, "parts": [[Vector3(1.7, 0.6, 2.2), Vector3(0, 0.3, 0.2), Color(0.95, 0.95, 0.95)], [Vector3(0.6, 0.22, 0.3), Vector3(0, 0.71, 0.2), Color(1.0, 0.8, 0.0)]]},
	{"name": "F1赛车", "speed": 60.0, "acc": 35.0, "turn": 2.6, "size": Vector3(0.8, 0.3, 4.6), "color": Color(0.9,0.2,0.05), "wheel": 0.38, "parts": [[Vector3(1.9, 0.08, 0.6), Vector3(0, -0.1, -2.2), Color(0.05, 0.05, 0.05)], [Vector3(1.6, 0.1, 0.5), Vector3(0, 0.55, 2.0), Color(0.05, 0.05, 0.05)], [Vector3(0.45, 0.4, 0.7), Vector3(0, 0.2, 0.3), Color(0.05, 0.05, 0.05)]], "wide": 1.0},
	{"name": "肌肉车", "speed": 42.0, "acc": 20.0, "turn": 1.8, "size": Vector3(2.0, 0.6, 4.8), "color": Color(0.95,0.5,0.0), "wheel": 0.44, "parts": [[Vector3(1.7, 0.5, 1.7), Vector3(0, 0.25, 0.7), Color(0.15, 0.3, 0.45)], [Vector3(0.6, 0.25, 0.9), Vector3(0, 0.12, -1.4), Color(0.05, 0.05, 0.05)]]},
	{"name": "卡丁车", "speed": 20.0, "acc": 18.0, "turn": 3.0, "size": Vector3(1.0, 0.2, 1.8), "color": Color(0.1,0.8,0.3), "wheel": 0.22, "parts": [[Vector3(0.5, 0.5, 0.15), Vector3(0, 0.25, 0.6), Color(0.05, 0.05, 0.05)], [Vector3(0.5, 0.05, 0.05), Vector3(0, 0.3, -0.2), Color(0.5, 0.5, 0.52)]], "wide": 0.7},
	{"name": "大巴", "speed": 18.0, "acc": 6.0, "turn": 1.2, "size": Vector3(2.6, 2.2, 8.5), "color": Color(0.9,0.7,0.1), "wheel": 0.55, "parts": [[Vector3(2.65, 0.8, 7.6), Vector3(0, -0.6, 0.2), Color(0.15, 0.3, 0.45)]], "ram": 0.9},
	{"name": "重型卡车", "speed": 20.0, "acc": 6.0, "turn": 1.1, "size": Vector3(2.6, 0.8, 8.0), "color": Color(0.6,0.08,0.08), "wheel": 0.65, "parts": [[Vector3(2.6, 1.8, 2.2), Vector3(0, 0.9, -2.8), null], [Vector3(2.6, 2.2, 5.0), Vector3(0, 1.1, 1.3), Color(0.95, 0.95, 0.95)]], "ram": 1.4},
	{"name": "消防车", "speed": 22.0, "acc": 8.0, "turn": 1.3, "size": Vector3(2.5, 1.3, 7.0), "color": Color(0.85,0.05,0.05), "wheel": 0.6, "parts": [[Vector3(2.5, 1.0, 2.0), Vector3(0, 0.5, -2.4), Color(0.15, 0.3, 0.45)], [Vector3(0.8, 0.2, 5.0), Vector3(0, 0.4, 0.9), Color(0.5, 0.5, 0.52)]], "ram": 1.0},
	{"name": "救护车", "speed": 30.0, "acc": 12.0, "turn": 1.7, "size": Vector3(2.2, 1.0, 5.2), "color": Color(0.95,0.95,0.95), "wheel": 0.45, "parts": [[Vector3(2.2, 0.9, 3.2), Vector3(0, 0.45, 0.9), null], [Vector3(2.25, 0.2, 3.25), Vector3(0, 0.4, 0.9), Color(0.9, 0.05, 0.05)], [Vector3(0.8, 0.18, 0.3), Vector3(0, 1.0, -0.4), Color(0.1, 0.3, 1.0)]]},
	{"name": "怪兽卡车", "speed": 28.0, "acc": 14.0, "turn": 1.8, "size": Vector3(2.4, 0.9, 4.6), "color": Color(0.5,0.1,0.8), "wheel": 1.1, "parts": [[Vector3(2.0, 0.8, 1.8), Vector3(0, 0.4, -0.2), Color(0.15, 0.3, 0.45)]], "ram": 1.3, "wide": 3.0},
	{"name": "推土机", "speed": 9.0, "acc": 5.0, "turn": 1.2, "size": Vector3(2.8, 1.1, 4.5), "color": Color(0.95,0.7,0.05), "wheel": 0.0, "parts": [[Vector3(1.6, 1.3, 1.6), Vector3(0, 0.65, 0.8), Color(0.15, 0.3, 0.45)], [Vector3(3.6, 1.4, 0.3), Vector3(0, -0.4, -2.7), Color(0.5, 0.5, 0.52)]], "ram": 1.8},
	{"name": "悍马机枪车", "speed": 30.0, "acc": 13.0, "turn": 1.8, "size": Vector3(2.4, 0.9, 4.6), "color": Color(0.6,0.52,0.35), "wheel": 0.6, "parts": [[Vector3(2.2, 0.7, 2.4), Vector3(0, 0.35, 0.4), Color(0.15, 0.3, 0.45)], [Vector3(0.5, 0.3, 0.5), Vector3(0, 0.85, 0.4), Color(0.05, 0.05, 0.05)], [Vector3(0.12, 0.12, 1.4), Vector3(0, 1.0, -0.4), Color(0.05, 0.05, 0.05)]], "gun": 0.35, "reload": 0.12},
]
const PAINTS := [["原厂", Color(0, 0, 0, 0)], ["红", Color.RED], ["橙", Color.ORANGE], ["黄", Color.YELLOW], ["绿", Color.GREEN], ["青", Color.CYAN], ["蓝", Color.BLUE], ["紫", Color.PURPLE], ["粉", Color.HOT_PINK], ["白", Color.WHITE], ["黑", Color(0.04, 0.04, 0.04)], ["金", Color.GOLD]]
const MOD_PATH := "user://cars.cfg"

var main
var index := 0
var mods := {}
var hp := 100.0
var nitro := 100.0
var nitro_finger := -1
var hud: Label
var nitro_btn: Label
var smoke: CPUParticles3D
var parts_mi: Array = []
var jets: Array = []
var hover_y := 0.0
var was_boost := false
var t: Dictionary
var speed := 0.0
var reload := 0.0
var cam: Camera3D


func setup(m, i: int) -> void:
	main = m
	index = i
	t = TYPES[i].duplicate()
	mods = load_mods(i)
	# 改装:引擎 / 涡轮 / 轮胎 / 装甲撞角
	t["speed"] *= 1.0 + 0.2 * mods["engine"]
	t["acc"] *= 1.0 + 0.3 * mods["turbo"]
	t["turn"] *= 1.0 + 0.15 * mods["tires"]
	if mods["ram"]:
		t["ram"] = maxf(t.get("ram", 0.0), 1.2)
	collision_layer = 0
	collision_mask = 121
	var s: Vector3 = t["size"]
	var lift: float = maxf(t["wheel"], 0.35)
	var paint: Color = PAINTS[mods["paint"]][1]
	var col: Color = t["color"] if paint.a == 0.0 else paint
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(s.x, s.y + lift, s.z)
	cs.shape = shape
	cs.position.y = (s.y + lift) * 0.5 + 0.05
	add_child(cs)
	var top := lift + s.y
	_box(s, Vector3(0, lift + s.y * 0.5, 0), col)
	if t["wheel"] > 0.0:
		var half: float = s.x * 0.5 * (1.0 if not t.has("wide") else 1.0 + t["wide"] * 0.15)
		if t["name"] == "F1赛车":
			half = 0.85
		var xs := [0.0] if t["name"] == "摩托车" else [-half, half]
		var zs := [-s.z * 0.33, s.z * 0.33]
		if t["name"] == "装甲车":
			zs = [-s.z * 0.35, 0.0, s.z * 0.35]
		for x in xs:
			for z in zs:
				_cyl(t["wheel"], 0.35 if s.x > 1.0 else 0.18, Vector3(x, t["wheel"], z), Vector3(0, 0, 90), Color(0.04, 0.04, 0.04))
	else:
		for x in [-s.x * 0.5, s.x * 0.5]:
			_box(Vector3(0.65, 0.8, s.z + 0.3), Vector3(x, 0.42, 0), Color(0.07, 0.07, 0.07))
	var glass := Color(0.15, 0.3, 0.45)
	match t["name"]:
		"超级跑车":
			_box(Vector3(1.5, 0.4, 1.6), Vector3(0, top + 0.2, 0.2), glass)
			_box(Vector3(1.8, 0.08, 0.4), Vector3(0, top + 0.35, 1.95), Color(0.05, 0.05, 0.05))
		"电动超级跑车":
			_box(Vector3(1.6, 0.42, 2.2), Vector3(0, top + 0.21, 0.1), glass)
			_box(Vector3(1.9, 0.06, 0.05), Vector3(0, top - 0.1, -s.z * 0.5 - 0.02), Color(0.2, 0.9, 1.0))
			_box(Vector3(1.9, 0.06, 0.05), Vector3(0, top - 0.1, s.z * 0.5 + 0.02), Color(1.0, 0.1, 0.15))
		"越野车":
			_box(Vector3(1.9, 0.8, 2.0), Vector3(0, top + 0.4, 0.4), glass)
			_box(Vector3(2.0, 0.1, 2.1), Vector3(0, top + 0.85, 0.4), col)
		"皮卡":
			_box(Vector3(1.9, 0.8, 1.5), Vector3(0, top + 0.4, -0.6), glass)
			for x in [-0.95, 0.95]:
				_box(Vector3(0.1, 0.4, 2.2), Vector3(x, top + 0.2, 1.35), col)
		"摩托车":
			_box(Vector3(0.3, 0.15, 0.7), Vector3(0, top + 0.07, 0.3), Color(0.5, 0.05, 0.05))
			_box(Vector3(0.8, 0.06, 0.06), Vector3(0, top + 0.35, -0.6), Color.GRAY)
		"装甲车":
			_box(Vector3(2.4, 0.6, 2.8), Vector3(0, top + 0.3, 0.8), col)
			_box(Vector3(1.0, 0.4, 1.0), Vector3(0, top + 0.8, 0.2), col.darkened(0.2))
			_cyl(0.07, 1.6, Vector3(0, top + 0.8, -1.0), Vector3(90, 0, 0), Color.BLACK)
		"坦克":
			_box(Vector3(2.2, 0.8, 2.6), Vector3(0, top + 0.4, 0.4), col.darkened(0.15))
			_cyl(0.17, 3.8, Vector3(0, top + 0.45, -2.7), Vector3(90, 0, 0), col.darkened(0.3))
	_details(s, lift, col)
	for part in t.get("parts", []):
		_box(part[0], Vector3(0, top, 0) + part[1], col if part[2] == null else part[2])
	if mods["spoiler"]:
		_box(Vector3(s.x, 0.08, 0.45), Vector3(0, top + 0.5, s.z * 0.45), Color(0.05, 0.05, 0.05))
		for x in [-s.x * 0.35, s.x * 0.35]:
			_box(Vector3(0.08, 0.5, 0.1), Vector3(x, top + 0.25, s.z * 0.45), Color(0.05, 0.05, 0.05))
	if mods["neon"]:
		for x in [-s.x * 0.5 - 0.03, s.x * 0.5 + 0.03]:
			_box(Vector3(0.05, 0.07, s.z), Vector3(x, lift + 0.05, 0), Color(0.1, 1.0, 0.9), true)
	if mods["ram"]:
		_box(Vector3(s.x + 0.3, 0.5, 0.25), Vector3(0, lift + 0.15, -s.z * 0.5 - 0.15), Color(0.3, 0.3, 0.32))
	if mods["nitro"] or mods["fly"]:
		for x in [-s.x * 0.25, s.x * 0.25]:
			_cyl(0.14, 0.5, Vector3(x, lift + 0.3, s.z * 0.5 + 0.2), Vector3(90, 0, 0), Color(0.2, 0.5, 1.0))
	if mods["fly"]:
		# 跑车式冷气推进器:车底四角向下喷,车尾向后喷
		for x in [-s.x * 0.35, s.x * 0.35]:
			for z in [-s.z * 0.38, s.z * 0.38]:
				_cyl(0.16, 0.14, Vector3(x, lift - 0.02, z), Vector3.ZERO, Color(0.08, 0.08, 0.09))
				_jet(Vector3(x, lift - 0.12, z), Vector3.DOWN)
			_jet(Vector3(x * 0.7, lift + 0.3, s.z * 0.5 + 0.5), Vector3.BACK)
	smoke = CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.2
	puff.height = 0.4
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.12)
	puff.material = dark
	smoke.mesh = puff
	smoke.amount = 20
	smoke.direction = Vector3.UP
	smoke.gravity = Vector3(0, 2, 0)
	smoke.emitting = false
	smoke.position = Vector3(0, top + 0.2, -s.z * 0.35)
	add_child(smoke)
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	var vs: Vector2 = m.get_viewport().get_visible_rect().size
	var font := SystemFont.new()
	hud = Label.new()
	hud.add_theme_font_override("font", font)
	hud.add_theme_font_size_override("font_size", 24)
	hud.position = Vector2(vs.x * 0.4, 120)
	layer.add_child(hud)
	nitro_btn = Label.new()
	nitro_btn.add_theme_font_override("font", font)
	nitro_btn.add_theme_font_size_override("font_size", 28)
	nitro_btn.text = "氮气"
	nitro_btn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nitro_btn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.4, 1.0, 0.55)
	bg.set_corner_radius_all(60)
	nitro_btn.add_theme_stylebox_override("normal", bg)
	nitro_btn.size = Vector2(120, 120)
	nitro_btn.position = Vector2(vs.x * 0.72, vs.y * 0.35)
	nitro_btn.visible = mods["nitro"] or mods["fly"]
	layer.add_child(nitro_btn)
	cam = Camera3D.new()
	cam.top_level = true
	cam.fov = 75.0
	add_child(cam)


func _mi(mesh: Mesh, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if col.is_equal_approx(Color(0.15, 0.3, 0.45)):
		# 车窗:深色高反光
		mat.albedo_color = Color(0.05, 0.1, 0.16)
		mat.metallic = 0.9
		mat.roughness = 0.04
	elif col.get_luminance() < 0.06:
		# 轮胎和塑料件:哑光
		mat.roughness = 0.9
	else:
		# 车漆:金属漆 + 清漆层
		mat.metallic = 0.55
		mat.roughness = 0.25
		mat.clearcoat_enabled = true
		mat.clearcoat = 1.0
		mat.clearcoat_roughness = 0.08
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	parts_mi.append(mi)
	return mi


## 车灯、保险杠、裙边、后视镜、轮毂
func _details(s: Vector3, lift: float, col: Color) -> void:
	var front := -s.z * 0.5 - 0.02
	var rear := s.z * 0.5 + 0.02
	var mid := lift + s.y * 0.6
	var black := Color(0.03, 0.03, 0.03)
	var lx: float = s.x * 0.32
	for x in ([0.0] if t["name"] == "摩托车" else [-lx, lx]):
		_box(Vector3(minf(s.x * 0.22, 0.4), 0.12, 0.05), Vector3(x, mid, front), Color(1.0, 0.97, 0.85), true)
		_box(Vector3(minf(s.x * 0.22, 0.4), 0.1, 0.05), Vector3(x, mid, rear), Color(1.0, 0.05, 0.05), true)
	if s.x < 1.0:
		return
	_box(Vector3(s.x + 0.06, 0.18, 0.2), Vector3(0, lift + 0.09, front + 0.06), black)
	_box(Vector3(s.x + 0.06, 0.18, 0.2), Vector3(0, lift + 0.09, rear - 0.06), black)
	for x in [-s.x * 0.5 - 0.01, s.x * 0.5 + 0.01]:
		_box(Vector3(0.05, 0.14, s.z * 0.7), Vector3(x, lift + 0.07, 0), black)
		_box(Vector3(0.2, 0.12, 0.14), Vector3(x * 1.1, lift + s.y + 0.1, -s.z * 0.15), col)
	if t["wheel"] > 0.0:
		var r: float = t["wheel"]
		var zs := [-s.z * 0.33, s.z * 0.33]
		if t["name"] == "装甲车":
			zs = [-s.z * 0.35, 0.0, s.z * 0.35]
		var half: float = s.x * 0.5 * (1.0 + t.get("wide", 0.0) * 0.15)
		if t["name"] == "F1赛车":
			half = 0.85
		for side in [-1.0, 1.0]:
			for z in zs:
				_cyl(r * 0.6, 0.04, Vector3(side * (half + 0.19), r, z), Vector3(0, 0, 90), Color(0.75, 0.77, 0.8))
				_cyl(r * 0.18, 0.07, Vector3(side * (half + 0.2), r, z), Vector3(0, 0, 90), col)


func _box(size: Vector3, pos: Vector3, col: Color, glow := false) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mi := _mi(m, pos, col)
	if glow:
		var mat: StandardMaterial3D = mi.material_override
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.0


static func load_mods(i: int) -> Dictionary:
	var d := {"paint": 0, "engine": 0, "turbo": 0, "tires": 0, "spoiler": false, "neon": false, "ram": false, "nitro": false, "fly": false}
	var cfg := ConfigFile.new()
	if cfg.load(MOD_PATH) == OK:
		for key in d.keys():
			d[key] = cfg.get_value(str(i), key, d[key])
	return d


static func save_mod(i: int, key: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(MOD_PATH)
	cfg.set_value(str(i), key, value)
	cfg.save(MOD_PATH)


func _cyl(r: float, h: float, pos: Vector3, rot: Vector3, col: Color) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	_mi(m, pos, col).rotation_degrees = rot


## 自己处理触摸,这样一边推摇杆一边按氮气也有效
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and nitro_btn.visible and nitro_btn.get_global_rect().has_point(e.position):
			nitro_finger = e.index
		elif not e.pressed and e.index == nitro_finger:
			nitro_finger = -1


func _jet(pos: Vector3, dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.09
	puff.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 0.95, 1.0)
	puff.material = mat
	p.mesh = puff
	p.amount = 24
	p.lifetime = 0.25
	p.direction = dir
	p.spread = 8.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 8.0
	p.local_coords = true
	p.emitting = false
	p.position = pos
	add_child(p)
	jets.append(p)


func damage(amount: float) -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp -= amount * (0.3 if t.has("gun") or t.has("ram") else 1.0)
	# 外壳变形:随机撞歪一个部件
	if not parts_mi.is_empty():
		var mi: MeshInstance3D = parts_mi.pick_random()
		mi.rotation_degrees += Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		mi.position += Vector3(randf_range(-0.08, 0.08), -0.04, randf_range(-0.08, 0.08))
	smoke.emitting = hp < 50.0


func _physics_process(delta: float) -> void:
	if hp <= 0.0:
		var at := global_position + Vector3(0, 1.0, 0)
		var world = main.world
		if main.vehicle == self:
			main.leave_vehicle()
		else:
			queue_free()
		world.explode(at, 2.0)
		return
	reload = maxf(reload - delta, 0.0)
	var driven: bool = main.vehicle == self
	var gas := 0.0
	var steer := 0.0
	var brake := false
	if driven:
		var p = main.player
		gas = -p.touch_move.y
		steer = p.touch_move.x
		brake = p.touch_jump or Input.is_physical_key_pressed(KEY_SPACE)
		gas += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		steer += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		gas = clampf(gas, -1.0, 1.0)
		steer = clampf(steer, -1.0, 1.0)
	var boost: bool = driven and (mods["nitro"] or mods["fly"]) and nitro > 0.0 and (nitro_finger >= 0 or Input.is_physical_key_pressed(KEY_SHIFT))
	nitro = clampf(nitro + ((-12.0 if mods["fly"] else -25.0) if boost else 12.0) * delta, 0.0, 100.0)
	var target: float = gas * t["speed"] * (1.0 if gas > 0.0 else 0.35)
	var rate: float = t["acc"] if absf(gas) > 0.05 else 6.0
	if boost:
		target = t["speed"] * (1.8 if mods["nitro"] else 1.0)
		rate = t["acc"] * 3.0
	# 受损后变慢
	target *= 0.5 + 0.5 * clampf(hp / 60.0, 0.0, 1.0)
	if brake:
		target = 0.0
		rate = 40.0
	speed = move_toward(speed, target, rate * delta)
	# 坦克可以原地转向
	var grip := 1.0 if t["wheel"] == 0.0 else clampf(speed / 6.0, -1.0, 1.0)
	var turn: float = -steer * t["turn"] * grip * delta
	rotate_y(turn)
	var fwd := -global_transform.basis.z
	velocity = Vector3(fwd.x * speed, velocity.y - 20.0 * delta, fwd.z * speed)
	if mods["fly"]:
		if boost:
			# 起飞后悬停在离地约 5 米处,车身保持水平
			if not was_boost:
				hover_y = global_position.y + 5.0
			var want := clampf((hover_y - global_position.y) * 3.0, -4.0, 7.0)
			velocity.y = move_toward(velocity.y, want, 60.0 * delta)
		else:
			velocity.y = maxf(velocity.y, -5.0)  # 缓缓降落
		was_boost = boost
		for j in jets:
			j.emitting = boost
	var motion := Vector3(velocity.x, 0, velocity.z) * delta
	if is_on_floor() and test_move(global_transform, motion):
		var up := Vector3(0, 0.45, 0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
			global_position += up
	var before := absf(speed)
	var fall := -velocity.y
	move_and_slide()
	if is_on_floor() and fall > 12.0:
		damage((fall - 12.0) * 3.0)
	if is_on_wall() and before > 4.0:
		damage((before * absf(get_wall_normal().dot(fwd)) - 6.0) * 1.2)
		# 装甲车 / 坦克会撞开墙,其他车撞墙会停下
		if t.has("ram"):
			var front: float = t["size"].z * 0.5 + 0.3
			main.world.explode(global_position + fwd * signf(speed) * front + Vector3(0, 1.0, 0), t["ram"])
			speed *= 0.7
		else:
			speed = 0.0
	if global_position.y < -20.0:
		global_position = main.world.spawn_pos + Vector3(0, 2, 0)
		velocity = Vector3.ZERO
	if driven:
		hud.text = "车身 %d%%" % maxi(ceili(hp), 0)
		if mods["nitro"] or mods["fly"]:
			hud.text += "   氮气 %d%%" % int(nitro)
		var p = main.player
		p.rotation.y += turn
		p.global_position = global_position + Vector3(0, t["size"].y + 1.0, 0)
		p.velocity = Vector3.ZERO
		var back: float = t["size"].z + 3.0
		var yaw := Basis(Vector3.UP, p.rotation.y)
		cam.far = main.bigmap.view
		cam.global_position = global_position + yaw * Vector3(0, t["size"].y + 2.5, back)
		cam.look_at(global_position + Vector3(0, 1.2, 0))


func fire() -> void:
	if reload > 0.0 or not t.has("gun"):
		return
	reload = t["reload"]
	# 朝视角方向开炮
	var dir: Vector3 = -(Basis(Vector3.UP, main.player.rotation.y)).z
	var from: Vector3 = global_position + Vector3(0, t["size"].y + 1.0, 0) + dir * (t["size"].z * 0.5 + 1.0)
	var hit: Dictionary = main._ray_dir(from, dir, 200.0)
	main.sfx.play2d("rocket", -2.0)
	var end: Vector3 = from + dir * 200.0
	if not hit.is_empty():
		end = hit["position"]
		main.world.explode(end, t["gun"])
		for e in main.world.enemies.duplicate():
			if is_instance_valid(e):
				e.blast(end, t["gun"])
	main.world.spawn_tracer(from, end, Color(1.0, 0.7, 0.3), 0.06)
