extends RefCounted
## 程序生成的第一人称武器模型(用方块 / 圆柱 / 球拼装)和投掷物模型。
## 每个模型是朝向 -Z 的 Node3D,position 是相机空间里的持枪位置。
## 会开火的模型有子节点 "Muzzle",里面有隐藏的 "Flash" 枪口火光。

static var _mats: Dictionary = {}

const GLOVE := Color(0.12, 0.12, 0.13)
const SLEEVE := Color(0.22, 0.28, 0.2)
const STEEL := Color(0.16, 0.17, 0.19)
const GUN := Color(0.27, 0.28, 0.31)
const POLY := Color(0.08, 0.08, 0.09)
const WOOD := Color(0.42, 0.27, 0.14)
const BRASS := Color(0.75, 0.6, 0.2)
const OLIVE := Color(0.25, 0.32, 0.2)
const CYAN := Color(0.25, 0.85, 1.0)


## 武器 0-19
static func build(i: int) -> Node3D:
	if i >= 100:
		return _extra_model(EXTRA_MODELS[i - 100])
	match i:
		0:
			return _sledge()
		1:
			return _shotgun()
		2:
			return _pipe_bomb()
		3:
			return _rocket()
		4:
			return _builder()
		5:
			return _rifle()
		6:
			return _sniper()
		7:
			return _grenade()
		8:
			return _cutter()
		9:
			return _puppet_tool()
		10:
			return _pistol()
		11:
			return _smg()
		12:
			return _launcher()
		13:
			return _detonator()
		14:
			return _railgun()
		15:
			return _katana()
		16:
			return _fire_axe()
		17:
			return _spear()
		18:
			return _bat()
		19:
			return _thor_hammer()
	return Node3D.new()


## 投掷物 / 发射物模型:0 管状炸弹, 1 手雷, 2 榴弹, 3 C4
static func projectile(kind: int) -> Node3D:
	var r := Node3D.new()
	match kind:
		0:
			_pipe_body(r)
		1:
			_grenade_body(r)
		2:
			_shell_body(r)
		3:
			_c4_body(r)
	return r


# ---------------------------------------------------------------------------
# primitives
# ---------------------------------------------------------------------------

static func _mat(c: Color, metallic: float, rough: float, emit: float) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), metallic, rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


static func _finish(mi: MeshInstance3D, parent: Node3D, pos: Vector3, rot: Vector3) -> void:
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, metallic: float = 0.0, rough: float = 0.7, rot: Vector3 = Vector3.ZERO, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, metallic, rough, emit)
	_finish(mi, parent, pos, rot)
	return mi


