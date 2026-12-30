extends Node3D
## 白宫地图:地面白宫 + B1 军械库 + B2 停车场/金库 + B3 振金避难所
## 体素 0.4 米,256×256 格 ≈ 100×100 米

const Shelter = preload("res://shelter.gd")   # 共用“核弹仅一次”
const DOOR_CODE := "0403"
const NUKE_CODE := "0515"

var world
var g := 34
var door: StaticBody3D
var vault: StaticBody3D
var plate: StaticBody3D
var door_open := false
var vault_open := false
var trap_open := false
var code := ""
var mode := ""
var pad: VBoxContainer
var pad_text: Label
var act: Button


func _box(a: Array, m: int) -> void:
	world.fill_box(a[0], a[1], a[2], a[3], a[4], a[5], m)


func build_lawn() -> void:
	var w = world
	_box([0, g - 1, 132, 255, g - 1, 255], w.M_GRASS)
	_box([120, g - 1, 130, 135, g - 1, 255], w.M_CONCRETE)   # 车道
	# 围栏(南面留大门)
	for x in range(8, 249, 3):
		if x < 118 or x > 137:
			_box([x, g, 230, x, g + 5, 230], w.M_METAL)
		_box([x, g, 8, x, g + 5, 8], w.M_METAL)
	for z in range(8, 231, 3):
		_box([8, g, z, 8, g + 5, z], w.M_METAL)
		_box([248, g, z, 248, g + 5, z], w.M_METAL)
	# 喷泉
	w.fill_cylinder(128, g, 190, 10, 2, w.M_WHITE)
	w.fill_cylinder(128, g + 1, 190, 8, 1, w.M_BLUE)
	w.fill_cylinder(128, g, 190, 2, 6, w.M_WHITE)
	for x in [40, 70, 186, 216]:
		for z in [150, 195]:
			w._build_tree(x, z, 8)


func build_house() -> void:
	var w = world
	_box([62, g - 1, 80, 194, g - 1, 130], w.M_TILE)
	# 外墙和屋顶
	_box([62, g, 80, 194, g + 25, 81], w.M_WHITE)
	_box([62, g, 129, 194, g + 25, 130], w.M_WHITE)
	_box([62, g, 80, 63, g + 25, 130], w.M_WHITE)
	_box([193, g, 80, 194, g + 25, 130], w.M_WHITE)
	_box([62, g + 26, 80, 194, g + 26, 130], w.M_WHITE)
	for x in range(63, 194, 3):   # 屋顶栏杆
		for z in [80, 130]:
			_box([x, g + 27, z, x, g + 28, z], w.M_WHITE)
	_box([62, g + 29, 80, 194, g + 29, 80], w.M_WHITE)
	_box([62, g + 29, 130, 194, g + 29, 130], w.M_WHITE)
	# 两排窗户
	for x in range(68, 190, 10):
		for y in [g + 3, g + 16]:
			_box([x, y, 129, x + 3, y + 6, 130], w.M_GLASS)
			_box([x, y, 80, x + 3, y + 6, 81], w.M_GLASS)
	# 正门
	_box([123, g, 129, 133, g + 10, 130], 0)
	# 门廊:6 根柱子 + 三角楣
	_box([104, g - 1, 131, 152, g - 1, 142], w.M_WHITE)
	for x in [106, 115, 122, 134, 141, 150]:
		w.fill_cylinder(x, g, 140, 1, 24, w.M_WHITE)
	_box([104, g + 24, 131, 152, g + 26, 142], w.M_WHITE)
	for i in 10:
		_box([104 + i * 2, g + 27 + i, 140, 152 - i * 2, g + 27 + i, 142], w.M_WHITE)
	# 旗杆和国旗
	_box([128, g + 27, 105, 128, g + 45, 105], w.M_METAL)
	for i in 7:
		_box([129, g + 38 + i, 105, 143, g + 38 + i, 105], w.M_RED if i % 2 == 0 else w.M_WHITE)
	_box([129, g + 41, 105, 135, g + 44, 105], w.M_BLUE)
	# 总统办公室(椭圆形)
	for x in range(83, 118):
		for z in range(82, 107):
			var d := pow((x - 100) / 17.0, 2) + pow((z - 94) / 12.0, 2)
			if d > 1.0:
				_box([x, g, z, x, g + 11, z], w.M_PLASTER)
	_box([83, g, 90, 89, g + 8, 97], 0)     # 通往密码门
	_box([97, g, 104, 104, g + 9, 107], 0)  # 办公室门
	_box([97, g, 84, 104, g + 3, 87], w.M_DARKWOOD)   # 总统办公桌
	_box([99, g, 82, 102, g + 6, 82], w.M_DARKWOOD)
	# 振金密室
	var v: int = w.M_VIBRANIUM
	_box([64, g - 2, 86, 82, g + 11, 102], v)
	_box([66, g, 88, 80, g + 9, 100], 0)
	_box([81, g, 90, 82, g + 8, 97], 0)     # 门洞
	# 地刺坑
	_box([82, g - 8, 89, 90, g - 1, 98], v)
	_box([83, g - 6, 90, 89, g - 1, 97], 0)


