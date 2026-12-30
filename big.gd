extends Node3D
## 视距设置 + 1000x1000 米城市地图(原地图位于正中心,外围按玩家位置分块加载)
const HALF := 500.0
const CELL := 50.0
const PATH := "user://view.cfg"

var main
var bounds: Node
var plane: Node3D
var view := 300.0
var big := false
var outer: Node3D
var cells := {}


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		view = clampf(float(cfg.get_value("view", "far", view)), 100.0, 1500.0)
		big = bool(cfg.get_value("view", "big", big))
	_set_big(big)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("view", "far", view)
	cfg.set_value("view", "big", big)
	cfg.save(PATH)


func set_view(v: float) -> void:
	view = v
	save()


func toggle_big(on: bool) -> void:
	big = on
	save()
	_set_big(on)


func _center() -> Vector3:
	var w = main.world
	return Vector3(w.SX * w.VOX * 0.5, w.GROUND_TOP * w.VOX, w.SZ * w.VOX * 0.5)


func _set_big(on: bool) -> void:
	if main.world.water_y > -50.0:
		on = false  # 港口地图有海水,不支持大地图
	for s in bounds.get_children():
		s.set_deferred("disabled", on)
	if outer != null:
		outer.queue_free()
		outer = null
		cells.clear()
		if not on:
			main.player.global_position = main.world.spawn_pos
	plane.visible = not on
	if not on:
		return
	outer = Node3D.new()
	add_child(outer)
	var c := _center()
	var hx := c.x
	var hz := c.z
	var side := HALF - hx
	var end := HALF - hz
	var green := Color(0.16, 0.16, 0.18)  # 柏油路面
	# 原地图四周的四块地面
	_solid(outer, Vector3(side, 4.0, HALF * 2.0), Vector3(c.x - hx - side * 0.5, c.y - 2.0, c.z), green)
	_solid(outer, Vector3(side, 4.0, HALF * 2.0), Vector3(c.x + hx + side * 0.5, c.y - 2.0, c.z), green)
	_solid(outer, Vector3(hx * 2.0, 4.0, end), Vector3(c.x, c.y - 2.0, c.z - hz - end * 0.5), green)
	_solid(outer, Vector3(hx * 2.0, 4.0, end), Vector3(c.x, c.y - 2.0, c.z + hz + end * 0.5), green)
	# 地图最外边的墙
	for d in [-1.0, 1.0]:
		_solid(outer, Vector3(2.0, 60.0, HALF * 2.0), c + Vector3(d * HALF, 30.0, 0.0), Color.DIM_GRAY)
		_solid(outer, Vector3(HALF * 2.0, 60.0, 2.0), c + Vector3(0.0, 30.0, d * HALF), Color.DIM_GRAY)


func _solid(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)
	body.position = pos
	parent.add_child(body)


func _process(_delta: float) -> void:
	if main.player == null:
		return
	main.player.camera.far = view
	main.env.fog_density = minf(main.world.fog_density, 1.2 / view)
	if outer == null:
		return
	var c := _center()
	var p: Vector3 = main.player.global_position - c
	var here := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	var n := ceili(minf(view, 400.0) / CELL)
	for k in cells.keys():
		if absi(k.x - here.x) > n + 1 or absi(k.y - here.y) > n + 1:
			cells[k].queue_free()
			cells.erase(k)
	var made := 0
	for x in range(here.x - n, here.x + n + 1):
		for z in range(here.y - n, here.y + n + 1):
			var k := Vector2i(x, z)
			if made >= 2 or cells.has(k):
				continue
			cells[k] = _make_cell(k, c)
			made += 1


## 一个街区:四周是马路(中间画黄线),里面最多 4 栋带窗户的楼
func _make_cell(k: Vector2i, c: Vector3) -> Node3D:
	var node := Node3D.new()
	outer.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var base := Vector3(k.x * CELL, 0.0, k.y * CELL)
	if _free(base + Vector3(CELL * 0.5, 0, 0), Vector2(CELL, 1), c):
		_deco(node, Vector3(CELL, 0.04, 0.3), c + base + Vector3(CELL * 0.5, 0.02, 0), Color.GOLD)
	if _free(base + Vector3(0, 0, CELL * 0.5), Vector2(1, CELL), c):
		_deco(node, Vector3(0.3, 0.04, CELL), c + base + Vector3(0, 0.02, CELL * 0.5), Color.GOLD)
	for ix in 2:
		for iz in 2:
			var size := Vector3(rng.randf_range(10, 16), rng.randf_range(8, 45), rng.randf_range(10, 16))
			var at := base + Vector3(15.0 + ix * 20.0, size.y * 0.5, 15.0 + iz * 20.0)
			if not _free(at, Vector2(size.x, size.z), c):
				continue
			var col := Color.from_hsv(rng.randf(), 0.15, rng.randf_range(0.45, 0.8))
			_solid(node, size, c + at, col)
			var y := 3.0
			while y < size.y - 1.0:
				_deco(node, Vector3(size.x + 0.1, 1.2, size.z + 0.1), c + Vector3(at.x, y, at.z), Color(0.2, 0.35, 0.5))
				y += 4.0
	return node


## 不挡住中间的原地图,也不超出边界
func _free(at: Vector3, size: Vector2, c: Vector3) -> bool:
	if absf(at.x) < c.x + size.x * 0.5 + 4.0 and absf(at.z) < c.z + size.y * 0.5 + 4.0:
		return false
	return absf(at.x) + size.x * 0.5 < HALF and absf(at.z) + size.y * 0.5 < HALF


func _deco(parent: Node3D, size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