## 默认沿 Z 轴的圆柱。radius 是前端(-Z)半径,back_radius 是后端半径(<0 表示相同)。
static func _cyl(parent: Node3D, radius: float, length: float, pos: Vector3, c: Color, metallic: float = 0.0, rough: float = 0.7, back_radius: float = -1.0, rot: Vector3 = Vector3(90.0, 0.0, 0.0), emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if back_radius < 0.0 else back_radius
	cm.height = length
	cm.radial_segments = 14
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = _mat(c, metallic, rough, emit)
	_finish(mi, parent, pos, rot)
	return mi


static func _sphere(parent: Node3D, radius: float, pos: Vector3, c: Color, metallic: float = 0.0, rough: float = 0.6, scl: Vector3 = Vector3.ONE, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 14
	sm.rings = 7
	mi.mesh = sm
	mi.material_override = _mat(c, metallic, rough, emit)
	_finish(mi, parent, pos, Vector3.ZERO)
	mi.scale = scl
	return mi


## 戴手套的手 + 带袖口的前臂
static func _hand(parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	_box(parent, Vector3(0.052, 0.05, 0.08), pos, GLOVE, 0.0, 0.85, rot)
	_box(parent, Vector3(0.012, 0.03, 0.05), pos + Vector3(0.0, 0.03, -0.01), GLOVE, 0.0, 0.85, rot)
	_box(parent, Vector3(0.064, 0.064, 0.05), pos + Vector3(0.012, -0.036, 0.075), Color(0.16, 0.2, 0.15), 0.0, 0.9, Vector3(-12.0, -5.0, 0.0))
	_box(parent, Vector3(0.07, 0.07, 0.3), pos + Vector3(0.03, -0.055, 0.25), SLEEVE, 0.0, 0.95, Vector3(-12.0, -5.0, 0.0))


static func _muzzle(parent: Node3D, pos: Vector3, c: Color = Color(1.0, 0.78, 0.3), size: float = 0.05) -> void:
	var m := Node3D.new()
	m.name = "Muzzle"
	m.position = pos
	parent.add_child(m)
	var f := MeshInstance3D.new()
	f.name = "Flash"
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	f.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	f.material_override = mat
	f.scale = Vector3(1.0, 1.0, 2.4)
	f.visible = false
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(f)


# ---------------------------------------------------------------------------
# 近战 / 工具
# ---------------------------------------------------------------------------

static func _sledge() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.26, -0.3, -0.5)
	r.rotation_degrees = Vector3(-24.0, 8.0, 0.0)
	_cyl(r, 0.021, 0.88, Vector3.ZERO, WOOD, 0.0, 0.65, 0.026)
	_cyl(r, 0.029, 0.22, Vector3(0.0, 0.0, 0.33), POLY, 0.0, 0.95)
	for k in range(4):
		_cyl(r, 0.031, 0.008, Vector3(0.0, 0.0, 0.26 + float(k) * 0.05), Color(0.05, 0.05, 0.05), 0.0, 0.9)
	_sphere(r, 0.032, Vector3(0.0, 0.0, 0.45), POLY, 0.0, 0.9, Vector3(1.0, 1.0, 0.7))
	_box(r, Vector3(0.1, 0.085, 0.085), Vector3(0.0, 0.0, -0.45), GUN, 0.8, 0.35)
	_box(r, Vector3(0.07, 0.11, 0.11), Vector3(0.13, 0.0, -0.45), STEEL, 0.85, 0.3)
	_box(r, Vector3(0.07, 0.11, 0.11), Vector3(-0.13, 0.0, -0.45), STEEL, 0.85, 0.3)
	_box(r, Vector3(0.02, 0.12, 0.12), Vector3(0.17, 0.0, -0.45), GUN, 0.85, 0.3)
	_box(r, Vector3(0.02, 0.12, 0.12), Vector3(-0.17, 0.0, -0.45), GUN, 0.85, 0.3)
	_box(r, Vector3(0.06, 0.02, 0.05), Vector3(0.0, 0.055, -0.45), STEEL, 0.8, 0.35)
	_hand(r, Vector3(0.0, 0.0, 0.3))
	return r


static func _melee_root() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.26, -0.3, -0.5)
	r.rotation_degrees = Vector3(-24.0, 8.0, 0.0)
	_hand(r, Vector3(0.0, 0.0, 0.3))
	return r


static func _katana() -> Node3D:
	var r := _melee_root()
	# 缠绳刀柄、刀镡、微弯刀身
	_cyl(r, 0.022, 0.24, Vector3(0.0, 0.0, 0.3), POLY, 0.0, 0.9)
	for k in range(6):
		_box(r, Vector3(0.047, 0.047, 0.008), Vector3(0.0, 0.0, 0.21 + k * 0.035), Color(0.5, 0.05, 0.05), 0.0, 0.8, Vector3(0.0, 0.0, 45.0))
	_cyl(r, 0.065, 0.014, Vector3(0.0, 0.0, 0.17), BRASS, 0.8, 0.35)
	for k in range(6):
		var z := 0.1 - k * 0.14
		var y := k * k * 0.0035
		var rot := Vector3(k * 1.4, 0.0, 0.0)
		_box(r, Vector3(0.01, 0.045, 0.145), Vector3(0.0, y, z), Color(0.75, 0.78, 0.82), 0.95, 0.15, rot)
		_box(r, Vector3(0.012, 0.008, 0.145), Vector3(0.0, y - 0.022, z), Color(0.95, 0.96, 1.0), 1.0, 0.05, rot)
	_box(r, Vector3(0.009, 0.03, 0.08), Vector3(0.0, 0.14, -0.69), Color(0.75, 0.78, 0.82), 0.95, 0.15, Vector3(35.0, 0.0, 0.0))
	return r


static func _fire_axe() -> Node3D:
	var r := _melee_root()
	_cyl(r, 0.024, 0.8, Vector3.ZERO, Color(0.8, 0.65, 0.25), 0.0, 0.6)
	_cyl(r, 0.03, 0.2, Vector3(0.0, 0.0, 0.33), POLY, 0.0, 0.95)
	var red := Color(0.75, 0.05, 0.03)
	_box(r, Vector3(0.05, 0.1, 0.11), Vector3(0.0, 0.0, -0.37), red, 0.3, 0.45)
	_box(r, Vector3(0.035, 0.09, 0.14), Vector3(0.0, -0.09, -0.37), red, 0.3, 0.45)
	_box(r, Vector3(0.018, 0.03, 0.19), Vector3(0.0, -0.148, -0.37), Color(0.8, 0.82, 0.85), 0.95, 0.15)
	_cyl(r, 0.004, 0.12, Vector3(0.0, 0.11, -0.37), red, 0.3, 0.45, 0.03)
	return r


static func _spear() -> Node3D:
	var r := _melee_root()
	_cyl(r, 0.018, 1.35, Vector3(0.0, 0.0, -0.15), WOOD, 0.0, 0.65)
	_cyl(r, 0.027, 0.07, Vector3(0.0, 0.0, -0.84), BRASS, 0.8, 0.35)
	# 红缨
	for k in range(10):
		var a := k * TAU / 10.0
		_box(r, Vector3(0.008, 0.008, 0.12), Vector3(cos(a) * 0.035, sin(a) * 0.035, -0.77), Color(0.85, 0.05, 0.05), 0.0, 0.9, Vector3(sin(a) * 18.0, -cos(a) * 18.0, 0.0))
	# 菱形枪头
	_box(r, Vector3(0.07, 0.014, 0.07), Vector3(0.0, 0.0, -0.92), Color(0.8, 0.82, 0.86), 0.95, 0.15, Vector3(0.0, 45.0, 0.0))
	_cyl(r, 0.002, 0.2, Vector3(0.0, 0.0, -1.06), Color(0.8, 0.82, 0.86), 0.95, 0.15, 0.035)
	return r


static func _bat() -> Node3D:
	var r := _melee_root()
	var c := Color(0.72, 0.52, 0.28)
	_cyl(r, 0.04, 0.5, Vector3(0.0, 0.0, -0.3), c, 0.0, 0.45, 0.022)
	_cyl(r, 0.022, 0.4, Vector3(0.0, 0.0, 0.15), c, 0.0, 0.45)
	_sphere(r, 0.04, Vector3(0.0, 0.0, -0.55), c, 0.0, 0.45, Vector3(1.0, 1.0, 0.7))
	_cyl(r, 0.025, 0.2, Vector3(0.0, 0.0, 0.27), POLY, 0.0, 0.95)
	_cyl(r, 0.033, 0.025, Vector3(0.0, 0.0, 0.38), c, 0.0, 0.5)
	return r


static func _thor_hammer() -> Node3D:
	var r := _melee_root()
	_cyl(r, 0.022, 0.5, Vector3(0.0, 0.0, 0.14), Color(0.3, 0.16, 0.08), 0.0, 0.8)
	for k in range(7):
		_cyl(r, 0.027, 0.012, Vector3(0.0, 0.0, 0.18 + k * 0.032), Color(0.16, 0.08, 0.04), 0.0, 0.9)
	var iron := Color(0.45, 0.47, 0.52)
	_box(r, Vector3(0.3, 0.18, 0.18), Vector3(0.0, 0.0, -0.2), iron, 0.9, 0.35)
	for x in [-0.155, 0.155]:
		_box(r, Vector3(0.02, 0.14, 0.14), Vector3(x, 0.0, -0.2), STEEL, 0.9, 0.3)
	# 蓝色闪电纹
	for k in range(4):
		_box(r, Vector3(0.06, 0.004, 0.012), Vector3(-0.075 + k * 0.05, 0.092, -0.2), CYAN, 0.0, 0.4, Vector3(0.0, 40.0 if k % 2 == 0 else -40.0, 0.0), 2.5)
	_box(r, Vector3(0.012, 0.06, 0.05), Vector3(0.0, -0.01, 0.42), Color(0.3, 0.16, 0.08), 0.0, 0.8)
	return r


static func _builder() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.19, -0.4)
	r.rotation_degrees = Vector3(0.0, -4.0, 0.0)
	_box(r, Vector3(0.09, 0.1, 0.3), Vector3.ZERO, Color(0.55, 0.57, 0.6), 0.4, 0.5)
	_box(r, Vector3(0.092, 0.025, 0.2), Vector3(0.0, 0.0, -0.02), Color(0.95, 0.55, 0.1), 0.2, 0.5)
	_cyl(r, 0.03, 0.12, Vector3(0.0, 0.0, -0.21), STEEL, 0.7, 0.4)
	_cyl(r, 0.036, 0.03, Vector3(0.0, 0.0, -0.27), CYAN, 0.0, 0.4, -1.0, Vector3(90.0, 0.0, 0.0), 1.5)
	_box(r, Vector3(0.07, 0.07, 0.07), Vector3(0.0, 0.1, -0.1), Color(0.62, 0.62, 0.6), 0.0, 0.9)
	_box(r, Vector3(0.05, 0.002, 0.04), Vector3(0.0, 0.056, 0.1), CYAN, 0.0, 0.4, Vector3.ZERO, 1.8)
	_box(r, Vector3(0.045, 0.11, 0.05), Vector3(0.0, -0.1, 0.08), POLY, 0.0, 0.8, Vector3(12.0, 0.0, 0.0))
	_hand(r, Vector3(0.0, -0.1, 0.08))
	return r


static func _cutter() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.19, -0.38)
	r.rotation_degrees = Vector3(0.0, -3.0, 0.0)
	_box(r, Vector3(0.07, 0.1, 0.3), Vector3.ZERO, Color(0.2, 0.22, 0.26), 0.5, 0.4)
	_box(r, Vector3(0.072, 0.03, 0.12), Vector3(0.0, 0.0, 0.05), CYAN, 0.0, 0.4, Vector3.ZERO, 1.6)
	_cyl(r, 0.026, 0.2, Vector3(0.0, 0.01, -0.25), STEEL, 0.8, 0.3)
	for cz in [-0.18, -0.24, -0.3]:
		_cyl(r, 0.04, 0.014, Vector3(0.0, 0.01, cz), GUN, 0.8, 0.3)
		_cyl(r, 0.042, 0.004, Vector3(0.0, 0.01, cz - 0.009), CYAN, 0.0, 0.3, -1.0, Vector3(90.0, 0.0, 0.0), 1.2)
	_cyl(r, 0.02, 0.03, Vector3(0.0, 0.01, -0.37), Color(0.4, 0.95, 1.0), 0.0, 0.3, -1.0, Vector3(90.0, 0.0, 0.0), 2.5)
	_box(r, Vector3(0.045, 0.06, 0.1), Vector3(0.0, 0.085, 0.06), Color(0.3, 0.32, 0.36), 0.5, 0.4)
	_box(r, Vector3(0.012, 0.012, 0.07), Vector3(0.0, 0.118, 0.06), CYAN, 0.0, 0.4, Vector3.ZERO, 1.6)
	_box(r, Vector3(0.048, 0.11, 0.05), Vector3(0.0, -0.1, 0.07), POLY, 0.0, 0.8, Vector3(12.0, 0.0, 0.0))
	_muzzle(r, Vector3(0.0, 0.01, -0.4), Color(0.4, 0.9, 1.0), 0.035)
	_hand(r, Vector3(0.0, -0.1, 0.07))
	return r