func build_under() -> void:
	var w = world
	var v: int = w.M_VIBRANIUM
	for f in [1, 2, 3]:
		var y: int = g - 10 * f
		var wall: int = v if f == 3 else w.M_CONCRETE
		_box([3, y - 1, 3, 252, y - 1, 252], wall)
		# 保留上方的地刺坑
		for by in range(y, y + 9):
			for z in range(4, 252):
				for x in range(4, 252):
					if f == 1 and x >= 82 and x <= 90 and z >= 89 and z <= 98 and by >= g - 8:
						continue
					w._set_raw(x, by, z, 0)
		_box([3, y, 3, 252, y + 8, 3], wall)
		_box([3, y, 252, 252, y + 8, 252], wall)
		_box([3, y, 3, 3, y + 8, 252], wall)
		_box([252, y, 3, 252, y + 8, 252], wall)
		for x in range(32, 240, 32):      # 承重柱
			for z in range(32, 240, 32):
				if x < 150 or x > 190 or z < 80 or z > 120:
					_box([x, y, z, x + 1, y + 8, z + 1], wall)
	# B1 军械库:成排军火箱
	for x in range(20, 141, 20):
		for z in range(140, 231, 18):
			w._crate(x, g - 10, z, 5, w.M_C_GREEN)
	# B2 停车场
	for x in range(20, 141, 24):
		for z in [150, 190]:
			var yc := g - 20
			var paint: int = w.M_BLUE if x % 48 == 20 else w.M_RED
			for dx in [0, 8]:
				_box([x + dx, yc, z, x + dx + 1, yc, z + 5], w.M_ASPHALT)
			_box([x, yc + 1, z, x + 9, yc + 2, z + 5], paint)
			_box([x + 2, yc + 3, z, x + 7, yc + 3, z + 5], w.M_GLASS)
	# B2 金库
	var y2 := g - 20
	_box([196, y2, 40, 240, y2 + 8, 90], v)
	_box([198, y2, 42, 238, y2 + 8, 88], 0)
	_box([196, y2, 60, 197, y2 + 7, 69], 0)
	for z in [46, 58, 70, 80]:
		_box([228, y2, z, 234, y2 + 2, z + 4], w.M_YELLOW)
	# B3 避难所:指挥桌、床、水箱
	var y3 := g - 30
	_box([110, y3, 150, 146, y3 + 2, 164], w.M_DARKWOOD)
	for x in range(30, 101, 14):
		_box([x, y3, 200, x + 6, y3 + 1, 212], w.M_WHITE)
		_box([x, y3 + 2, 200, x + 6, y3 + 2, 202], w.M_BLUE)
	for x in [190, 205, 220]:
		w.fill_cylinder(x, y3, 200, 5, 7, w.M_METAL)
	# 电梯井
	for f in [3, 2, 1, 0]:
		var y: int = g - 10 * f
		if f < 3:
			_box([170, y - 1, 96, 181, y - 1, 107], 0)
		_box([170, y, 96, 181, y + 8, 107], 0)
		_box([170, y, 95, 181, y + 8, 95], w.M_GLASS)
		_box([170, y, 108, 181, y + 8, 108], w.M_GLASS)


func finish() -> void:
	var lift = preload("res://lift.gd").new()
	lift.vox = world.VOX
	lift.ground = g
	lift.names = ["B3 避难所", "B2 停车场", "B1 军械库", "白宫"]
	lift.spacing = 10
	lift.zero = 3
	lift.at = Vector2(176, 102)
	world.lift = lift
	world.add_child(lift)
	world.shelter = self
	world.add_child(self)
	for p in [Vector3(100, 10, 94), Vector3(73, 8, 94), Vector3(150, 20, 110), Vector3(218, -13, 65)]:
		world.indoor_lights.append((p + Vector3(0, g, 0)) * world.VOX)
	for f in [1, 2, 3]:
		for x in [70, 180]:
			world.indoor_lights.append(Vector3(x, g - 10 * f + 7, 160) * world.VOX)


