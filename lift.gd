extends Node3D
## 商场电梯:走到电梯旁会出现楼层按钮,点哪层就开到哪层
var names := ["B10 避难所", "B3 堡垒", "B2 停车场", "B1 超市", "1楼", "2楼", "3楼", "4楼", "5楼"]
const SPEED := 2.5

var vox := 0.2
var spacing := 16
var zero := 4
var at := Vector2(28, 74)
var ground := 56
var car: AnimatableBody3D
var target_y := 0.0
var ui: VBoxContainer
var status: Label


func _level_y(i: int) -> float:
	return (ground + spacing * (i - zero)) * vox


func _ready() -> void:
	car = AnimatableBody3D.new()
	car.collision_layer = 1
	car.collision_mask = 0
	var size := Vector3(12 * vox, 0.2, 12 * vox)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	car.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.65, 0.3)
	mat.metallic = 0.7
	mat.roughness = 0.3
	mi.material_override = mat
	car.add_child(mi)
	# 平台顶面与楼面齐平(略高一点避免闪烁)
	car.position = Vector3(at.x * vox, _level_y(zero) - 0.09, at.y * vox)
	add_child(car)
	target_y = car.position.y

	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	ui = VBoxContainer.new()
	var th := Theme.new()
	th.default_font = SystemFont.new()
	th.default_font_size = 22
	ui.theme = th
	ui.position = Vector2(16, 190)
	ui.visible = false
	layer.add_child(ui)
	status = Label.new()
	ui.add_child(status)
	var grid := GridContainer.new()
	grid.columns = 2
	ui.add_child(grid)
	for i in range(names.size() - 1, -1, -1):
		var b := Button.new()
		b.text = names[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(130, 46)
		b.pressed.connect(func():
			target_y = _level_y(i) - 0.09
			status.text = "前往 " + names[i])
		grid.add_child(b)


func _physics_process(delta: float) -> void:
	car.position.y = move_toward(car.position.y, target_y, SPEED * delta)


func update_ui(player_pos: Vector3) -> void:
	ui.visible = Vector2(player_pos.x - at.x * vox, player_pos.z - at.y * vox).length() < 3.0


func touch_rect() -> Rect2:
	return ui.get_global_rect() if ui.visible else Rect2()