static func _puppet_tool() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.16, -0.15, -0.34)
	r.rotation_degrees = Vector3(0.0, 8.0, 0.0)
	_cyl(r, 0.055, 0.014, Vector3(0.0, -0.025, 0.0), Color(0.2, 0.2, 0.22), 0.6, 0.4, -1.0, Vector3.ZERO)
	_cyl(r, 0.05, 0.006, Vector3(0.0, -0.016, 0.0), Color(0.25, 0.95, 0.45), 0.0, 0.4, -1.0, Vector3.ZERO, 1.8)
	_box(r, Vector3(0.05, 0.065, 0.03), Vector3(0.0, 0.025, 0.0), Color(0.8, 0.2, 0.2), 0.0, 0.7)
	_sphere(r, 0.026, Vector3(0.0, 0.082, 0.0), Color(0.86, 0.68, 0.55), 0.0, 0.7)
	_box(r, Vector3(0.016, 0.055, 0.02), Vector3(0.036, 0.022, 0.0), Color(0.86, 0.68, 0.55), 0.0, 0.7)
	_box(r, Vector3(0.016, 0.055, 0.02), Vector3(-0.036, 0.022, 0.0), Color(0.86, 0.68, 0.55), 0.0, 0.7)
	_box(r, Vector3(0.02, 0.06, 0.022), Vector3(0.014, -0.025, 0.0), Color(0.2, 0.22, 0.32), 0.0, 0.7)
	_box(r, Vector3(0.02, 0.06, 0.022), Vector3(-0.014, -0.025, 0.0), Color(0.2, 0.22, 0.32), 0.0, 0.7)
	_hand(r, Vector3(0.0, -0.065, 0.04))
	return r


# ---------------------------------------------------------------------------
# 枪械
# ---------------------------------------------------------------------------

static func _pistol() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.17, -0.15, -0.34)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.036, 0.04, 0.2), Vector3(0.0, 0.03, -0.03), GUN, 0.7, 0.35)
	_box(r, Vector3(0.03, 0.012, 0.19), Vector3(0.0, 0.056, -0.03), STEEL, 0.8, 0.3)
	for gz in [0.03, 0.045, 0.06, 0.075]:
		_box(r, Vector3(0.038, 0.034, 0.004), Vector3(0.0, 0.034, gz), STEEL, 0.8, 0.3)
	_cyl(r, 0.0085, 0.05, Vector3(0.0, 0.032, -0.14), STEEL, 0.9, 0.25)
	_box(r, Vector3(0.034, 0.03, 0.15), Vector3(0.0, -0.002, -0.015), POLY, 0.2, 0.6)
	_box(r, Vector3(0.036, 0.1, 0.05), Vector3(0.0, -0.065, 0.045), POLY, 0.0, 0.85, Vector3(14.0, 0.0, 0.0))
	_box(r, Vector3(0.038, 0.012, 0.055), Vector3(0.0, -0.118, 0.052), STEEL, 0.6, 0.4, Vector3(14.0, 0.0, 0.0))
	_box(r, Vector3(0.006, 0.03, 0.05), Vector3(0.0, -0.025, -0.02), POLY, 0.1, 0.7)
	_box(r, Vector3(0.012, 0.016, 0.008), Vector3(0.0, 0.07, 0.06), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.006, 0.014, 0.008), Vector3(0.0, 0.068, -0.12), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.004, 0.02, 0.012), Vector3(0.0, 0.012, 0.0), STEEL, 0.5, 0.4)
	_muzzle(r, Vector3(0.0, 0.032, -0.18), Color(1.0, 0.8, 0.35), 0.035)
	_hand(r, Vector3(0.0, -0.07, 0.05))
	return r


static func _smg() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.17, -0.33)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.056, 0.08, 0.26), Vector3.ZERO, GUN, 0.6, 0.4)
	_box(r, Vector3(0.05, 0.02, 0.2), Vector3(0.0, 0.05, -0.01), STEEL, 0.7, 0.35)
	_box(r, Vector3(0.012, 0.016, 0.1), Vector3(0.032, 0.015, -0.02), POLY, 0.2, 0.6)
	_cyl(r, 0.011, 0.26, Vector3(0.0, 0.01, -0.28), STEEL, 0.85, 0.3)
	_cyl(r, 0.02, 0.2, Vector3(0.0, 0.01, -0.36), POLY, 0.4, 0.55)
	for sz in [-0.3, -0.34, -0.38, -0.42]:
		_cyl(r, 0.0205, 0.004, Vector3(0.0, 0.01, sz), STEEL, 0.6, 0.4)
	_box(r, Vector3(0.05, 0.04, 0.14), Vector3(0.0, -0.01, -0.16), POLY, 0.2, 0.6)
	_box(r, Vector3(0.03, 0.09, 0.04), Vector3(0.0, -0.08, -0.17), POLY, 0.0, 0.8)
	_box(r, Vector3(0.042, 0.19, 0.06), Vector3(0.0, -0.13, -0.02), POLY, 0.2, 0.7, Vector3(4.0, 0.0, 0.0))
	_box(r, Vector3(0.044, 0.03, 0.064), Vector3(0.0, -0.23, -0.018), BRASS, 0.7, 0.4, Vector3(4.0, 0.0, 0.0))
	_box(r, Vector3(0.05, 0.1, 0.05), Vector3(0.0, -0.085, 0.09), POLY, 0.0, 0.85, Vector3(15.0, 0.0, 0.0))
	_box(r, Vector3(0.005, 0.005, 0.18), Vector3(0.0, 0.0, 0.22), STEEL, 0.8, 0.35)
	_box(r, Vector3(0.005, 0.07, 0.005), Vector3(0.0, -0.03, 0.31), STEEL, 0.8, 0.35)
	_box(r, Vector3(0.04, 0.035, 0.06), Vector3(0.0, 0.085, -0.02), POLY, 0.3, 0.5)
	_box(r, Vector3(0.016, 0.016, 0.002), Vector3(0.0, 0.085, -0.052), Color(0.1, 1.0, 0.2), 0.0, 0.5, Vector3.ZERO, 2.0)
	_muzzle(r, Vector3(0.0, 0.01, -0.5), Color(1.0, 0.8, 0.35), 0.03)
	_hand(r, Vector3(0.0, -0.095, 0.09))
	_hand(r, Vector3(0.0, -0.075, -0.17))
	return r


