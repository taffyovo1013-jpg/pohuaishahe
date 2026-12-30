extends Node3D
## 跨年夜(永夜):指令框输入 2027 进入并开始倒数、烟花
## 体素 0.4 米,192×192 格

static var autostart := false
const C := 96   # 地图中心
var world
var g := 5
var clock: Label3D
var title: Label3D
var running := false
var rng := RandomNumberGenerator.new()
var windows: Array = []    # [位置, 尺寸, 颜色]


func _box(a: Array, m: int) -> void:
	world.fill_box(a[0], a[1], a[2], a[3], a[4], a[5], m)


func build_city() -> void:
	var w = world
	_box([0, g - 1, 0, 191, g - 1, 191], w.M_ASPHALT)
	_box([56, g - 1, 60, 136, g - 1, 150], w.M_TILE)     # 广场
	rng.seed = 2027
	for x in range(8, 176, 24):
		for z in [8, 32, 160]:
			_tower(x, z, rng.randi_range(18, 44))
	for z in range(60, 140, 24):
		_tower(10, z, rng.randi_range(16, 34))
		_tower(164, z, rng.randi_range(16, 34))


func _tower(x: int, z: int, h: int) -> void:
	var w = world
	_box([x, g, z, x + 15, g + h, z + 15], w.M_CONCRETE)
	_box([x + 2, g, z + 2, x + 13, g + h - 1, z + 13], 0)
	var warm := [Color(1.0, 0.82, 0.45), Color(1.0, 0.92, 0.7), Color(0.55, 0.8, 1.0)]
	for y in range(g + 4, g + h - 2, 5):
		for i in [3, 8, 12]:
			for p in [[x + i, z - 0.05], [x + i, z + 16.05]]:
				if rng.randf() < 0.65:
					windows.append([Vector3(p[0], y, p[1]), Vector3(2, 2, 0.1), warm[rng.randi() % 3]])
			for p in [[x - 0.05, z + i], [x + 16.05, z + i]]:
				if rng.randf() < 0.65:
					windows.append([Vector3(p[0], y, p[1]), Vector3(0.1, 2, 2), warm[rng.randi() % 3]])


func build_plaza() -> void:
	var w = world
	# 钟楼
	_box([88, g, 64, 104, g + 40, 76], w.M_BRICK)
	_box([86, g + 41, 62, 106, g + 43, 78], w.M_WHITE)
	for i in 10:
		_box([87 + i, g + 44 + i, 63 + i / 2, 105 - i, g + 44 + i, 77 - i / 2], w.M_ROOF)
	_box([90, g + 27, 77, 102, g + 38, 77], w.M_WHITE)    # 钟面
	_box([93, g, 76, 99, g + 7, 76], w.M_DARKWOOD)
	for x in [62, 130]:
		for z in [86, 110, 134]:
			_box([x, g, z, x, g + 8, z], w.M_DARKWOOD)
			_box([x - 1, g + 9, z - 1, x + 1, g + 11, z + 1], w.M_RED)
			windows.append([Vector3(x + 0.5, g + 10, z + 0.5), Vector3(3.2, 1.6, 3.2), Color(1.0, 0.25, 0.1)])


func finish() -> void:
	world.shelter = self
	world.add_child(self)


func _pos(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, g + y, z) * world.VOX


func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


func _text(pos: Vector3, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font = SystemFont.new()
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 16
	l.modulate = col
	l.position = pos
	add_child(l)
	return l


func _ready() -> void:
	_night()
	var vx: float = world.VOX
	# 发光窗户和灯笼(同色合批,省性能)
	var groups := {}
	for it in windows:
		var key := str(it[1]) + str(it[2])
		if not groups.has(key):
			groups[key] = []
		groups[key].append(it)
	for list in groups.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := BoxMesh.new()
		mesh.size = list[0][1] * vx
		mesh.material = _glow(list[0][2])
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis(), list[i][0] * vx))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)
	# 星空和月亮
	var star := SphereMesh.new()
	star.radius = 0.12
	star.height = 0.24
	star.material = _glow(Color(0.9, 0.95, 1.0))
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = star
	sm.instance_count = 300
	var mid := _pos(C, 0, C)
	for i in 300:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.25, 1.0), randf_range(-1, 1)).normalized()
		sm.set_instance_transform(i, Transform3D(Basis(), mid + dir * 90.0))
	var sky := MultiMeshInstance3D.new()
	sky.multimesh = sm
	add_child(sky)
	var moon := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 4.0
	ball.height = 8.0
	ball.material = _glow(Color(1.0, 0.96, 0.8))
	moon.mesh = ball
	moon.position = mid + Vector3(-40, 50, -60)
	add_child(moon)
	clock = _text(_pos(96, 33, 78.2), 220, Color(0.1, 0.1, 0.15))
	clock.text = "23:59"
	title = _text(_pos(96, 52, 76), 200, Color(1.0, 0.85, 0.3))
	if autostart:
		autostart = false
		start_show()


func _night() -> void:
	var main = world.get_parent()
	var sky: ProceduralSkyMaterial = main.env.sky.sky_material
	sky.sky_top_color = Color(0.01, 0.015, 0.06)
	sky.sky_horizon_color = Color(0.09, 0.07, 0.18)
	sky.ground_horizon_color = Color(0.09, 0.07, 0.18)
	sky.ground_bottom_color = Color(0.01, 0.01, 0.03)
	main.env.fog_light_color = Color(0.08, 0.07, 0.16)
	main.env.ambient_light_energy = 1.6
	main.env.glow_enabled = true
	main.sun.light_color = Color(0.55, 0.65, 1.0)
	main.sun.light_energy = 0.35


func start_show() -> void:
	if running:
		return
	running = true
	title.text = "倒数开始"
	await get_tree().create_timer(3.0).timeout
	for n in range(10, 0, -1):
		title.text = str(n)
		clock.text = "00:%02d" % n
		if world.sfx != null:
			world.sfx.play2d("bomb_beep", -6.0)
		await get_tree().create_timer(1.0).timeout
	clock.text = "00:00"
	title.text = "新年快乐 2027"
	for i in 60:     # 约 30 秒烟花
		for k in (5 if i % 10 == 0 or i > 50 else 2):
			_firework(_pos(rng.randf_range(30, 162), rng.randf_range(55, 95), rng.randf_range(20, 90)))
		if world.sfx != null and i % 2 == 0:
			world.sfx.play2d("boom_med", -10.0, randf_range(0.8, 1.3))
		title.modulate = Color.from_hsv(fmod(i * 0.07, 1.0), 0.45, 1.0)
		await get_tree().create_timer(0.5).timeout
	running = false


func _firework(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _glow(Color.from_hsv(randf(), 0.75, 1.0))
	p.mesh = mesh
	p.amount = 90
	p.lifetime = 2.0
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 10.0
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.gravity = Vector3(0, -3.0, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.6).timeout.connect(p.queue_free)


func touch_rects() -> Array:
	return []
