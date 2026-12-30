extends Node3D
## B10 总统避难所:金库大门(密码) + 核弹按钮(仅一次)

const PASSWORD := "0403"
const DOOR_AT := Vector3(109.0, 6.0, 58.0)   # y 相对 B10 地面(体素)
const NUKE_AT := Vector3(72.0, 4.0, 58.0)

static var nuke_used := false   # 本次打开游戏只能用一次,重置地图也不会恢复

var world
var floor_y := 8
var door: StaticBody3D
var door_open := false
var code := ""
var door_ui: VBoxContainer
var door_text: Label
var nuke_ui: Button
var button_mesh: MeshInstance3D


func _pos(v: Vector3) -> Vector3:
	return (v + Vector3(0, floor_y, 0)) * world.VOX


func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, metal := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metal
	mat.roughness = 0.3
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _label(text: String, v: Vector3, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	l.font_size = 64
	l.pixel_size = 0.005
	l.outline_size = 12
	l.position = _pos(v)
	l.rotation.y = yaw
	add_child(l)


func _ready() -> void:
	var vx: float = world.VOX
	# 金库大门
	door = StaticBody3D.new()
	door.collision_layer = 1
	door.collision_mask = 0
	door.position = _pos(DOOR_AT)
	var size := Vector3(2, 12, 12) * vx
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	door.add_child(cs)
	var gold := Color(0.95, 0.72, 0.2)
	_box(door, size, Vector3.ZERO, gold)
	_box(door, Vector3(0.1, 1.2, 1.2), Vector3(-size.x * 0.5 - 0.05, 0, 0), gold.darkened(0.35))
	_box(door, Vector3(0.1, 0.15, 1.6), Vector3(-size.x * 0.5 - 0.12, 0, 0), gold.lightened(0.3))
	add_child(door)
	# 核弹按钮台
	_box(self, Vector3(1.0, 0.8, 1.0), _pos(Vector3(72, 2, 58)), Color(0.25, 0.25, 0.28))
	button_mesh = _box(self, Vector3(0.5, 0.2, 0.5), _pos(NUKE_AT) + Vector3(0, 0.1, 0), Color.RED, 0.2)
	_label("总统避难所", Vector3(64, 12, 50))
	_label("金库密码 0403", Vector3(64, 7, 18.2))
	_label("保险库", Vector3(107.8, 13, 58), -PI / 2.0)
	_label("核弹 500吨\n仅一次", Vector3(72, 9, 58), -PI / 2.0)
	_make_ui()


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	var th := Theme.new()
	th.default_font = SystemFont.new()
	th.default_font_size = 22

	door_ui = VBoxContainer.new()
	door_ui.theme = th
	door_ui.position = Vector2(340, 170)
	door_ui.visible = false
	layer.add_child(door_ui)
	door_text = Label.new()
	door_text.text = "金库大门:请输入密码"
	door_ui.add_child(door_text)
	var grid := GridContainer.new()
	grid.columns = 3
	door_ui.add_child(grid)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "确定"]:
		var b := Button.new()
		b.text = k
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 52)
		b.pressed.connect(_key.bind(k))
		grid.add_child(b)

	nuke_ui = Button.new()
	nuke_ui.theme = th
	nuke_ui.position = Vector2(340, 190)
	nuke_ui.custom_minimum_size = Vector2(280, 72)
	nuke_ui.focus_mode = Control.FOCUS_NONE
	nuke_ui.modulate = Color(1.0, 0.45, 0.4)
	nuke_ui.visible = false
	nuke_ui.pressed.connect(_launch)
	layer.add_child(nuke_ui)


func _key(k: String) -> void:
	if door_open:
		return
	if k == "清除":
		code = ""
	elif k == "确定":
		if code == PASSWORD:
			door_open = true
			door_text.text = "密码正确,大门打开"
			create_tween().tween_property(door, "position:y", door.position.y - 12.2 * world.VOX, 2.5)
			return
		code = ""
		door_text.text = "密码错误"
		return
	elif code.length() < 4:
		code += k
	door_text.text = "密码: " + "●".repeat(code.length())


func _process(_delta: float) -> void:
	var p = world.player_ref
	if p == null:
		return
	var at: Vector3 = p.global_position
	var same_floor := absf(at.y - floor_y * world.VOX) < 2.0
	door_ui.visible = same_floor and not door_open and at.distance_to(_pos(Vector3(105, 0, 58))) < 2.2
	nuke_ui.visible = same_floor and at.distance_to(_pos(Vector3(72, 0, 58))) < 2.2
	nuke_ui.disabled = nuke_used
	nuke_ui.text = "核弹已使用" if nuke_used else "☢ 发射核弹 500吨(仅一次)"


func touch_rects() -> Array:
	var out: Array = []
	for c in [door_ui, nuke_ui]:
		if c.visible:
			out.append(c.get_global_rect())
	return out


func _launch() -> void:
	if nuke_used:
		return
	nuke_used = true
	button_mesh.position.y -= 0.12
	await get_tree().create_timer(3.0).timeout
	_flash()
	world.nuke()


func _flash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color(1.0, 0.95, 0.8, 1.0)
	layer.add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.0, 3.0)
	tw.tween_callback(layer.queue_free)