static func _rifle() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.21, -0.2, -0.36)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.06, 0.085, 0.34), Vector3.ZERO, GUN, 0.6, 0.4)
	_box(r, Vector3(0.05, 0.03, 0.2), Vector3(0.0, 0.058, -0.02), STEEL, 0.6, 0.4)
	_box(r, Vector3(0.012, 0.02, 0.06), Vector3(0.032, 0.012, -0.04), POLY, 0.3, 0.5)
	_box(r, Vector3(0.064, 0.065, 0.2), Vector3(0.0, -0.004, -0.27), POLY, 0.1, 0.7)
	for hz in [-0.2, -0.24, -0.28, -0.32]:
		_box(r, Vector3(0.066, 0.02, 0.016), Vector3(0.0, -0.004, hz), Color(0.03, 0.03, 0.03), 0.0, 0.9)
	_box(r, Vector3(0.066, 0.012, 0.18), Vector3(0.0, 0.032, -0.27), STEEL, 0.6, 0.4)
	_cyl(r, 0.013, 0.2, Vector3(0.0, 0.012, -0.5), STEEL, 0.8, 0.3)
	_box(r, Vector3(0.03, 0.04, 0.03), Vector3(0.0, 0.03, -0.56), GUN, 0.7, 0.35)
	_cyl(r, 0.02, 0.07, Vector3(0.0, 0.012, -0.63), GUN, 0.8, 0.3)
	for fz in [-0.605, -0.63, -0.655]:
		_box(r, Vector3(0.044, 0.008, 0.008), Vector3(0.0, 0.012, fz), STEEL, 0.7, 0.4)
	_box(r, Vector3(0.008, 0.045, 0.008), Vector3(0.0, 0.058, -0.58), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.03, 0.03, 0.03), Vector3(0.0, 0.083, 0.1), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.036, 0.04, 0.07), Vector3(0.0, 0.092, -0.03), POLY, 0.3, 0.5)
	_box(r, Vector3(0.02, 0.02, 0.002), Vector3(0.0, 0.092, -0.066), Color(1.0, 0.1, 0.1), 0.0, 0.5, Vector3.ZERO, 2.0)
	_box(r, Vector3(0.055, 0.1, 0.22), Vector3(0.0, -0.025, 0.28), WOOD, 0.0, 0.55)
	_box(r, Vector3(0.057, 0.105, 0.015), Vector3(0.0, -0.025, 0.395), POLY, 0.0, 0.9)
	_box(r, Vector3(0.05, 0.12, 0.055), Vector3(0.0, -0.1, 0.1), POLY, 0.0, 0.8, Vector3(15.0, 0.0, 0.0))
	_box(r, Vector3(0.042, 0.1, 0.07), Vector3(0.0, -0.1, -0.075), POLY, 0.2, 0.7, Vector3(-8.0, 0.0, 0.0))
	_box(r, Vector3(0.042, 0.08, 0.07), Vector3(0.0, -0.18, -0.105), POLY, 0.2, 0.7, Vector3(-20.0, 0.0, 0.0))
	_box(r, Vector3(0.044, 0.02, 0.07), Vector3(0.0, -0.225, -0.13), BRASS, 0.7, 0.4, Vector3(-20.0, 0.0, 0.0))
	_box(r, Vector3(0.02, 0.012, 0.03), Vector3(0.0, 0.07, 0.15), STEEL, 0.6, 0.4)
	_muzzle(r, Vector3(0.0, 0.012, -0.72), Color(1.0, 0.8, 0.3), 0.05)
	_hand(r, Vector3(0.0, -0.11, 0.1))
	_hand(r, Vector3(0.0, -0.06, -0.28))
	return r


static func _shotgun() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.22, -0.2, -0.38)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.06, 0.09, 0.26), Vector3(0.0, 0.0, -0.02), STEEL, 0.6, 0.4)
	_box(r, Vector3(0.012, 0.035, 0.08), Vector3(0.032, 0.015, -0.04), POLY, 0.3, 0.6)
	_cyl(r, 0.017, 0.62, Vector3(0.0, 0.02, -0.46), GUN, 0.7, 0.35)
	_cyl(r, 0.013, 0.46, Vector3(0.0, -0.025, -0.38), STEEL, 0.7, 0.4)
	_cyl(r, 0.018, 0.012, Vector3(0.0, -0.025, -0.62), GUN, 0.8, 0.3)
	_box(r, Vector3(0.066, 0.055, 0.19), Vector3(0.0, -0.03, -0.26), WOOD, 0.0, 0.6)
	for gz in [-0.2, -0.23, -0.26, -0.29, -0.32]:
		_box(r, Vector3(0.068, 0.058, 0.004), Vector3(0.0, -0.03, gz), Color(0.2, 0.12, 0.06), 0.0, 0.8)
	_box(r, Vector3(0.054, 0.1, 0.3), Vector3(0.0, -0.025, 0.27), WOOD, 0.0, 0.55, Vector3(-5.0, 0.0, 0.0))
	_box(r, Vector3(0.056, 0.104, 0.016), Vector3(0.0, -0.034, 0.42), POLY, 0.0, 0.9, Vector3(-5.0, 0.0, 0.0))
	_box(r, Vector3(0.05, 0.11, 0.05), Vector3(0.0, -0.09, 0.07), WOOD, 0.0, 0.55, Vector3(15.0, 0.0, 0.0))
	_box(r, Vector3(0.04, 0.004, 0.07), Vector3(0.0, -0.05, 0.0), STEEL, 0.6, 0.4)
	_box(r, Vector3(0.006, 0.03, 0.006), Vector3(0.0, -0.04, 0.01), STEEL, 0.6, 0.4)
	_sphere(r, 0.007, Vector3(0.0, 0.046, -0.76), BRASS, 0.8, 0.3)
	_box(r, Vector3(0.035, 0.012, 0.012), Vector3(0.0, 0.052, -0.04), STEEL, 0.5, 0.4)
	_muzzle(r, Vector3(0.0, 0.02, -0.8), Color(1.0, 0.7, 0.25), 0.07)
	_hand(r, Vector3(0.0, -0.09, 0.08))
	_hand(r, Vector3(0.0, -0.065, -0.27))
	return r


