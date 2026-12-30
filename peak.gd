extends Node3D
## 原创地图“山巅基地”:雪山顶玻璃豪宅 + 山腹机甲车间 + 密码金库
## 体素 0.5 米,304×304 格 ≈ 152×152 米

const CODE := "2026"
var world
var g := 16
var door: StaticBody3D
var opened := false
var typed := ""
var pad: VBoxContainer
var note: Label


func _box(a: Array, m: int) -> void:
	world.fill_box(a[0], a[1], a[2], a[3], a[4], a[5], m)


func _oval(cx: int, cz: int, rx: float, rz: float, y0: int, y1: int, m: int, ring := false) -> void:
	for x in range(cx - int(rx), cx + int(rx) + 1):
		for z in range(cz - int(rz), cz + int(rz) + 1):
			var d := Vector2((x - cx) / rx, (z - cz) / rz).length()
			if d <= 1.0 and (not ring or d > 1.0 - 1.6 / rz):
				var post: bool = ring and x % 8 == 0
				_box([x, y0, z, x, y1, z], world.M_WHITE if post else m)


func build_mountain() -> void:
	_box([0, g - 1, 0, 303, g - 1, 303], world.M_WHITE)   # 雪地
	for x in range(40, 265):
		for z in range(38, 263):
			var d := Vector2(x - 152, z - 150).length()
			var h := int(20.0 - maxf(0.0, d - 75.0) * 0.6)
			if h <= 0:
				continue
			if h > 1:
				_box([x, g, z, x, g + h - 2, z], world.M_CONCRETE)
			_box([x, g + h - 1, z, x, g + h - 1, z], world.M_WHITE)
	for p in [[30, 40], [270, 60], [40, 260], [265, 250], [25, 150], [280, 160]]:
		world._build_tree(p[0], p[1], 8)


func build_house() -> void:
	var w = world
	var b := g + 20
	_oval(152, 140, 42, 28, b - 1, b - 1, w.M_TILE)
	_oval(152, 140, 42, 28, b, b + 13, w.M_GLASS, true)
	_box([144, b, 164, 160, b + 8, 169], 0)                    # 正门
	_oval(152, 140, 48, 33, b + 14, b + 15, w.M_WHITE)         # 悬挑屋顶
	_oval(160, 132, 26, 18, b + 16, b + 25, w.M_GLASS, true)   # 观景层
	_oval(164, 130, 32, 22, b + 26, b + 27, w.M_WHITE)
	_box([138, b, 128, 152, b + 2, 132], w.M_DARKWOOD)         # 吧台
	for x in [136, 158]:
		_box([x, b, 148, x + 10, b + 1, 152], w.M_BLUE)        # 沙发
	# 直升机坪
	_oval(204, 178, 15, 15, b - 1, b - 1, w.M_ASPHALT)
	_box([198, b - 1, 170, 200, b - 1, 186], w.M_YELLOW)
	_box([208, b - 1, 170, 210, b - 1, 186], w.M_YELLOW)
	_box([201, b - 1, 177, 207, b - 1, 179], w.M_YELLOW)


func build_garage() -> void:
	var w = world
	var v: int = w.M_VIBRANIUM
	_box([108, g - 1, 118, 197, g - 1, 182], w.M_METAL)
	_box([110, g, 120, 195, g + 14, 180], 0)
	_box([144, g, 180, 160, g + 9, 290], 0)        # 进山隧道
	# 金库
	_box([170, g, 120, 195, g + 14, 148], v)
	_box([172, g, 122, 193, g + 12, 146], 0)
	_box([170, g, 130, 171, g + 9, 137], 0)
	for z in [124, 132, 140]:
		_box([186, g, z, 190, g + 2, z + 4], w.M_YELLOW)
	# 原创机甲
	var colors := [w.M_C_GREEN, w.M_BLUE, w.M_ORANGE]
	for i in 3:
		var x := 122 + i * 22
		var c: int = colors[i]
		_box([x, g, 166, x + 2, g + 4, 169], w.M_METAL)
		_box([x + 5, g, 166, x + 7, g + 4, 169], w.M_METAL)
		_box([x - 1, g + 5, 165, x + 8, g + 10, 170], c)
		_box([x - 4, g + 4, 166, x - 2, g + 10, 169], w.M_METAL)
		_box([x + 9, g + 4, 166, x + 11, g + 10, 169], w.M_METAL)
		_box([x + 2, g + 11, 166, x + 5, g + 13, 169], c)
		_box([x + 3, g + 12, 170, x + 4, g + 12, 170], w.M_YELLOW)
	# 电梯井
	_box([119, g, 126, 130, g + 19, 137], 0)


func finish() -> void:
	var lift = preload("res://lift.gd").new()
	lift.vox = world.VOX
	lift.ground = g + 20
	lift.names = ["机甲车间", "豪宅大厅"]
	lift.spacing = 20
	lift.zero = 1
	lift.at = Vector2(125, 132)
	world.lift = lift
	world.add_child(lift)
	world.shelter = self
	world.add_child(self)
	for p in [Vector3(130, 12, 150), Vector3(165, 12, 160), Vector3(182, 11, 134), Vector3(152, 32, 140)]:
		world.indoor_lights.append((p + Vector3(0, g, 0)) * world.VOX)


func _pos(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, g + y, z) * world.VOX


func _label(text: String, pos: Vector3, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	l.font_size = 64
	l.pixel_size = 0.007
	l.outline_size = 12
	l.position = pos
	l.rotation.y = yaw
	add_child(l)


func _ready() -> void:
	var size: Vector3 = Vector3(2, 10, 8) * world.VOX
	door = StaticBody3D.new()
	door.collision_layer = 1
	door.collision_mask = 0
	door.position = _pos(171, 5, 134)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	door.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.72, 0.2)
	mat.metallic = 0.9
	mi.material_override = mat
	door.add_child(mi)
	add_child(door)
	_label("金库", _pos(169, 12, 134), -PI / 2.0)
	_label("机甲车间", _pos(152, 12, 120.3))
	_label("金库密码 2026", _pos(110.3, 7, 160), PI / 2.0)
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	pad = VBoxContainer.new()
	var th := Theme.new()
	th.default_font = SystemFont.new()
	th.default_font_size = 22
	pad.theme = th
	pad.position = Vector2(340, 170)
	pad.visible = false
	layer.add_child(pad)
	note = Label.new()
	note.text = "金库密码"
	pad.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 3
	pad.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "确定"]:
		var btn := Button.new()
		btn.text = k
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(72, 52)
		btn.pressed.connect(_key.bind(k))
		grid.add_child(btn)


func _key(k: String) -> void:
	if k == "清除":
		typed = ""
	elif k == "确定":
		if typed == CODE:
			opened = true
			create_tween().tween_property(door, "position:y", _pos(0, -5.5, 0).y, 2.0)
		else:
			note.text = "密码错误"
		typed = ""
		return
	elif typed.length() < 4:
		typed += k
	note.text = "密码: " + "●".repeat(typed.length())


func _process(_delta: float) -> void:
	var p = world.player_ref
	if p != null:
		pad.visible = not opened and p.global_position.distance_to(_pos(167, 0, 134)) < 2.5


func touch_rects() -> Array:
	return [pad.get_global_rect()] if pad.visible else []