func _pos(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, g + y, z) * world.VOX


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = 0.8
	mat.roughness = 0.3
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _slab(size_vox: Vector3, pos: Vector3, col: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var size: Vector3 = size_vox * world.VOX
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(body, mesh, Vector3.ZERO, col)
	body.position = pos
	add_child(body)
	return body


func _label(text: String, pos: Vector3, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 12
	l.position = pos
	l.rotation.y = yaw
	add_child(l)


func _ready() -> void:
	var purple := Color(0.35, 0.25, 0.55)
	door = _slab(Vector3(2, 9, 8), _pos(82, 4.5, 94), purple)
	vault = _slab(Vector3(2, 8, 10), _pos(197, -16, 65), Color(0.95, 0.72, 0.2))
	plate = _slab(Vector3(7, 0.5, 8), _pos(86.5, -0.25, 94), Color(0.55, 0.55, 0.55))
	for x in range(84, 89, 2):
		for z in range(91, 97, 2):
			var spike := CylinderMesh.new()
			spike.top_radius = 0.0
			spike.bottom_radius = 0.2
			spike.height = 0.9
			_mesh(self, spike, _pos(x, -6, z) + Vector3(0.2, 0.45, 0.2), Color(0.8, 0.8, 0.85))
	var btn := BoxMesh.new()
	btn.size = Vector3(0.7, 1.0, 0.7)
	_mesh(self, btn, _pos(69, 0, 94) + Vector3(0, 0.5, 0), Color.RED)
	_label("总统办公室", _pos(100, 9, 82.2))
	_label("振金密码门", _pos(83.5, 10, 94), PI / 2.0)
	_label("核弹按钮", _pos(69, 6, 94), PI / 2.0)
	_label("金库", _pos(194, -13, 65), -PI / 2.0)
	_label("核弹密码 0515", _pos(236, -15, 65), -PI / 2.0)
	_label("B1 军械库", _pos(128, -4, 130))
	_label("B2 停车场", _pos(128, -14, 130))
	_label("B3 振金避难所", _pos(128, -23, 147))
	_make_ui()


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	var th := Theme.new()
	th.default_font = SystemFont.new()
	th.default_font_size = 22
	pad = VBoxContainer.new()
	pad.theme = th
	pad.position = Vector2(340, 170)
	pad.visible = false
	layer.add_child(pad)
	pad_text = Label.new()
	pad.add_child(pad_text)
	var grid := GridContainer.new()
	grid.columns = 3
	pad.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "确定"]:
		var b := Button.new()
		b.text = k
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 52)
		b.pressed.connect(_key.bind(k))
		grid.add_child(b)
	act = Button.new()
	act.theme = th
	act.position = Vector2(340, 190)
	act.custom_minimum_size = Vector2(240, 70)
	act.focus_mode = Control.FOCUS_NONE
	act.visible = false
	act.pressed.connect(_act)
	layer.add_child(act)


func _key(k: String) -> void:
	if k == "清除":
		code = ""
	elif k == "确定":
		var ok := code == (DOOR_CODE if mode == "door" else NUKE_CODE)
		code = ""
		if mode == "door":
			if ok:
				_set_door(true)
			else:
				_set_trap(true)
		elif ok:
			_launch()
		else:
			pad_text.text = "密码错误"
		return
	elif code.length() < 4:
		code += k
	pad_text.text = "密码: " + "●".repeat(code.length())


func _set_door(open: bool) -> void:
	door_open = open
	create_tween().tween_property(door, "position:y", _pos(0, -4.5 if open else 4.5, 0).y, 0.8)


func _set_trap(open: bool) -> void:
	trap_open = open
	plate.visible = not open
	plate.get_child(0).set_deferred("disabled", open)


func _near(at: Vector3, x: float, y: float, z: float, r: float) -> bool:
	return at.distance_to(_pos(x, y, z)) < r


func _process(_delta: float) -> void:
	var p = world.player_ref
	if p == null:
		return
	var at: Vector3 = p.global_position
	var vx: float = world.VOX
	# 掉进地刺坑:秒杀;复活后暗板合上
	if trap_open:
		if p.dead:
			pass
		elif at.y < (g - 3) * vx and _near(at, 86.5, -5, 94, 3.0):
			p.god = false
			p.damage(10000.0, at)
		elif not _near(at, 86.5, 0, 94, 4.0):
			_set_trap(false)
	# 进入密室后门自动关上
	if door_open and at.x < 79.0 * vx and _near(at, 73, 0, 94, 6.0):
		_set_door(false)
	var new_mode := ""
	if not door_open and not trap_open and _near(at, 86.5, 0, 94, 1.5):
		new_mode = "door"
	elif _near(at, 69, 0, 94, 2.0) and not Shelter.nuke_used:
		new_mode = "nuke"
	if new_mode != mode:
		mode = new_mode
		code = ""
		pad_text.text = "振金大门密码" if mode == "door" else "核弹密码(仅一次)"
	pad.visible = mode != ""
	var text := ""
	if not door_open and at.x < 81.0 * vx and _near(at, 79, 0, 94, 2.0):
		text = "开门离开"
	elif not vault_open and _near(at, 193, -20, 65, 3.0):
		text = "打开金库大门"
	act.text = text
	act.visible = text != ""


func _act() -> void:
	if act.text == "开门离开":
		_set_door(true)
	else:
		vault_open = true
		create_tween().tween_property(vault, "position:y", _pos(0, -24.5, 0).y, 2.0)


func touch_rects() -> Array:
	var out: Array = []
	for c in [pad, act]:
		if c.visible:
			out.append(c.get_global_rect())
	return out


func _launch() -> void:
	if Shelter.nuke_used:
		return
	Shelter.nuke_used = true
	await get_tree().create_timer(3.0).timeout
	# 密室、地下室里是安全的
	var p = world.player_ref
	var at: Vector3 = p.global_position
	var safe: bool = at.y < (g - 1) * world.VOX or _near(at, 73, 0, 94, 4.0)
	world.nuke(128, 105, 90.0, 8, safe)