static func _sniper() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.2, -0.3)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.055, 0.08, 0.3), Vector3.ZERO, STEEL, 0.6, 0.4)
	_cyl(r, 0.012, 0.66, Vector3(0.0, 0.015, -0.55), GUN, 0.8, 0.3)
	_cyl(r, 0.019, 0.08, Vector3(0.0, 0.015, -0.9), STEEL, 0.8, 0.3)
	for pz in [-0.875, -0.905]:
		_box(r, Vector3(0.042, 0.006, 0.01), Vector3(0.0, 0.015, pz), POLY, 0.3, 0.6)
	_box(r, Vector3(0.062, 0.06, 0.26), Vector3(0.0, -0.005, -0.27), POLY, 0.1, 0.7)
	_cyl(r, 0.026, 0.22, Vector3(0.0, 0.09, -0.02), POLY, 0.4, 0.4)
	_cyl(r, 0.037, 0.07, Vector3(0.0, 0.09, -0.16), POLY, 0.4, 0.4, 0.028)
	_cyl(r, 0.03, 0.06, Vector3(0.0, 0.09, 0.11), POLY, 0.4, 0.4, 0.036)
	_cyl(r, 0.032, 0.004, Vector3(0.0, 0.09, -0.197), Color(0.3, 0.5, 1.0), 0.0, 0.1, -1.0, Vector3(90.0, 0.0, 0.0), 0.8)
	_cyl(r, 0.012, 0.02, Vector3(0.0, 0.122, -0.02), STEEL, 0.7, 0.4, -1.0, Vector3.ZERO)
	_cyl(r, 0.012, 0.02, Vector3(0.03, 0.09, -0.02), STEEL, 0.7, 0.4, -1.0, Vector3(0.0, 0.0, 90.0))
	_box(r, Vector3(0.02, 0.03, 0.03), Vector3(0.0, 0.055, -0.08), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.02, 0.03, 0.03), Vector3(0.0, 0.055, 0.06), STEEL, 0.5, 0.4)
	_cyl(r, 0.007, 0.07, Vector3(0.05, 0.02, 0.08), STEEL, 0.8, 0.3, -1.0, Vector3(0.0, 0.0, 90.0))
	_sphere(r, 0.014, Vector3(0.09, 0.02, 0.08), POLY, 0.2, 0.6)
	_box(r, Vector3(0.05, 0.11, 0.32), Vector3(0.0, -0.02, 0.3), POLY, 0.1, 0.7)
	_box(r, Vector3(0.04, 0.03, 0.14), Vector3(0.0, 0.04, 0.3), POLY, 0.1, 0.7)
	_box(r, Vector3(0.052, 0.112, 0.012), Vector3(0.0, -0.02, 0.46), POLY, 0.0, 0.95)
	_box(r, Vector3(0.048, 0.11, 0.05), Vector3(0.0, -0.1, 0.1), POLY, 0.0, 0.8, Vector3(15.0, 0.0, 0.0))
	_box(r, Vector3(0.04, 0.08, 0.06), Vector3(0.0, -0.075, -0.07), POLY, 0.2, 0.7)
	_box(r, Vector3(0.006, 0.12, 0.006), Vector3(0.03, -0.07, -0.5), STEEL, 0.6, 0.4, Vector3(0.0, 0.0, 20.0))
	_box(r, Vector3(0.006, 0.12, 0.006), Vector3(-0.03, -0.07, -0.5), STEEL, 0.6, 0.4, Vector3(0.0, 0.0, -20.0))
	_muzzle(r, Vector3(0.0, 0.015, -0.98), Color(1.0, 0.85, 0.4), 0.06)
	_hand(r, Vector3(0.0, -0.1, 0.1))
	_hand(r, Vector3(0.0, -0.06, -0.26))
	return r


static func _rocket() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.19, -0.5)
	r.rotation_degrees = Vector3(0.0, 2.0, 0.0)
	_cyl(r, 0.06, 0.85, Vector3.ZERO, OLIVE, 0.2, 0.6)
	_cyl(r, 0.06, 0.14, Vector3(0.0, 0.0, 0.5), GUN, 0.6, 0.4, 0.085)
	_cyl(r, 0.035, 0.14, Vector3(0.0, 0.0, -0.49), STEEL, 0.6, 0.4, 0.065)
	_cyl(r, 0.065, 0.03, Vector3(0.0, 0.0, -0.3), STEEL, 0.6, 0.4)
	_cyl(r, 0.065, 0.03, Vector3(0.0, 0.0, 0.2), STEEL, 0.6, 0.4)
	_cyl(r, 0.0615, 0.05, Vector3(0.0, 0.0, -0.1), Color(0.9, 0.75, 0.1), 0.0, 0.6)
	_box(r, Vector3(0.03, 0.06, 0.1), Vector3(0.0, 0.085, 0.02), POLY, 0.3, 0.7)
	_box(r, Vector3(0.012, 0.03, 0.012), Vector3(0.0, 0.12, -0.02), STEEL, 0.5, 0.4)
	_cyl(r, 0.014, 0.05, Vector3(0.0, 0.1, 0.0), Color(0.3, 0.5, 1.0), 0.0, 0.2, -1.0, Vector3(90.0, 0.0, 0.0), 0.8)
	_box(r, Vector3(0.04, 0.12, 0.05), Vector3(0.0, -0.11, 0.12), POLY, 0.0, 0.8, Vector3(12.0, 0.0, 0.0))
	_box(r, Vector3(0.04, 0.1, 0.05), Vector3(0.0, -0.1, -0.2), POLY, 0.0, 0.8)
	_box(r, Vector3(0.02, 0.02, 0.1), Vector3(0.0, -0.068, 0.0), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.1, 0.03, 0.06), Vector3(0.0, 0.0, 0.57), POLY, 0.0, 0.9)
	_muzzle(r, Vector3(0.0, 0.0, -0.62), Color(1.0, 0.65, 0.2), 0.09)
	_hand(r, Vector3(0.0, -0.12, 0.12))
	_hand(r, Vector3(0.0, -0.1, -0.2))
	return r


static func _launcher() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.21, -0.19, -0.4)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.07, 0.09, 0.26), Vector3(0.0, 0.0, 0.1), GUN, 0.6, 0.4)
	_cyl(r, 0.062, 0.15, Vector3(0.0, 0.0, -0.1), STEEL, 0.7, 0.35)
	for k in range(6):
		var a := float(k) * TAU / 6.0
		_cyl(r, 0.012, 0.004, Vector3(cos(a) * 0.04, sin(a) * 0.04, -0.176), Color(0.02, 0.02, 0.02), 0.0, 0.9)
	_cyl(r, 0.066, 0.01, Vector3(0.0, 0.0, -0.03), GUN, 0.8, 0.3)
	_cyl(r, 0.066, 0.01, Vector3(0.0, 0.0, -0.17), GUN, 0.8, 0.3)
	_cyl(r, 0.036, 0.3, Vector3(0.0, 0.0, -0.34), GUN, 0.7, 0.35)
	_cyl(r, 0.044, 0.04, Vector3(0.0, 0.0, -0.5), STEEL, 0.7, 0.35, 0.036)
	_box(r, Vector3(0.03, 0.02, 0.22), Vector3(0.0, 0.052, -0.3), STEEL, 0.6, 0.4)
	_box(r, Vector3(0.01, 0.04, 0.01), Vector3(0.0, 0.08, -0.45), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.03, 0.05, 0.02), Vector3(0.0, 0.085, 0.0), STEEL, 0.5, 0.4)
	_box(r, Vector3(0.04, 0.1, 0.05), Vector3(0.0, -0.095, 0.08), POLY, 0.0, 0.85, Vector3(14.0, 0.0, 0.0))
	_box(r, Vector3(0.04, 0.09, 0.05), Vector3(0.0, -0.085, -0.28), POLY, 0.0, 0.85)
	_box(r, Vector3(0.012, 0.012, 0.22), Vector3(0.0, -0.01, 0.3), STEEL, 0.8, 0.3)
	_box(r, Vector3(0.012, 0.09, 0.012), Vector3(0.0, -0.05, 0.4), STEEL, 0.8, 0.3)
	_box(r, Vector3(0.05, 0.1, 0.02), Vector3(0.0, -0.075, 0.41), POLY, 0.0, 0.9)
	_muzzle(r, Vector3(0.0, 0.0, -0.54), Color(1.0, 0.75, 0.3), 0.05)
	_hand(r, Vector3(0.0, -0.1, 0.08))
	_hand(r, Vector3(0.0, -0.09, -0.28))
	return r


static func _railgun() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.2, -0.42)
	r.rotation_degrees = Vector3(0.0, -2.0, 0.0)
	_box(r, Vector3(0.09, 0.11, 0.34), Vector3.ZERO, Color(0.14, 0.15, 0.18), 0.7, 0.3)
	_box(r, Vector3(0.092, 0.03, 0.2), Vector3(0.0, 0.035, 0.0), CYAN, 0.0, 0.3, Vector3.ZERO, 1.2)
	_box(r, Vector3(0.02, 0.03, 0.62), Vector3(0.03, 0.0, -0.48), GUN, 0.85, 0.25)
	_box(r, Vector3(0.02, 0.03, 0.62), Vector3(-0.03, 0.0, -0.48), GUN, 0.85, 0.25)
	_box(r, Vector3(0.006, 0.006, 0.6), Vector3(0.0, 0.0, -0.48), CYAN, 0.0, 0.3, Vector3.ZERO, 2.0)
	for k in range(5):
		var z := -0.28 - float(k) * 0.1
		_box(r, Vector3(0.095, 0.06, 0.016), Vector3(0.0, 0.0, z), STEEL, 0.8, 0.3)
		_box(r, Vector3(0.097, 0.062, 0.004), Vector3(0.0, 0.0, z - 0.011), CYAN, 0.0, 0.3, Vector3.ZERO, 1.5)
	_box(r, Vector3(0.05, 0.05, 0.12), Vector3(0.0, 0.085, 0.06), Color(0.2, 0.22, 0.26), 0.6, 0.35)
	_box(r, Vector3(0.04, 0.012, 0.09), Vector3(0.0, 0.113, 0.06), CYAN, 0.0, 0.3, Vector3.ZERO, 1.8)
	_box(r, Vector3(0.04, 0.12, 0.05), Vector3(0.0, -0.11, 0.1), POLY, 0.0, 0.85, Vector3(12.0, 0.0, 0.0))
	_box(r, Vector3(0.05, 0.1, 0.15), Vector3(0.0, -0.01, 0.25), POLY, 0.1, 0.6)
	_muzzle(r, Vector3(0.0, 0.0, -0.8), CYAN, 0.07)
	_hand(r, Vector3(0.0, -0.11, 0.1))
	_hand(r, Vector3(0.0, -0.06, -0.22))
	return r


# ---------------------------------------------------------------------------
# 投掷物 / 遥控器
# ---------------------------------------------------------------------------

static func _pipe_body(r: Node3D) -> void:
	_cyl(r, 0.036, 0.28, Vector3.ZERO, STEEL, 0.8, 0.4)
	_cyl(r, 0.041, 0.035, Vector3(0.0, 0.0, -0.14), GUN, 0.8, 0.4)
	_cyl(r, 0.041, 0.035, Vector3(0.0, 0.0, 0.14), GUN, 0.8, 0.4)
	for k in range(3):
		_cyl(r, 0.0375, 0.006, Vector3(0.0, 0.0, -0.1 + float(k) * 0.012), Color(0.1, 0.1, 0.11), 0.6, 0.5)
		_cyl(r, 0.0375, 0.006, Vector3(0.0, 0.0, 0.1 - float(k) * 0.012), Color(0.1, 0.1, 0.11), 0.6, 0.5)
	_cyl(r, 0.038, 0.05, Vector3(0.0, 0.0, -0.03), Color(0.75, 0.12, 0.1), 0.0, 0.8)
	_cyl(r, 0.038, 0.04, Vector3(0.0, 0.0, 0.05), Color(0.9, 0.85, 0.2), 0.0, 0.8)
	_cyl(r, 0.006, 0.1, Vector3(0.0, 0.05, 0.14), Color(0.9, 0.8, 0.2), 0.0, 0.8, -1.0, Vector3(20.0, 0.0, 0.0))
	_sphere(r, 0.012, Vector3(0.0, 0.1, 0.17), Color(1.0, 0.5, 0.1), 0.0, 0.5, Vector3.ONE, 2.5)
	_box(r, Vector3(0.004, 0.004, 0.08), Vector3(0.03, 0.036, -0.02), Color(0.7, 0.1, 0.1), 0.0, 0.6, Vector3(0.0, 15.0, 0.0))


static func _pipe_bomb() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.2, -0.4)
	r.rotation_degrees = Vector3(0.0, 10.0, 0.0)
	_pipe_body(r)
	_hand(r, Vector3(0.0, -0.04, 0.0))
	return r


static func _grenade_body(r: Node3D) -> void:
	_sphere(r, 0.045, Vector3.ZERO, OLIVE, 0.3, 0.55, Vector3(1.0, 1.25, 1.0))
	for gy in [-0.04, -0.02, 0.0, 0.02, 0.04]:
		_box(r, Vector3(0.094, 0.005, 0.094), Vector3(0.0, gy, 0.0), Color(0.15, 0.2, 0.12), 0.2, 0.7)
	_cyl(r, 0.02, 0.04, Vector3(0.0, 0.07, 0.0), STEEL, 0.8, 0.35, -1.0, Vector3.ZERO)
	_cyl(r, 0.014, 0.02, Vector3(0.0, 0.095, 0.0), GUN, 0.8, 0.35, -1.0, Vector3.ZERO)
	_box(r, Vector3(0.012, 0.115, 0.024), Vector3(0.043, 0.025, 0.0), GUN, 0.7, 0.4, Vector3(0.0, 0.0, -6.0))
	_box(r, Vector3(0.03, 0.01, 0.024), Vector3(0.03, 0.09, 0.0), GUN, 0.7, 0.4)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.009
	tm.outer_radius = 0.02
	ring.mesh = tm
	ring.material_override = _mat(Color(0.9, 0.8, 0.2), 0.8, 0.3, 0.0)
	_finish(ring, r, Vector3(0.0, 0.1, 0.03), Vector3(90.0, 0.0, 0.0))


static func _grenade() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.18, -0.17, -0.34)
	r.rotation_degrees = Vector3(0.0, 8.0, 0.0)
	_grenade_body(r)
	_hand(r, Vector3(0.0, -0.045, 0.0))
	return r


static func _shell_body(r: Node3D) -> void:
	_cyl(r, 0.02, 0.1, Vector3.ZERO, Color(0.3, 0.35, 0.22), 0.5, 0.45)
	_cyl(r, 0.004, 0.06, Vector3(0.0, 0.0, -0.08), Color(0.3, 0.35, 0.22), 0.5, 0.45, 0.02)
	_cyl(r, 0.0205, 0.024, Vector3(0.0, 0.0, 0.06), BRASS, 0.85, 0.3)
	_cyl(r, 0.021, 0.006, Vector3(0.0, 0.0, -0.02), Color(0.9, 0.7, 0.1), 0.0, 0.6)
	_cyl(r, 0.021, 0.006, Vector3(0.0, 0.0, 0.0), Color(0.9, 0.7, 0.1), 0.0, 0.6)


static func _c4_body(r: Node3D) -> void:
	_box(r, Vector3(0.14, 0.045, 0.09), Vector3.ZERO, Color(0.74, 0.72, 0.62), 0.0, 0.85)
	_box(r, Vector3(0.1, 0.002, 0.05), Vector3(0.0, 0.0235, 0.0), Color(0.15, 0.15, 0.15), 0.0, 0.9)
	_box(r, Vector3(0.03, 0.02, 0.03), Vector3(0.04, 0.034, 0.0), POLY, 0.2, 0.6)
	_sphere(r, 0.008, Vector3(0.04, 0.047, 0.0), Color(1.0, 0.1, 0.1), 0.0, 0.4, Vector3.ONE, 3.0)
	_box(r, Vector3(0.1, 0.004, 0.004), Vector3(-0.02, 0.026, 0.03), Color(0.1, 0.4, 0.8), 0.0, 0.7, Vector3(0.0, 8.0, 0.0))
	_box(r, Vector3(0.1, 0.004, 0.004), Vector3(-0.02, 0.026, -0.03), Color(0.8, 0.15, 0.1), 0.0, 0.7, Vector3(0.0, -8.0, 0.0))


static func _detonator() -> Node3D:
	var r := Node3D.new()
	r.position = Vector3(0.2, -0.17, -0.34)
	r.rotation_degrees = Vector3(0.0, -4.0, 0.0)
	_box(r, Vector3(0.07, 0.04, 0.16), Vector3.ZERO, Color(0.2, 0.22, 0.2), 0.3, 0.5)
	_box(r, Vector3(0.05, 0.002, 0.04), Vector3(0.0, 0.021, 0.04), Color(0.2, 0.9, 0.3), 0.0, 0.4, Vector3.ZERO, 1.6)
	_cyl(r, 0.018, 0.016, Vector3(0.0, 0.028, -0.03), Color(0.9, 0.1, 0.08), 0.0, 0.4, -1.0, Vector3.ZERO, 1.2)
	_cyl(r, 0.026, 0.01, Vector3(0.0, 0.022, -0.03), POLY, 0.4, 0.5, -1.0, Vector3.ZERO)
	_box(r, Vector3(0.012, 0.012, 0.02), Vector3(-0.022, 0.026, 0.01), Color(0.9, 0.6, 0.1), 0.0, 0.5)
	_box(r, Vector3(0.012, 0.012, 0.02), Vector3(0.022, 0.026, 0.01), Color(0.9, 0.6, 0.1), 0.0, 0.5)
	_cyl(r, 0.004, 0.2, Vector3(0.03, 0.06, 0.06), STEEL, 0.8, 0.3, -1.0, Vector3.ZERO)
	_sphere(r, 0.007, Vector3(0.03, 0.16, 0.06), Color(1.0, 0.1, 0.1), 0.0, 0.4, Vector3.ONE, 2.0)
	_hand(r, Vector3(0.0, -0.045, 0.05))
	var c4 := Node3D.new()
	c4.position = Vector3(-0.17, -0.02, 0.08)
	c4.rotation_degrees = Vector3(0.0, 25.0, 0.0)
	r.add_child(c4)
	_c4_body(c4)
	return r


# ---- 新增 10 近战 + 20 枪械 ----
const EXTRA_MODELS := [
	{"melee": true, "parts": [["c", 0.022, 0.2, Vector3(0, 0, 0.15), POLY], ["b", Vector3(0.1, 0.02, 0.02), Vector3(0, 0, 0.04), BRASS], ["b", Vector3(0.012, 0.045, 0.25), Vector3(0, 0, -0.1), Color(0.75,0.78,0.82)]]},
	{"melee": true, "parts": [["c", 0.022, 0.26, Vector3(0, 0, 0.15), WOOD], ["b", Vector3(0.014, 0.11, 0.45), Vector3(0, 0.02, -0.2), STEEL], ["b", Vector3(0.015, 0.02, 0.45), Vector3(0, -0.04, -0.2), Color(0.75,0.78,0.82)]]},
	{"melee": true, "parts": [["c", 0.018, 0.8, Vector3(0, 0, -0.05), Color(0.7,0.08,0.08)], ["b", Vector3(0.03, 0.12, 0.03), Vector3(0, 0.05, -0.45), Color(0.7,0.08,0.08)], ["b", Vector3(0.03, 0.02, 0.09), Vector3(0, 0.11, -0.41), STEEL]]},
	{"melee": true, "parts": [["c", 0.022, 0.35, Vector3(0, 0, 0.15), POLY], ["b", Vector3(0.26, 0.035, 0.26), Vector3(0, 0, -0.17), STEEL], ["b", Vector3(0.2, 0.04, 0.2), Vector3(0, 0.005, -0.17), POLY]]},
	{"melee": true, "parts": [["c", 0.022, 0.8, Vector3(0, 0, 0.15), WOOD], ["b", Vector3(0.18, 0.015, 0.24), Vector3(0, 0, -0.36), GUN], ["b", Vector3(0.1, 0.015, 0.07), Vector3(0, 0, -0.51), GUN]]},
	{"melee": true, "parts": [["c", 0.022, 0.8, Vector3(0, 0, 0.15), WOOD], ["b", Vector3(0.04, 0.5, 0.05), Vector3(0, 0, -0.26), STEEL], ["b", Vector3(0.025, 0.08, 0.03), Vector3(0, 0.27, -0.23), Color(0.75,0.78,0.82)], ["b", Vector3(0.025, 0.08, 0.03), Vector3(0, -0.27, -0.23), Color(0.75,0.78,0.82)]]},
	{"melee": true, "parts": [["c", 0.022, 0.75, Vector3(0, 0, 0.15), WOOD], ["b", Vector3(0.3, 0.015, 0.06), Vector3(-0.13, 0, -0.23), Color(0.75,0.78,0.82)], ["b", Vector3(0.14, 0.012, 0.04), Vector3(-0.32, 0, -0.18), Color(0.75,0.78,0.82)]]},
	{"melee": true, "parts": [["c", 0.022, 0.4, Vector3(0, 0, 0.15), WOOD], ["c", 0.055, 0.3, Vector3(0, 0, -0.2), WOOD], ["b", Vector3(0.2, 0.025, 0.025), Vector3(0, 0, -0.12), STEEL], ["b", Vector3(0.2, 0.025, 0.025), Vector3(0, 0, -0.2), STEEL], ["b", Vector3(0.2, 0.025, 0.025), Vector3(0, 0, -0.28), STEEL], ["b", Vector3(0.025, 0.2, 0.025), Vector3(0, 0, -0.16), STEEL], ["b", Vector3(0.025, 0.2, 0.025), Vector3(0, 0, -0.24), STEEL]]},
	{"melee": true, "parts": [["c", 0.022, 0.22, Vector3(0, 0, 0.15), STEEL], ["b", Vector3(0.09, 0.03, 0.03), Vector3(0, 0, 0.03), GUN], ["b", Vector3(0.02, 0.04, 0.75), Vector3(0, 0, -0.37), CYAN]]},
	{"melee": true, "parts": [["c", 0.022, 0.85, Vector3(0, 0, 0.15), WOOD], ["b", Vector3(0.02, 0.34, 0.18), Vector3(0, 0, -0.27), GUN], ["b", Vector3(0.012, 0.4, 0.05), Vector3(0, 0, -0.37), Color(0.75,0.78,0.82)], ["b", Vector3(0.05, 0.08, 0.08), Vector3(0, 0, -0.27), BRASS]]},
	{"mz": -0.145, "parts": [["b", Vector3(0.07, 0.09, 0.13), Vector3(0, 0, 0), STEEL], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.014, 0.06, Vector3(0.0, 0.015, -0.095), STEEL]]},
	{"mz": -0.28, "parts": [["b", Vector3(0.07, 0.09, 0.24), Vector3(0, 0, 0), Color(0.75,0.78,0.82)], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.024, 0.14, Vector3(0.0, 0.015, -0.19), STEEL]]},
	{"mz": -0.28, "parts": [["b", Vector3(0.07, 0.09, 0.16), Vector3(0, 0, 0), GUN], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.018, 0.18, Vector3(0.0, 0.015, -0.17), STEEL], ["c", 0.05, 0.09, Vector3(0, 0, 0), Color(0.75,0.78,0.82)], ["b", Vector3(0.045, 0.1, 0.06), Vector3(0, -0.09, 0.08), WOOD]]},
	{"mz": -0.205, "parts": [["b", Vector3(0.07, 0.09, 0.19), Vector3(0, 0, 0), POLY], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.015, 0.09, Vector3(0.0, 0.015, -0.14), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY]]},
	{"mz": -0.21, "parts": [["b", Vector3(0.07, 0.09, 0.22), Vector3(0, 0, 0), GUN], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.018, 0.08, Vector3(0.0, 0.015, -0.15), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.012, 0.012, 0.22), Vector3(0, 0.02, 0.2), STEEL]]},
	{"mz": -0.31, "parts": [["b", Vector3(0.07, 0.09, 0.42), Vector3(0, 0, 0), OLIVE], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.015, 0.08, Vector3(0.0, 0.015, -0.25), STEEL], ["b", Vector3(0.05, 0.035, 0.34), Vector3(0, 0.065, 0), POLY]]},
	{"mz": -0.54, "parts": [["b", Vector3(0.07, 0.09, 0.36), Vector3(0, 0, 0), WOOD], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.015, 0.34, Vector3(0.0, 0.015, -0.35), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.27), WOOD], ["b", Vector3(0.04, 0.08, 0.07), Vector3(0, -0.2, -0.1), POLY]]},
	{"mz": -0.47, "parts": [["b", Vector3(0.07, 0.09, 0.34), Vector3(0, 0, 0), POLY], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.014, 0.28, Vector3(0.0, 0.015, -0.31), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.26), POLY], ["b", Vector3(0.02, 0.05, 0.14), Vector3(0, 0.07, 0), GUN]]},
	{"mz": -0.45, "parts": [["b", Vector3(0.07, 0.09, 0.5), Vector3(0, 0, 0), OLIVE], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.017, 0.18, Vector3(0.0, 0.015, -0.34), STEEL], ["b", Vector3(0.045, 0.15, 0.07), Vector3(0, -0.1, 0.19), POLY], ["c", 0.028, 0.2, Vector3(0, 0.085, 0), POLY]]},
	{"mz": -0.57, "parts": [["b", Vector3(0.07, 0.09, 0.3), Vector3(0, 0, 0), GUN], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.022, 0.4, Vector3(0.0, 0.015, -0.35), STEEL], ["c", 0.02, 0.32000000000000006, Vector3(0, -0.03, -0.31), GUN], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.24), WOOD], ["b", Vector3(0.06, 0.05, 0.13), Vector3(0, -0.035, -0.32), WOOD]]},
	{"mz": -0.46, "parts": [["b", Vector3(0.07, 0.09, 0.36), Vector3(0, 0, 0), POLY], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.026, 0.26, Vector3(0.0, 0.015, -0.31), STEEL], ["c", 0.08, 0.07, Vector3(0, -0.1, -0.06), OLIVE], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.27), POLY]]},
	{"mz": -0.25, "parts": [["b", Vector3(0.07, 0.09, 0.18), Vector3(0, 0, 0), STEEL], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.028, 0.14, Vector3(-0.031, 0.015, -0.16), STEEL], ["c", 0.028, 0.14, Vector3(0.031, 0.015, -0.16), STEEL], ["b", Vector3(0.05, 0.07, 0.1), Vector3(0, -0.04, 0.13), WOOD]]},
	{"mz": -0.59, "parts": [["b", Vector3(0.07, 0.09, 0.42), Vector3(0, 0, 0), OLIVE], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.022, 0.36, Vector3(0.0, 0.015, -0.39), STEEL], ["c", 0.08, 0.07, Vector3(0, -0.1, -0.06), OLIVE], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.3), POLY], ["b", Vector3(0.012, 0.14, 0.012), Vector3(0.05, -0.09, -0.45), STEEL], ["b", Vector3(0.012, 0.14, 0.012), Vector3(-0.05, -0.09, -0.45), STEEL]]},
	{"mz": -0.7, "parts": [["b", Vector3(0.07, 0.09, 0.46), Vector3(0, 0, 0), GUN], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.03, 0.45, Vector3(0.0, 0.015, -0.455), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.11, 0.1, 0.14), Vector3(-0.09, -0.05, 0), OLIVE], ["b", Vector3(0.03, 0.03, 0.16), Vector3(0, 0.09, 0), POLY]]},
	{"mz": -0.65, "parts": [["b", Vector3(0.07, 0.09, 0.34), Vector3(0, 0, 0), WOOD], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.016, 0.46, Vector3(0.0, 0.015, -0.4), STEEL], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.26), WOOD], ["c", 0.028, 0.2, Vector3(0, 0.085, 0), POLY], ["b", Vector3(0.08, 0.015, 0.015), Vector3(0.07, 0.01, 0.08), Color(0.75,0.78,0.82)]]},
	{"mz": -0.85, "parts": [["b", Vector3(0.07, 0.09, 0.46), Vector3(0, 0, 0), OLIVE], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.028, 0.6, Vector3(0.0, 0.015, -0.53), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.32), OLIVE], ["c", 0.028, 0.2, Vector3(0, 0.085, 0), POLY], ["b", Vector3(0.09, 0.06, 0.08), Vector3(0, 0.015, -0.86), STEEL]]},
	{"mz": -0.59, "parts": [["b", Vector3(0.07, 0.09, 0.38), Vector3(0, 0, 0), GUN], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.016, 0.38, Vector3(0.0, 0.015, -0.38), STEEL], ["b", Vector3(0.045, 0.16, 0.07), Vector3(0, -0.11, -0.06), POLY], ["b", Vector3(0.055, 0.085, 0.2), Vector3(0, -0.02, 0.28), GUN], ["c", 0.028, 0.2, Vector3(0, 0.085, 0), BRASS]]},
	{"mz": -0.39, "parts": [["b", Vector3(0.07, 0.09, 0.34), Vector3(0, 0, 0), Color(0.75,0.78,0.82)], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.03, 0.2, Vector3(0.0, 0.015, -0.27), STEEL], ["c", 0.05, 0.03, Vector3(0, 0.015, -0.2), CYAN], ["c", 0.05, 0.03, Vector3(0, 0.015, -0.26), CYAN], ["c", 0.05, 0.03, Vector3(0, 0.015, -0.32), CYAN]]},
	{"mz": -0.28, "parts": [["b", Vector3(0.07, 0.09, 0.24), Vector3(0, 0, 0), POLY], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.055, 0.14, Vector3(0.0, 0.015, -0.19), STEEL], ["b", Vector3(0.085, 0.02, 0.18), Vector3(0, 0.06, 0), CYAN]]},
	{"mz": -0.5, "parts": [["b", Vector3(0.07, 0.09, 0.28), Vector3(0, 0, 0), STEEL], ["b", Vector3(0.045, 0.11, 0.055), Vector3(0, -0.09, 0.08), POLY], ["c", 0.012, 0.34, Vector3(-0.04, 0.015, -0.31), STEEL], ["c", 0.012, 0.34, Vector3(-0.013, 0.015, -0.31), STEEL], ["c", 0.012, 0.34, Vector3(0.013, 0.015, -0.31), STEEL], ["c", 0.012, 0.34, Vector3(0.04, 0.015, -0.31), STEEL], ["c", 0.08, 0.07, Vector3(0, -0.1, -0.06), OLIVE], ["c", 0.06, 0.04, Vector3(0, 0.015, -0.4), BRASS]]},
]


static func _extra_model(d: Dictionary) -> Node3D:
	var r: Node3D
	if d.has("melee"):
		r = _melee_root()
	else:
		r = Node3D.new()
		r.position = Vector3(0.22, -0.22, -0.45)
		_hand(r, Vector3(0.0, -0.09, 0.08))
		_muzzle(r, Vector3(0.0, 0.015, d["mz"]))
	for q in d["parts"]:
		if q[0] == "b":
			_box(r, q[1], q[2], q[3], 0.5, 0.45)
		else:
			_cyl(r, q[1], q[2], q[3], q[4], 0.5, 0.45)
	return r
