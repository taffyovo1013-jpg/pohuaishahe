extends Node3D
## Voxel world: flat voxel grid -> chunk meshes (+ trimesh colliders),
## Teardown-style destruction, debris, collapsing chunks, ragdoll puppets.
## Five maps: 0 yard, 1 subway, 2 school, 3 city, 4 skyscraper,
## 5 harbour, 6 market, 7 airport.

const CS := 8             # chunk size in voxels
const CS_SHIFT := 3
const MIN_BODY_VOXELS := 12
const FH := 14            # floor-to-floor height of buildings (voxels)

const PuppetScript = preload("res://puppet.gd")

# Material families (decide sounds, effects and footsteps)
const VoxShader = preload("res://shaders/voxel.gdshader")
const EnemyScript = preload("res://enemy.gd")

const M_C_RED := 23
const M_C_BLUE := 24
const M_C_GREEN := 25
const M_C_YELLOW := 26
const M_SAND := 27
const M_HULL := 28

const FAM_DIRT := 0
const FAM_STONE := 1
const FAM_WOOD := 2
const FAM_GLASS := 3
const FAM_METAL := 4
const FAM_LEAF := 5
const BREAK_NAMES = ["break_dirt", "break_stone", "break_wood", "break_glass", "break_metal", "break_leaf"]
const IMPACT_NAMES = ["imp_dirt", "imp_stone", "imp_wood", "imp_glass", "imp_metal", "imp_dirt"]
const STEP_NAMES = ["step_dirt", "step_stone", "step_wood", "step_stone", "step_metal", "step_dirt"]

# Per-material physics, indexed by material id:
# [resist, family, debris mass, bounce, friction, debris size, debris life, debris shape]
# resist: 0 = crumbles easily ... 1 = nearly indestructible (scales the destroyed radius)
# debris shape: 0 cube, 1 plank (wood splinters), 2 flat shard (glass)
const MAT_PROPS = [
	[0.0, 1, 0.2, 0.1, 0.7, 1.0, 1.0, 0],      # 0 unused
	[0.9, 1, 0.5, 0.1, 0.8, 1.0, 1.0, 0],      # 1 bedrock
	[0.0, 0, 0.12, 0.05, 0.9, 0.8, 0.7, 0],    # 2 dirt
	[0.0, 0, 0.1, 0.05, 0.9, 0.7, 0.6, 0],     # 3 grass
	[0.25, 1, 0.3, 0.1, 0.7, 1.0, 1.0, 0],     # 4 brick
	[0.4, 1, 0.38, 0.08, 0.75, 1.2, 1.2, 0],   # 5 concrete
	[0.1, 2, 0.15, 0.22, 0.6, 1.0, 1.0, 1],    # 6 wood
	[0.2, 1, 0.2, 0.1, 0.7, 1.0, 1.0, 0],      # 7 roof tiles
	[0.0, 3, 0.06, 0.4, 0.2, 0.7, 0.8, 2],     # 8 glass (whole pane shatters)
	[0.6, 4, 0.5, 0.15, 0.4, 1.0, 1.2, 0],     # 9 metal
	[0.1, 1, 0.12, 0.05, 0.8, 0.8, 0.8, 0],    # 10 plaster
	[0.0, 5, 0.03, 0.1, 0.9, 0.7, 0.5, 0],     # 11 leaf
	[0.1, 2, 0.2, 0.15, 0.7, 1.0, 1.0, 1],     # 12 bark
	[0.3, 4, 0.3, 0.2, 0.4, 0.9, 1.0, 0],      # 13 red (barrels, seats)
	[0.3, 4, 0.3, 0.2, 0.4, 0.9, 1.0, 0],      # 14 blue
	[0.1, 2, 0.1, 0.3, 0.5, 0.8, 0.9, 0],      # 15 yellow (plastic)
	[0.1, 2, 0.18, 0.2, 0.6, 1.0, 1.0, 1],     # 16 dark wood
	[0.3, 1, 0.3, 0.08, 0.8, 1.0, 1.0, 0],     # 17 asphalt
	[0.25, 1, 0.25, 0.1, 0.5, 1.0, 1.0, 0],    # 18 tile
	[0.1, 2, 0.1, 0.15, 0.6, 0.9, 0.9, 1],     # 19 blackboard
	[0.1, 1, 0.1, 0.1, 0.6, 0.8, 0.8, 0],      # 20 white paint
	[0.25, 0, 0.15, 0.45, 0.9, 0.9, 0.9, 0],   # 21 rubber track (bouncy)
	[0.2, 4, 0.25, 0.2, 0.4, 0.8, 1.0, 0],     # 22 orange metal
	[0.45, 4, 0.4, 0.15, 0.4, 1.0, 1.0, 0],    # 23 container red
	[0.45, 4, 0.4, 0.15, 0.4, 1.0, 1.0, 0],    # 24 container blue
	[0.45, 4, 0.4, 0.15, 0.4, 1.0, 1.0, 0],    # 25 container green
	[0.45, 4, 0.4, 0.15, 0.4, 1.0, 1.0, 0],    # 26 container yellow
	[0.0, 0, 0.1, 0.05, 0.9, 0.8, 0.7, 0],     # 27 sand
	[0.6, 4, 0.5, 0.12, 0.4, 1.0, 1.2, 0],     # 28 ship hull
	[1.0, 4, 0.8, 0.1, 0.4, 1.0, 1.2, 0],      # 29 vibranium
]

# Surface look per material id: [roughness, metallic] (used by the shader)
const SURF = [
	[0.8, 0.0], [0.95, 0.0], [1.0, 0.0], [0.95, 0.0], [0.85, 0.0], [0.9, 0.0], [0.7, 0.0], [0.75, 0.0],
	[0.05, 0.0], [0.38, 0.85], [0.92, 0.0], [0.8, 0.0], [0.95, 0.0], [0.45, 0.45], [0.45, 0.45], [0.35, 0.0],
	[0.65, 0.0], [0.95, 0.0], [0.35, 0.0], [0.75, 0.0], [0.6, 0.0], [0.9, 0.0], [0.4, 0.6], [0.5, 0.55],
	[0.5, 0.55], [0.5, 0.55], [0.5, 0.55], [1.0, 0.0], [0.55, 0.5], [0.25, 0.8],
]

const M_BEDROCK := 1
const M_DIRT := 2
const M_GRASS := 3
const M_BRICK := 4
const M_CONCRETE := 5
const M_WOOD := 6
const M_ROOF := 7
const M_GLASS := 8
const M_METAL := 9
const M_PLASTER := 10
const M_LEAF := 11
const M_BARK := 12
const M_RED := 13
const M_BLUE := 14
const M_YELLOW := 15
const M_DARKWOOD := 16
const M_ASPHALT := 17
const M_TILE := 18
const M_BOARD := 19
const M_WHITE := 20
const M_TRACK := 21
const M_ORANGE := 22
const M_VIBRANIUM := 29    # 振金:炸不坏
const ShelterScript = preload("res://shelter.gd")

# Face order: +Y, -Y, +X, -X, +Z, -Z (vertices wound clockwise = Godot front face)
const FACE_DIRS = [
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]
const FACE_VERTS = [
	[Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)],
	[Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0)],
	[Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(1, 1, 0)],
	[Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1)],
	[Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)],
]
# Search order for the "is it attached to the ground" flood fill (-Y is tried first)
const DFS_ORDER = [0, 2, 3, 4, 5, 1]
# Ambient occlusion brightness per occlusion level (0 = darkest corner, 3 = open)
const AO_CURVE = [0.55, 0.72, 0.88, 1.0]


class MeshData:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()


var palette: Array[Color] = [
	Color(0.0, 0.0, 0.0),
	Color(0.22, 0.20, 0.20),   # 1 bedrock
	Color(0.36, 0.25, 0.16),   # 2 dirt
	Color(0.25, 0.50, 0.20),   # 3 grass
	Color(0.62, 0.28, 0.20),   # 4 brick
	Color(0.62, 0.62, 0.60),   # 5 concrete
	Color(0.70, 0.52, 0.30),   # 6 wood
	Color(0.35, 0.20, 0.20),   # 7 roof
	Color(0.60, 0.80, 0.90),   # 8 glass
	Color(0.45, 0.50, 0.55),   # 9 metal
	Color(0.85, 0.82, 0.72),   # 10 plaster
	Color(0.18, 0.45, 0.15),   # 11 leaf
	Color(0.35, 0.22, 0.12),   # 12 bark
	Color(0.75, 0.15, 0.12),   # 13 red
	Color(0.15, 0.30, 0.70),   # 14 blue
	Color(0.90, 0.75, 0.15),   # 15 yellow
	Color(0.40, 0.27, 0.15),   # 16 dark wood
	Color(0.17, 0.17, 0.19),   # 17 asphalt
	Color(0.78, 0.80, 0.80),   # 18 tile
	Color(0.08, 0.28, 0.20),   # 19 blackboard
	Color(0.93, 0.93, 0.90),   # 20 white
	Color(0.72, 0.30, 0.24),   # 21 running track
	Color(0.90, 0.45, 0.10),   # 22 orange
	Color(0.70, 0.18, 0.14),   # 23 container red
	Color(0.15, 0.30, 0.60),   # 24 container blue
	Color(0.20, 0.50, 0.30),   # 25 container green
	Color(0.85, 0.55, 0.12),   # 26 container yellow
	Color(0.76, 0.70, 0.50),   # 27 sand
	Color(0.17, 0.19, 0.23),   # 28 ship hull
	Color(0.30, 0.24, 0.46),   # 29 vibranium
]

# Map settings (filled by _configure from map_id)
var map_id := 0
var VOX := 0.2            # voxel size in meters (0.4 on the harbour map)
var SX := 128
var SY := 48
var SZ := 128
var NCX := 16
var NCY := 6
var NCZ := 16
var GROUND_TOP := 5       # first free voxel layer above the ground
var float_limit := 24000
var spawn_pos := Vector3(12.8, 1.3, 23.2)
var water_y := -100.0            # water surface height in meters (-100 = no water)
var outer_color := Color(0.22, 0.3, 0.2)
var material_detail := 2
var ai_enabled := true
var max_enemies := 12
var enemies: Array = []
var player_ref = null
var party := false
var kills := 0
var dmg_scale := 1.0
var noise_pos := Vector3.ZERO
var noise_time := -100.0
var noise_radius := 0.0
var ambient := 0.9
var sun_energy := 1.25
var fog_density := 0.004
var puppet_spawns: Array = []
var indoor_lights: Array = []
var lift
var shelter

# Quality knobs (set from main.gd)
var use_ao := true
var max_debris := 160
var max_bodies := 30

var vox := PackedByteArray()
var solid_count := PackedInt32Array()
var visit_stamp := PackedInt32Array()
var stamp_counter := 0
var dirty := {}
var chunk_nodes: Array = []
var chunk_mat: ShaderMaterial
var debris_root: Node3D
var debris_list: Array = []
var body_list: Array = []
var puppets: Array = []
var debris_mesh: BoxMesh
var debris_shape: BoxShape3D
var debris_mats := {}
var rng := RandomNumberGenerator.new()
var _aos := PackedInt32Array([3, 3, 3, 3])
var _async_pending := false
var sfx = null
var fx_level := 2                 # 0 = no particles
var resist_tab := PackedFloat32Array()
var debris_assets := {}
var phys_mats := {}
var _dust_pool: Array = []
var _spark_pool: Array = []
var _smoke_pool: Array = []
var _fx_next := [0, 0, 0]
var body_mat: ShaderMaterial
var _shader_mats: Array = []
var tracer_mats := {}
var _tick := 0.0


func _configure() -> void:
	match map_id:
		13:
			VOX = 0.4
			SX = 192
			SY = 80
			SZ = 192
			spawn_pos = Vector3(38.4, 2.1, 56.0)
			float_limit = 30000
		12:
			VOX = 0.5
			SX = 304
			SY = 72
			SZ = 304
			GROUND_TOP = 16
			spawn_pos = Vector3(76.0, 18.1, 95.0)
			float_limit = 30000
		11:
			VOX = 0.4
			SX = 256
			SY = 80
			SZ = 256
			GROUND_TOP = 34
			spawn_pos = Vector3(51.2, 13.7, 72.0)
			float_limit = 30000
		10:
			SX = 160
			SY = 160
			SZ = 128
			GROUND_TOP = 72
			spawn_pos = Vector3(16.0, 14.5, 23.0)
			ambient = 0.9
			float_limit = 30000
		9:
			SX = 256
			SY = 56
			SZ = 256
			spawn_pos = Vector3(25.6, 1.3, 46.0)
			float_limit = 30000
		6:
			SX = 224
			SY = 48
			SZ = 192
			spawn_pos = Vector3(22.4, 1.3, 34.4)
			float_limit = 30000
		8:
			SX = 128
			SY = 72
			SZ = 128
			GROUND_TOP = 36
			spawn_pos = Vector3(12.8, 1.3, 19.0)
			ambient = 0.45
			sun_energy = 0.9
			fog_density = 0.003
		7:
			SX = 224
			SY = 48
			SZ = 224
			spawn_pos = Vector3(22.4, 1.3, 36.0)
			float_limit = 30000
		1:
			SX = 104
			SY = 72
			SZ = 176
			GROUND_TOP = 36
			spawn_pos = Vector3(10.4, 7.5, 33.5)
			ambient = 0.45
			sun_energy = 0.9
			fog_density = 0.003
		2:
			SX = 160
			SY = 72
			SZ = 160
			spawn_pos = Vector3(16.0, 1.3, 30.0)
			float_limit = 30000
		3:
			SX = 160
			SY = 104
			SZ = 160
			spawn_pos = Vector3(16.0, 1.3, 30.4)
			float_limit = 30000
		4:
			SX = 96
			SY = 160
			SZ = 96
			spawn_pos = Vector3(9.6, 1.3, 17.0)
			float_limit = 30000
		5:
			VOX = 0.4
			SX = 256
			SY = 80
			SZ = 256
			GROUND_TOP = 10
			spawn_pos = Vector3(51.2, 4.3, 96.0)
			ambient = 0.95
			sun_energy = 1.3
			fog_density = 0.0022
			water_y = 3.2
			outer_color = Color(0.1, 0.3, 0.42)
			float_limit = 30000
	NCX = SX >> CS_SHIFT
	NCY = SY >> CS_SHIFT
	NCZ = SZ >> CS_SHIFT


func _ready() -> void:
	rng.randomize()
	_configure()
	vox.resize(SX * SY * SZ)
	vox.fill(0)
	visit_stamp.resize(SX * SY * SZ)
	visit_stamp.fill(0)
	solid_count.resize(NCX * NCY * NCZ)
	solid_count.fill(0)
	chunk_nodes.resize(NCX * NCY * NCZ)

	chunk_mat = _make_shader_mat(false)
	body_mat = _make_shader_mat(true)

	debris_root = Node3D.new()
	add_child(debris_root)
	debris_mesh = BoxMesh.new()
	debris_mesh.size = Vector3.ONE * VOX * 1.6
	debris_shape = BoxShape3D.new()
	debris_shape.size = Vector3.ONE * VOX * 1.6
	resist_tab.resize(MAT_PROPS.size())
	for mi in range(MAT_PROPS.size()):
		resist_tab[mi] = MAT_PROPS[mi][0]
	_make_fx()


func _process(_delta: float) -> void:
	if _async_pending:
		if dirty.is_empty():
			_async_pending = false
		else:
			_flush_budget(3 if fx_level < 2 else 6)


# ---- 大型商场:第 k 层地面高度 = GROUND_TOP + 16k(k=-3..-1 为地下)----
func _mall_shell() -> void:
	var g := GROUND_TOP
	for k in range(-3, 5):
		var y := g + 16 * k
		fill_box(20, y - 1, 16, 139, y - 1, 99, M_TILE if k >= -1 else M_CONCRETE)
		fill_box(20, y, 16, 139, y + 14, 99, 0)
		fill_box(20, y, 16, 139, y + 15, 17, M_CONCRETE)
		fill_box(20, y, 98, 139, y + 15, 99, M_CONCRETE)
		fill_box(20, y, 16, 21, y + 15, 99, M_CONCRETE)
		fill_box(138, y, 16, 139, y + 15, 99, M_CONCRETE)
		if k >= 0:
			for x in range(28, 126, 20):
				fill_box(x, y + 3, 98, x + 13, y + 11, 99, M_GLASS)
		# 承重柱
		for x in [50, 80, 108]:
			fill_box(x, y, 66, x + 2, y + 14, 68, M_CONCRETE)
	fill_box(20, g + 79, 16, 139, g + 80, 99, M_ROOF)
	fill_box(72, g, 98, 89, g + 12, 99, 0)  # 正门


func _sign(text: String, x: float, y: float, z: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = SystemFont.new()
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 12
	l.position = Vector3(x, y, z) * VOX
	add_child(l)


func _mall_shops() -> void:
	var g := GROUND_TOP
	var floors := [
		["美食店", "面包店", "汉堡店", "寿司店"],
		["男装店", "女装店", "童装店", "鞋店"],
		["奶茶店", "咖啡店", "甜品店", "果汁店"],
		["手机店", "玩具店", "书店", "游戏店"],
		["火锅店", "烧烤店", "电影院", "电玩城"],
	]
	var colors := [M_RED, M_BLUE, M_ORANGE, M_C_GREEN, M_YELLOW]
	for k in floors.size():
		var y := g + 16 * k
		_sign("%d楼" % (k + 1), 80, y + 12, 70)
		for i in 4:
			var x := 24 + i * 22
			fill_box(x, y, 18, x, y + 13, 40, M_PLASTER)
			fill_box(x + 20, y, 18, x + 20, y + 13, 40, M_PLASTER)
			fill_box(x, y + 11, 40, x + 20, y + 13, 40, colors[(i + k) % 5])
			fill_box(x + 4, y, 32, x + 15, y + 4, 34, M_DARKWOOD)  # 柜台
			_sign(floors[k][i], x + 10, y + 12, 41.5)
			if k == 1:
				for dx in [4, 9, 14]:  # 衣架
					fill_box(x + dx, y + 7, 22, x + dx + 2, y + 7, 28, M_METAL)
					fill_box(x + dx, y + 2, 23, x + dx + 2, y + 6, 27, colors[dx % 5])
			else:
				for dx in [3, 9, 15]:  # 货架 / 设备
					fill_box(x + dx, y, 19, x + dx + 3, y + 7, 21, M_WOOD)
					fill_box(x + dx + 1, y + 5, 33, x + dx + 1, y + 6, 33, colors[dx % 5])
		# 中间的桌椅
		for x in [34, 60, 92]:
			fill_box(x + 2, y, 82, x + 2, y + 2, 82, M_METAL)
			fill_box(x, y + 3, 80, x + 5, y + 3, 85, M_WHITE)


func _mall_under() -> void:
	var g := GROUND_TOP
	# 地下一层:超市
	var y := g - 16
	for x in range(28, 100, 14):
		fill_box(x, y, 24, x + 4, y + 7, 56, M_WOOD)
		for z in range(26, 55, 6):
			fill_box(x, y + 8, z, x + 4, y + 9, z + 3, M_RED if z % 12 == 2 else M_C_GREEN)
	for x in range(32, 100, 18):
		fill_box(x, y, 80, x + 8, y + 4, 84, M_DARKWOOD)
	_sign("地下超市", 80, y + 12, 70)
	# 地下二层:停车场
	y = g - 32
	for i in 5:
		var x := 26 + i * 16
		fill_box(x - 3, y - 1, 20, x - 3, y - 1, 46, M_YELLOW)
		var paint: int = [M_RED, M_BLUE, M_WHITE, M_ORANGE, M_C_GREEN][i]
		fill_box(x, y + 2, 22, x + 9, y + 4, 42, paint)
		fill_box(x + 1, y + 5, 27, x + 8, y + 7, 37, M_GLASS)
		for dx in [0, 8]:
			for z in [24, 37]:
				fill_box(x + dx, y, z, x + dx + 1, y + 1, z + 3, M_ASPHALT)
	_sign("地下停车场", 80, y + 12, 70)
	# 地下三层:堡垒(厚墙、铁门、军火箱、指挥桌)
	y = g - 48
	fill_box(26, y, 46, 104, y + 14, 49, M_METAL)
	fill_box(58, y, 46, 69, y + 11, 49, 0)
	for i in 5:
		_crate(28 + i * 10, y, 20, 6, M_C_GREEN)
	fill_box(40, y, 30, 62, y + 3, 38, M_DARKWOOD)
	for x in [30, 44, 80, 94]:
		fill_box(x, y, 60, x + 9, y + 4, 63, M_SAND)
	_sign("地下堡垒", 64, y + 13, 51)
	for k in [1, 2, 3]:
		for x in [50, 105]:
			indoor_lights.append(Vector3(x, g - 16 * k + 12, 50) * VOX)


## 两条楼梯间交替往上:从地下堡垒一直走到 5 楼
func _mall_stairs() -> void:
	var g := GROUND_TOP
	for k in range(-3, 4):
		var y := g + 16 * k
		var up := posmod(k + 3, 2) == 0
		var x0 := 112 if up else 125
		fill_box(x0, y + 15, 24, x0 + 11, y + 15, 55, 0)
		for i in 16:
			var z := 24 + i * 2 if up else 54 - i * 2
			fill_box(x0, y, z, x0 + 11, y + i, z + 1, M_CONCRETE)


## 电梯井:打穿各层楼板,南北两面玻璃墙,东面开口进出
func _mall_lift() -> void:
	var g := GROUND_TOP
	for k in range(-4, 5):
		var y := g + 16 * k
		if k > -4:
			fill_box(22, y - 1, 68, 33, y - 1, 79, 0)
		fill_box(22, y, 68, 33, y + 14, 79, 0)
		fill_box(22, y, 67, 33, y + 14, 67, M_GLASS)
		fill_box(22, y, 80, 33, y + 14, 80, M_GLASS)
	_sign("电梯", 34, g + 13, 74)
	lift = preload("res://lift.gd").new()
	lift.vox = VOX
	lift.ground = g
	add_child(lift)


# ---- B10 总统避难所(电梯直达,位于 B3 正下方)----
func _mall_shelter() -> void:
	var y := GROUND_TOP - 64
	var v := M_VIBRANIUM
	fill_box(20, y - 1, 16, 139, y + 14, 99, v)
	fill_box(22, y, 18, 137, y + 13, 97, 0)
	# 保险库
	fill_box(108, y, 40, 137, y + 13, 75, v)
	fill_box(110, y, 42, 137, y + 12, 73, 0)
	fill_box(108, y, 52, 109, y + 11, 63, 0)  # 门洞
	for z in [46, 56, 66]:
		fill_box(126, y, z, 133, y + 3, z + 4, M_YELLOW)  # 金砖
	# 总统办公桌、床、储备箱
	fill_box(56, y, 26, 72, y + 3, 32, M_DARKWOOD)
	fill_box(62, y, 22, 66, y + 6, 23, M_BLUE)
	fill_box(40, y, 82, 56, y + 2, 94, M_WHITE)
	for i in 5:
		_crate(70 + i * 10, y, 88, 6, M_C_GREEN)
	for x in [40, 64, 90, 124]:
		indoor_lights.append(Vector3(x, y + 12, 58) * VOX)
	shelter = ShelterScript.new()
	shelter.world = self
	shelter.floor_y = y
	add_child(shelter)


## 500 吨核弹:地面以上全部夷平,中央炸出弹坑;振金不受损
func nuke(cx := 80, cz := 58, crater := 60.0, depth := 16, safe := false) -> void:
	var g := GROUND_TOP
	if sfx != null:
		sfx.play2d("boom_big", 6.0)
	if player_ref != null:
		player_ref.add_shake(3.0)
	for y in range(g - depth, SY):
		for z in SZ:
			for x in SX:
				var i := (y * SZ + z) * SX + x
				var m := vox[i]
				if m == 0 or m == M_VIBRANIUM or m == M_BEDROCK:
					continue
				if y < g and Vector2(x - cx, z - cz).length() > crater * sqrt(maxf(0.0, 1.0 - float(g - y) / depth)):
					continue
				_set_raw(x, y, z, 0)
		if y % 8 == 7:
			await get_tree().process_frame
	_mark_dirty_box(0, g - depth - 1, 0, SX - 1, SY - 1, SZ - 1)
	_async_pending = true
	for c in get_children():
		if c is Label3D and c.position.y > (g - depth) * VOX:
			c.queue_free()
	var center := Vector3(cx, g, cz) * VOX
	for e in enemies.duplicate():
		if is_instance_valid(e) and e.global_position.y > (g - depth) * VOX:
			e.blast(e.global_position, 3.0)
	if player_ref != null and not safe and player_ref.global_position.y > (g - depth) * VOX:
		player_ref.damage(1000.0, center)
	_mushroom(center)


func _mushroom(center: Vector3) -> void:
	var cloud := Node3D.new()
	cloud.position = center
	add_child(cloud)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.5, 0.15)
	for p in [[2.0, 2.0], [2.0, 6.0], [2.5, 10.0], [7.0, 15.0]]:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = p[0]
		s.height = p[0] * 1.6
		mi.mesh = s
		mi.material_override = mat
		mi.position.y = p[1]
		cloud.add_child(mi)
	cloud.scale = Vector3.ONE * 0.1
	var tw := create_tween()
	tw.tween_property(cloud, "scale", Vector3.ONE * 1.5, 4.0)
	tw.parallel().tween_property(mat, "albedo_color", Color(0.25, 0.22, 0.2), 6.0)
	tw.tween_interval(3.0)
	tw.tween_callback(cloud.queue_free)


# ---- 军事基地 ----
func _base_ground() -> void:
	var g := GROUND_TOP
	fill_box(0, g - 1, 112, SX - 1, g - 1, 143, M_ASPHALT)  # 主干道 / 跑道
	fill_box(116, g - 1, 112, 139, g - 1, SZ - 1, M_ASPHALT)  # 大门通道
	for x in range(8, SX - 8, 20):
		fill_box(x, g - 1, 127, x + 9, g - 1, 128, M_WHITE)
	# 围墙(南面留大门)
	fill_box(4, g, 4, 251, g + 11, 5, M_CONCRETE)
	fill_box(4, g, 4, 5, g + 11, 251, M_CONCRETE)
	fill_box(250, g, 4, 251, g + 11, 251, M_CONCRETE)
	fill_box(4, g, 250, 113, g + 11, 251, M_CONCRETE)
	fill_box(142, g, 250, 251, g + 11, 251, M_CONCRETE)


func _base_buildings() -> void:
	var g := GROUND_TOP
	# 四角瞭望塔
	for x in [10, 232]:
		for z in [10, 232]:
			for dx in [0, 12]:
				for dz in [0, 12]:
					fill_box(x + dx, g, z + dz, x + dx + 1, g + 25, z + dz + 1, M_METAL)
			fill_box(x, g + 26, z, x + 13, g + 27, z + 13, M_WOOD)
			fill_box(x, g + 28, z, x + 13, g + 31, z, M_WOOD)
			fill_box(x, g + 28, z + 13, x + 13, g + 31, z + 13, M_WOOD)
			fill_box(x - 1, g + 39, z - 1, x + 14, g + 40, z + 14, M_ROOF)
			for dx in [0, 13]:
				for dz in [0, 13]:
					fill_box(x + dx, g + 28, z + dz, x + dx, g + 38, z + dz, M_METAL)
	# 三栋营房(门朝南,带窗)
	for i in 3:
		var x := 26 + i * 44
		_base_house(x, 150, 34, 56, 16, M_PLASTER)
	# 指挥部
	_base_house(170, 160, 60, 44, 22, M_CONCRETE)
	fill_box(198, g + 24, 180, 199, g + 40, 181, M_METAL)  # 天线
	fill_box(192, g + 38, 180, 205, g + 39, 181, M_RED)
	# 两个机库(南面全开)
	for x in [30, 100]:
		fill_box(x, g, 28, x + 1, g + 27, 90, M_METAL)
		fill_box(x + 54, g, 28, x + 55, g + 27, 90, M_METAL)
		fill_box(x, g, 28, x + 55, g + 27, 29, M_METAL)
		fill_box(x, g + 28, 28, x + 55, g + 29, 90, M_ROOF)


func _base_house(x0: int, z0: int, w: int, d: int, h: int, wall: int) -> void:
	var g := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	fill_box(x0, g, z0, x1, g + h - 1, z0 + 1, wall)
	fill_box(x0, g, z1 - 1, x1, g + h - 1, z1, wall)
	fill_box(x0, g, z0, x0 + 1, g + h - 1, z1, wall)
	fill_box(x1 - 1, g, z0, x1, g + h - 1, z1, wall)
	fill_box(x0, g + h, z0, x1, g + h + 1, z1, M_ROOF)
	for z in range(z0 + 6, z1 - 8, 12):
		fill_box(x0, g + 6, z, x0 + 1, g + 11, z + 5, M_GLASS)
		fill_box(x1 - 1, g + 6, z, x1, g + 11, z + 5, M_GLASS)
	var mid := x0 + w / 2
	fill_box(mid - 4, g, z1 - 1, mid + 3, g + 11, z1, 0)


func _base_props() -> void:
	var g := GROUND_TOP
	_prop_plane(57, 62, M_C_GREEN)
	_prop_plane(127, 62, M_C_GREEN)
	# 油罐
	for z in [40, 68, 96]:
		fill_cylinder(222, g, z, 11, 18, M_METAL)
		fill_cylinder(222, g + 18, z, 11, 2, M_RED)
	# 直升机坪
	fill_box(170, g - 1, 56, 201, g - 1, 87, M_CONCRETE)
	fill_box(178, g - 1, 62, 180, g - 1, 81, M_YELLOW)
	fill_box(191, g - 1, 62, 193, g - 1, 81, M_YELLOW)
	fill_box(181, g - 1, 70, 190, g - 1, 72, M_YELLOW)
	# 大门两侧沙袋掩体和弹药箱
	for x in [96, 146]:
		fill_box(x, g, 232, x + 13, g + 4, 235, M_SAND)
	for i in 6:
		_crate(30 + i * 12, g, 100, 6, M_WOOD)
		_crate(150 + i * 10, g, 216, 5, M_C_GREEN)


# ---- 机场(飞机地图) ----
func _airport_ground() -> void:
	var g := GROUND_TOP
	fill_box(0, g - 1, 0, SX - 1, g - 1, SZ - 1, M_CONCRETE)
	fill_box(0, g - 1, 156, SX - 1, g - 1, 205, M_ASPHALT)
	for x in range(4, SX - 8, 16):
		fill_box(x, g - 1, 180, x + 8, g - 1, 181, M_WHITE)
	fill_box(0, g - 1, 158, SX - 1, g - 1, 159, M_WHITE)
	fill_box(0, g - 1, 202, SX - 1, g - 1, 203, M_WHITE)

# 可以走进去的大客机,机头朝 +x
func _airliner() -> void:
	var g := GROUND_TOP
	var zc := 90
	var cy := g + 20
	for x in range(36, 185):
		var r := 12.0
		if x < 56:
			r = lerpf(4.0, 12.0, float(x - 36) / 20.0)
		elif x > 160:
			r = 12.0 * sqrt(maxf(0.0, 1.0 - pow(float(x - 160) / 25.0, 2.0)))
		for y in range(cy - 12, cy + 13):
			for z in range(zc - 12, zc + 13):
				var d := Vector2(y - cy, z - zc).length()
				if d > r + 0.4:
					continue
				if d > r - 1.6 or r <= 5.0:
					var m := M_WHITE
					if y >= cy - 1 and y <= cy + 2 and x > 66 and x < 156 and x % 8 < 4:
						m = M_GLASS
					elif x >= 166 and x <= 176 and y >= cy + 1 and y <= cy + 6:
						m = M_GLASS
					elif y == cy - 3:
						m = M_BLUE
					_set_raw(x, y, z, m)
				elif y == g + 13:
					_set_raw(x, y, z, M_TILE)
	# 座椅
	for x in range(76, 150, 9):
		for side in [-1, 1]:
			var z0: int = zc + side * 3
			var z1: int = zc + side * 7
			fill_box(x, g + 14, mini(z0, z1), x + 3, g + 15, maxi(z0, z1), M_BLUE)
			fill_box(x, g + 16, mini(z0, z1), x, g + 19, maxi(z0, z1), M_BLUE)
	# 舱门和登机梯
	fill_box(60, g + 14, zc + 7, 67, g + 25, zc + 13, 0)
	fill_box(60, g, zc + 9, 67, g + 13, zc + 12, M_METAL)
	for i in range(14):
		var z := zc + 13 + (13 - i) * 2
		fill_box(60, g, z, 67, g + i, z + 1, M_METAL)
	# 机翼和引擎
	for side in [-1, 1]:
		for dz in range(11, 56):
			var z: int = zc + side * dz
			var x1 := 122 - int(dz * 0.6)
			var w := 27 - int(dz * 0.35)
			fill_box(x1 - w, g + 14, z, x1, g + 15, z, M_METAL)
		var ez: int = zc + side * 26
		for x in range(96, 115):
			for y in range(-5, 6):
				for k in range(-5, 6):
					var d := Vector2(y, k).length()
					if d <= 5.4 and (d > 3.4 or x == 104):
						_set_raw(x, g + 8 + y, ez + k, M_ORANGE if x > 111 else M_METAL)
		fill_box(102, g + 13, ez - 1, 108, g + 13, ez + 1, M_METAL)
		# 水平尾翼
		for dz in range(8, 24):
			var x1 := 58 - int(dz * 0.5)
			fill_box(x1 - 10, cy + 2, zc + side * dz, x1, cy + 3, zc + side * dz, M_WHITE)
	# 垂直尾翼
	for y in range(cy + 4, g + 43):
		var back := 38
		var front := 64 - int((y - cy - 4) * 0.8)
		for x in range(back, maxi(front, back + 8) + 1):
			var r := lerpf(4.0, 12.0, clampf(float(x - 36) / 20.0, 0.0, 1.0))
			if y > cy + r - 1.6:
				fill_box(x, y, zc - 1, x, y, zc + 1, M_RED if y > g + 34 else M_BLUE)
	# 起落架
	for p in [[162, zc], [104, zc - 7], [104, zc + 7]]:
		fill_box(p[0], g + 3, p[1], p[0] + 1, g + 10, p[1] + 1, M_METAL)
		fill_box(p[0] - 2, g, p[1] - 1, p[0] + 3, g + 3, p[1] + 2, M_DARKWOOD)

# 小型螺旋桨飞机,机头朝 +z
func _prop_plane(x: int, z: int, m: int) -> void:
	var g := GROUND_TOP
	fill_box(x - 3, g + 5, z - 14, x + 3, g + 11, z + 12, m)
	fill_box(x - 2, g + 12, z - 1, x + 2, g + 14, z + 6, M_GLASS)
	fill_box(x - 22, g + 11, z + 1, x + 22, g + 11, z + 8, M_WHITE)
	fill_box(x - 8, g + 8, z - 14, x + 8, g + 8, z - 10, M_WHITE)
	fill_box(x, g + 12, z - 14, x, g + 19, z - 10, m)
	fill_box(x - 1, g + 7, z + 13, x + 1, g + 9, z + 14, M_METAL)
	fill_box(x, g + 2, z + 15, x, g + 14, z + 15, M_DARKWOOD)
	for p in [[x - 4, z + 4], [x + 4, z + 4], [x, z - 11]]:
		fill_box(p[0], g, p[1], p[0], g + 4, p[1] + 1, M_METAL)

func _airport_buildings() -> void:
	var g := GROUND_TOP
	# 机库(正面敞开)
	fill_box(10, g, 6, 11, g + 28, 52, M_METAL)
	fill_box(88, g, 6, 89, g + 28, 52, M_METAL)
	fill_box(10, g, 6, 89, g + 28, 7, M_METAL)
	fill_box(10, g + 29, 6, 89, g + 30, 52, M_ROOF)
	_prop_plane(32, 30, M_RED)
	_prop_plane(68, 30, M_YELLOW)
	# 塔台
	fill_cylinder(196, g, 34, 7, 30, M_CONCRETE)
	fill_box(184, g + 30, 22, 208, g + 30, 46, M_CONCRETE)
	fill_box(185, g + 31, 23, 207, g + 38, 45, M_GLASS)
	fill_box(186, g + 31, 24, 206, g + 38, 44, 0)
	fill_box(183, g + 39, 21, 209, g + 40, 47, M_ROOF)
	# 车辆和行李
	_car(150, 135, true, M_YELLOW)
	_car(190, 120, false, M_BLUE)
	_build_crates(140, 50)
	for i in range(6):
		_crate(40 + i * 3, g, 134, 2, M_C_RED if i % 2 == 0 else M_C_BLUE)
	for p in [[20, 150], [100, 150], [200, 150], [120, 40]]:
		_lamp(p[0], p[1])
	_add_puppet(100.0, g, 140.0, 0.0)
	_add_puppet(170.0, g, 130.0, PI)
	_add_puppet(120.0, g + 14, 90.0, 0.0)
	_add_puppet(60.0, g, 40.0, 0.0, false)


# ---- 彩蛋地图:地下室 ----
func _basement() -> void:
	fill_box(20, 6, 20, 108, 25, 108, 0)
	fill_box(20, 5, 20, 108, 5, 108, M_TILE)
	for x in [42, 86]:
		for z in [42, 86]:
			fill_box(x, 6, z, x + 3, 25, z + 3, M_BRICK)
	# 字条板
	fill_box(51, 6, 78, 52, 9, 78, M_DARKWOOD)
	fill_box(76, 6, 78, 77, 9, 78, M_DARKWOOD)
	fill_box(50, 10, 78, 78, 21, 78, M_WHITE)
	# 宝藏堆
	for i in 5:
		fill_box(54 + i * 2, 6 + i * 2, 30 + i, 74 - i * 2, 7 + i * 2, 42 - i, M_YELLOW)
	_build_crates(24, 96)
	_build_crates(86, 24)
	for z in [52, 66, 80]:
		fill_box(22, 6, z, 25, 17, z + 8, M_DARKWOOD)
		fill_box(103, 6, z, 106, 17, z + 8, M_DARKWOOD)
	for p in [Vector2(35, 35), Vector2(93, 35), Vector2(35, 93), Vector2(93, 93), Vector2(64, 64)]:
		indoor_lights.append(Vector3(p.x * VOX, 23.0 * VOX, p.y * VOX))


func _stages() -> Array:
	match map_id:
		13:
			var ny = preload("res://newyear.gd").new()
			ny.world = self
			ny.g = GROUND_TOP
			return [ny.build_city, ny.build_plaza, ny.finish]
		12:
			var pk = preload("res://peak.gd").new()
			pk.world = self
			pk.g = GROUND_TOP
			return [pk.build_mountain, pk.build_house, pk.build_garage, pk.finish]
		11:
			var wh = preload("res://whitehouse.gd").new()
			wh.world = self
			wh.g = GROUND_TOP
			return [wh.build_lawn, wh.build_house, wh.build_under, wh.finish]
		10:
			return [_mall_shell, _mall_shops, _mall_under, _mall_stairs, _mall_shelter, _mall_lift]
		9:
			return [_base_ground, _base_buildings, _base_props]
		1:
			return [_sub_surface, _sub_hall, _sub_train, _sub_stairs]
		2:
			return [_school_building, _school_field, _school_yard]
		3:
			return [_city_roads, _city_tower, _city_mall, _city_park, _city_houses, _city_props]
		4:
			return [_tower_map]
		6:
			return [_market_shell, _market_shelves, _market_front]
		8:
			return [_basement]
		7:
			return [_airport_ground, _airliner, _airport_buildings]
		5:
			return [_port_base, _port_ship, _port_crane, _port_yard, _port_buildings]
	return [_yard_a, _yard_b]


## Generates the map and builds all chunk meshes over several frames.
## progress is called with a value from 0.0 to 1.0.
func build_all(progress: Callable) -> void:
	progress.call(0.0)
	await get_tree().process_frame
	_fill_ground()
	progress.call(0.04)
	await get_tree().process_frame
	var stages := _stages()
	var n := stages.size()
	for i in range(n):
		var st: Callable = stages[i]
		st.call()
		progress.call(0.04 + 0.16 * float(i + 1) / float(n))
		await get_tree().process_frame

	for ci in range(solid_count.size()):
		if solid_count[ci] > 0:
			dirty[ci] = true
	var total := maxi(dirty.size(), 1)
	while not dirty.is_empty():
		_flush_budget(30)
		progress.call(0.2 + 0.78 * (1.0 - float(dirty.size()) / float(total)))
		await get_tree().process_frame
	_spawn_initial_puppets()
	progress.call(1.0)


func set_ao(on: bool) -> void:
	if on == use_ao:
		return
	use_ao = on
	for ci in range(solid_count.size()):
		if solid_count[ci] > 0:
			dirty[ci] = true
	_async_pending = true


# ---------------------------------------------------------------------------
# Voxel access
# ---------------------------------------------------------------------------

func get_vox(x: int, y: int, z: int) -> int:
	if x < 0 or y < 0 or z < 0 or x >= SX or y >= SY or z >= SZ:
		return 0
	return vox[(y * SZ + z) * SX + x]


func _solid(x: int, y: int, z: int) -> int:
	if x < 0 or y < 0 or z < 0 or x >= SX or y >= SY or z >= SZ:
		return 0
	return 1 if vox[(y * SZ + z) * SX + x] != 0 else 0


func _chunk_index(x: int, y: int, z: int) -> int:
	return (((y >> CS_SHIFT) * NCZ) + (z >> CS_SHIFT)) * NCX + (x >> CS_SHIFT)


func _set_raw(x: int, y: int, z: int, m: int) -> void:
	if x < 0 or y < 0 or z < 0 or x >= SX or y >= SY or z >= SZ:
		return
	var i := (y * SZ + z) * SX + x
	var old := vox[i]
	if old == m:
		return
	vox[i] = m
	var ci := _chunk_index(x, y, z)
	if old == 0:
		solid_count[ci] += 1
	elif m == 0:
		solid_count[ci] -= 1


func _mark_dirty(x: int, y: int, z: int) -> void:
	var cx := x >> CS_SHIFT
	var cy := y >> CS_SHIFT
	var cz := z >> CS_SHIFT
	dirty[(cy * NCZ + cz) * NCX + cx] = true
	var lx := x & (CS - 1)
	var ly := y & (CS - 1)
	var lz := z & (CS - 1)
	if lx == 0 and cx > 0:
		dirty[(cy * NCZ + cz) * NCX + cx - 1] = true
	if lx == CS - 1 and cx < NCX - 1:
		dirty[(cy * NCZ + cz) * NCX + cx + 1] = true
	if ly == 0 and cy > 0:
		dirty[((cy - 1) * NCZ + cz) * NCX + cx] = true
	if ly == CS - 1 and cy < NCY - 1:
		dirty[((cy + 1) * NCZ + cz) * NCX + cx] = true
	if lz == 0 and cz > 0:
		dirty[(cy * NCZ + cz - 1) * NCX + cx] = true
	if lz == CS - 1 and cz < NCZ - 1:
		dirty[(cy * NCZ + cz + 1) * NCX + cx] = true


func _mark_dirty_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> void:
	var cx0 := maxi(x0, 0) >> CS_SHIFT
	var cx1 := mini(x1, SX - 1) >> CS_SHIFT
	var cy0 := maxi(y0, 0) >> CS_SHIFT
	var cy1 := mini(y1, SY - 1) >> CS_SHIFT
	var cz0 := maxi(z0, 0) >> CS_SHIFT
	var cz1 := mini(z1, SZ - 1) >> CS_SHIFT
	for cy in range(cy0, cy1 + 1):
		for cz in range(cz0, cz1 + 1):
			for cx in range(cx0, cx1 + 1):
				dirty[(cy * NCZ + cz) * NCX + cx] = true


func _remove_voxel(x: int, y: int, z: int) -> void:
	_set_raw(x, y, z, 0)
	_mark_dirty(x, y, z)


@warning_ignore("integer_division")
func _decode(i: int) -> Vector3i:
	var x := i % SX
	var t := i / SX
	return Vector3i(x, t / SZ, t % SZ)


# ---------------------------------------------------------------------------
# Meshing
# ---------------------------------------------------------------------------

func _voxel_color(m: int, x: int, y: int, z: int) -> Color:
	var base: Color = palette[m]
	var h := ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) & 255
	var s := 0.86 + float(h) / 255.0 * 0.14
	return Color(base.r * s, base.g * s, base.b * s)


## Ambient occlusion level (0..3) of one face corner.
func _vertex_ao(x: int, y: int, z: int, d: Vector3i, cv: Vector3) -> int:
	var bx := x + d.x
	var by := y + d.y
	var bz := z + d.z
	var ox := int(cv.x) * 2 - 1
	var oy := int(cv.y) * 2 - 1
	var oz := int(cv.z) * 2 - 1
	var s1 := 0
	var s2 := 0
	var c := 0
	if d.x != 0:
		s1 = _solid(bx, by + oy, bz)
		s2 = _solid(bx, by, bz + oz)
		c = _solid(bx, by + oy, bz + oz)
	elif d.y != 0:
		s1 = _solid(bx + ox, by, bz)
		s2 = _solid(bx, by, bz + oz)
		c = _solid(bx + ox, by, bz + oz)
	else:
		s1 = _solid(bx + ox, by, bz)
		s2 = _solid(bx, by + oy, bz)
		c = _solid(bx + ox, by + oy, bz)
	if s1 == 1 and s2 == 1:
		return 0
	return 3 - (s1 + s2 + c)


func _emit_faces(x: int, y: int, z: int, m: int, origin: Vector3, md: MeshData) -> void:
	var col := _voxel_color(m, x, y, z)
	var alpha := float(m) / 255.0
	var base_pos := Vector3(x, y, z)
	for f in range(6):
		var d: Vector3i = FACE_DIRS[f]
		if get_vox(x + d.x, y + d.y, z + d.z) != 0:
			continue
		if y == 0 and f == 1:
			continue
		var base := md.verts.size()
		var corners: Array = FACE_VERTS[f]
		var nrm := Vector3(d)
		if use_ao:
			if f == 0 and _solid(x + 1, y + 1, z) == 0 and _solid(x - 1, y + 1, z) == 0 and _solid(x, y + 1, z + 1) == 0 and _solid(x, y + 1, z - 1) == 0:
				_aos[0] = 3
				_aos[1] = 3
				_aos[2] = 3
				_aos[3] = 3
			else:
				for k in range(4):
					_aos[k] = _vertex_ao(x, y, z, d, corners[k])
		else:
			_aos[0] = 3
			_aos[1] = 3
			_aos[2] = 3
			_aos[3] = 3
		for k in range(4):
			var cv: Vector3 = corners[k]
			var shade: float = AO_CURVE[_aos[k]]
			md.verts.append((base_pos + cv) * VOX - origin)
			md.norms.append(nrm)
			md.cols.append(Color(col.r * shade, col.g * shade, col.b * shade, alpha))
		if _aos[1] + _aos[3] > _aos[0] + _aos[2]:
			md.idxs.append(base + 1)
			md.idxs.append(base + 2)
			md.idxs.append(base + 3)
			md.idxs.append(base + 1)
			md.idxs.append(base + 3)
			md.idxs.append(base)
		else:
			md.idxs.append(base)
			md.idxs.append(base + 1)
			md.idxs.append(base + 2)
			md.idxs.append(base)
			md.idxs.append(base + 2)
			md.idxs.append(base + 3)


func _to_mesh(md: MeshData) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if md.verts.size() == 0:
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = md.verts
	arrays[Mesh.ARRAY_NORMAL] = md.norms
	arrays[Mesh.ARRAY_COLOR] = md.cols
	arrays[Mesh.ARRAY_INDEX] = md.idxs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_chunk(cx: int, cy: int, cz: int) -> void:
	var ci := (cy * NCZ + cz) * NCX + cx
	var node = chunk_nodes[ci]
	if solid_count[ci] <= 0:
		if node != null:
			node.queue_free()
			chunk_nodes[ci] = null
		return

	var x0 := cx * CS
	var y0 := cy * CS
	var z0 := cz * CS
	var origin := Vector3(x0, y0, z0) * VOX
	var md := MeshData.new()
	for y in range(y0, y0 + CS):
		for z in range(z0, z0 + CS):
			var row := (y * SZ + z) * SX
			for x in range(x0, x0 + CS):
				var m := vox[row + x]
				if m != 0:
					_emit_faces(x, y, z, m, origin, md)

	var mesh := _to_mesh(md)
	var mi: MeshInstance3D
	var cs_node: CollisionShape3D
	if node == null:
		mi = MeshInstance3D.new()
		mi.position = origin
		mi.material_override = chunk_mat
		add_child(mi)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		mi.add_child(body)
		cs_node = CollisionShape3D.new()
		body.add_child(cs_node)
		chunk_nodes[ci] = mi
	else:
		mi = node
		var body_node := mi.get_child(0) as StaticBody3D
		cs_node = body_node.get_child(0) as CollisionShape3D

	mi.mesh = mesh
	if mesh.get_surface_count() > 0:
		cs_node.shape = mesh.create_trimesh_shape()
	else:
		cs_node.shape = null


@warning_ignore("integer_division")
func _flush_budget(budget_ms: int) -> void:
	var start := Time.get_ticks_msec()
	var keys := dirty.keys()
	for k in keys:
		var ci: int = k
		dirty.erase(ci)
		var cx := ci % NCX
		var t := ci / NCX
		var cz := t % NCZ
		var cy := t / NCZ
		_build_chunk(cx, cy, cz)
		if Time.get_ticks_msec() - start >= budget_ms:
			break


## Rebuilds every dirty chunk right now (used after explosions so colliders are up to date).
func flush() -> void:
	if dirty.is_empty():
		return
	_flush_budget(1000000)


# ---------------------------------------------------------------------------
# Puppets
# ---------------------------------------------------------------------------

func spawn_puppet(pos: Vector3, yaw: float, activate_now: bool = false):
	var alive: Array = []
	for p in puppets:
		if is_instance_valid(p):
			alive.append(p)
	puppets = alive
	if puppets.size() >= 24:
		var old = puppets.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var shirts := [Color(0.8, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.25, 0.65, 0.3), Color(0.9, 0.6, 0.15), Color(0.6, 0.3, 0.7)]
	var pu := PuppetScript.new()
	add_child(pu)
	pu.build(self, pos, yaw, shirts[rng.randi() % shirts.size()])
	puppets.append(pu)
	if activate_now:
		pu.activate()
	return pu


func _spawn_initial_puppets() -> void:
	var idx := 0
	for sp in puppet_spawns:
		var arr: Array = sp
		var want_ai := (idx % 2 == 0)
		if arr.size() > 2 and arr[2] is bool:
			want_ai = arr[2]
		idx += 1
		if want_ai and ai_enabled:
			if spawn_enemy(arr[0], arr[1]):
				continue
		spawn_puppet(arr[0], arr[1])


func _add_puppet(vx: float, vy: int, vz: float, yaw: float, ai = null) -> void:
	var entry := [Vector3(vx * VOX, float(vy) * VOX + 0.03, vz * VOX), yaw]
	if ai != null:
		entry.append(ai)
	puppet_spawns.append(entry)


func _blast_puppets(center: Vector3, radius: float) -> void:
	if radius < 0.8:
		return
	for p in puppets:
		if is_instance_valid(p):
			p.blast(center, radius)
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e.blast(center, radius)
	if player_ref != null and is_instance_valid(player_ref):
		var pp: Vector3 = player_ref.global_position + Vector3(0.0, 0.9, 0.0)
		var d := pp.distance_to(center)
		var reach := radius * 1.8 + 0.4
		if d < reach:
			player_ref.damage(60.0 * (1.0 - d / reach), center)


# ---------------------------------------------------------------------------
# Destruction
# ---------------------------------------------------------------------------

@warning_ignore("integer_division")
func explode(center: Vector3, radius: float, flush_now: bool = true) -> void:
	radius *= dmg_scale
	var cx := int(floor(center.x / VOX))
	var cy := int(floor(center.y / VOX))
	var cz := int(floor(center.z / VOX))
	var cr := radius / VOX
	var cr2 := cr * cr
	var ri := int(ceil(cr))
	# harder materials shrink the destroyed radius; big blasts care less about hardness
	var k := lerpf(0.9, 0.5, clampf(radius / 2.0, 0.0, 1.0))
	var chance := 1.0
	if cr < 0.7:
		chance = clampf(cr * cr * 2.0, 0.15, 1.0)

	var removed_pos: Array[Vector3i] = []
	var removed_mat := PackedByteArray()
	for y in range(maxi(cy - ri, 1), mini(cy + ri, SY - 1) + 1):
		for z in range(maxi(cz - ri, 0), mini(cz + ri, SZ - 1) + 1):
			for x in range(maxi(cx - ri, 0), mini(cx + ri, SX - 1) + 1):
				var i := (y * SZ + z) * SX + x
				var m := vox[i]
				if m == 0 or m == M_VIBRANIUM:
					continue
				var dx := x - cx
				var dy := y - cy
				var dz := z - cz
				var d2 := float(dx * dx + dy * dy + dz * dz)
				var shrink := 1.0 - resist_tab[m] * k
				var lim := cr2 * shrink * shrink
				if d2 > lim:
					continue
				if d2 > lim * 0.7 and rng.randf() < 0.35:
					continue
				if chance < 1.0 and rng.randf() > chance:
					continue
				removed_pos.append(Vector3i(x, y, z))
				removed_mat.append(m)
				_set_raw(x, y, z, 0)

	_shatter_glass(removed_pos, removed_mat)
	_blast_puppets(center, radius)
	if radius >= 0.8:
		make_noise(center, 25.0 + radius * 30.0)
	var n := removed_pos.size()
	if n == 0:
		return

	var bmin := removed_pos[0]
	var bmax := removed_pos[0]
	for q in removed_pos:
		bmin = Vector3i(mini(bmin.x, q.x), mini(bmin.y, q.y), mini(bmin.z, q.z))
		bmax = Vector3i(maxi(bmax.x, q.x), maxi(bmax.y, q.y), maxi(bmax.z, q.z))
	_mark_dirty_box(bmin.x - 1, bmin.y - 1, bmin.z - 1, bmax.x + 1, bmax.y + 1, bmax.z + 1)

	if radius >= 0.8:
		_blast_debris(center, radius)
	_explode_audio_fx(center, radius, removed_pos, removed_mat)

	# Flying debris (count depends on blast size; shape/mass/bounce depend on the material)
	var want := mini(n, 1 + int(radius * 22.0))
	var step := maxi(1, n / want)
	var j := 0
	while j < n:
		var p := removed_pos[j]
		var wp := (Vector3(p) + Vector3(0.5, 0.5, 0.5)) * VOX
		var away := wp - center
		var dirv: Vector3 = away.normalized() if away.length() > 0.001 else Vector3.UP
		var vel := dirv * rng.randf_range(2.0, 4.0 + radius * 3.0) + Vector3(0.0, rng.randf_range(0.5, 3.0), 0.0)
		_spawn_debris(wp, removed_mat[j], vel)
		j += step

	# Anything no longer connected to the ground collapses
	var seeds := {}
	for p in removed_pos:
		for f in range(6):
			var d: Vector3i = FACE_DIRS[f]
			var nx := p.x + d.x
			var ny := p.y + d.y
			var nz := p.z + d.z
			if nx < 0 or nx >= SX or ny < GROUND_TOP or ny >= SY or nz < 0 or nz >= SZ:
				continue
			var ni := (ny * SZ + nz) * SX + nx
			if vox[ni] != 0:
				seeds[ni] = true
	_check_floating(seeds.keys(), center)

	if radius >= 0.8:
		_spawn_flash(center, radius)
	if flush_now:
		flush()
	else:
		_async_pending = true


## Glass breaks as a whole pane: everything glass-connected to a broken glass voxel goes too.
func _shatter_glass(removed_pos: Array[Vector3i], removed_mat: PackedByteArray) -> void:
	var queue: Array[Vector3i] = []
	for j in range(removed_pos.size()):
		if removed_mat[j] == M_GLASS:
			queue.append(removed_pos[j])
	if queue.is_empty():
		return
	var budget := 700
	var head := 0
	while head < queue.size() and budget > 0:
		var p: Vector3i = queue[head]
		head += 1
		for f in range(6):
			var d: Vector3i = FACE_DIRS[f]
			var nx := p.x + d.x
			var ny := p.y + d.y
			var nz := p.z + d.z
			if nx < 0 or nx >= SX or ny < 1 or ny >= SY or nz < 0 or nz >= SZ:
				continue
			var ni := (ny * SZ + nz) * SX + nx
			if vox[ni] == M_GLASS:
				var np := Vector3i(nx, ny, nz)
				removed_pos.append(np)
				removed_mat.append(M_GLASS)
				_set_raw(nx, ny, nz, 0)
				queue.append(np)
				budget -= 1


## Shock wave: pushes loose debris and fallen chunks away from the blast.
func _blast_debris(center: Vector3, radius: float) -> void:
	var reach := radius * 3.0
	for rb in debris_list:
		if not is_instance_valid(rb):
			continue
		var d: Vector3 = rb.global_position - center
		var dist := d.length()
		if dist < reach:
			var f := radius * 14.0 / (dist + 0.6)
			rb.apply_central_impulse((d.normalized() + Vector3(0.0, 0.4, 0.0)) * f * rb.mass)
	for rb in body_list:
		if not is_instance_valid(rb):
			continue
		var d2: Vector3 = rb.global_position - center
		var dist2 := d2.length()
		if dist2 < reach:
			var f2 := radius * 4.0 / (dist2 + 0.8)
			rb.apply_central_impulse((d2.normalized() + Vector3(0.0, 0.3, 0.0)) * f2 * rb.mass)


@warning_ignore("integer_division")
func _explode_audio_fx(center: Vector3, radius: float, removed_pos: Array[Vector3i], removed_mat: PackedByteArray) -> void:
	var n := removed_pos.size()
	var fam_count := [0, 0, 0, 0, 0, 0]
	var sample_step := maxi(1, n / 40)
	var avg := Vector3.ZERO
	var samples := 0
	var j := 0
	while j < n:
		var mm := removed_mat[j]
		var fam_i: int = MAT_PROPS[mm][1]
		fam_count[fam_i] += 1
		var pc: Color = palette[mm]
		avg += Vector3(pc.r, pc.g, pc.b)
		samples += 1
		j += sample_step
	var dom := 1
	var best := -1
	for fi2 in range(6):
		if fam_count[fi2] > best:
			best = fam_count[fi2]
			dom = fi2
	var avg_col := Color(avg.x / float(samples), avg.y / float(samples), avg.z / float(samples), 0.75)

	if sfx != null:
		var vol := lerpf(-16.0, -2.0, clampf(float(n) / 250.0, 0.0, 1.0))
		var pitch := clampf(1.35 - radius * 0.25, 0.7, 1.3)
		sfx.play3d(BREAK_NAMES[dom], center, vol, pitch, 10.0)
		if fam_count[FAM_GLASS] > 0 and dom != FAM_GLASS:
			sfx.play3d("break_glass", center, -8.0, 1.0, 10.0)
		if radius >= 1.6:
			sfx.play3d("boom_big", center, 0.0, 1.0, 24.0)
		elif radius >= 0.8:
			sfx.play3d("boom_med", center, -2.0, 1.0, 16.0)

	if radius >= 0.8:
		_emit(0, center, Color(minf(avg_col.r * 1.15, 1.0), minf(avg_col.g * 1.15, 1.0), minf(avg_col.b * 1.15, 1.0), 0.7), Vector3.UP)
		_emit(0, center + Vector3(0.0, 0.3, 0.0), Color(0.75, 0.72, 0.66, 0.6), Vector3.UP)
		if radius >= 1.6:
			_emit(2, center, Color(0.25, 0.25, 0.27, 0.55), Vector3.UP)
		if fam_count[FAM_METAL] > 0:
			_emit(1, center, Color(1.0, 0.9, 0.6, 1.0), Vector3.UP)


@warning_ignore("integer_division")
func _check_floating(seeds: Array, blast_center: Vector3) -> void:
	var pass_base := stamp_counter
	for s_var in seeds:
		var s: int = s_var
		if vox[s] == 0:
			continue
		if visit_stamp[s] > pass_base:
			continue
		stamp_counter += 1
		var my_id := stamp_counter
		var stack: Array[int] = []
		stack.append(s)
		visit_stamp[s] = my_id
		var island := PackedInt32Array()
		var anchored := false
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			island.append(cur)
			if island.size() > float_limit:
				anchored = true
				break
			var x := cur % SX
			var t := cur / SX
			var z := t % SZ
			var y := t / SZ
			for fi in DFS_ORDER:
				var d: Vector3i = FACE_DIRS[fi]
				var nx := x + d.x
				var ny := y + d.y
				var nz := z + d.z
				if nx < 0 or nx >= SX or ny < 0 or ny >= SY or nz < 0 or nz >= SZ:
					continue
				var ni := (ny * SZ + nz) * SX + nx
				if vox[ni] == 0:
					continue
				if ny < GROUND_TOP:
					anchored = true
					break
				var st := visit_stamp[ni]
				if st == my_id:
					continue
				if st > pass_base:
					anchored = true
					break
				visit_stamp[ni] = my_id
				stack.append(ni)
			if anchored:
				break
		if anchored:
			continue
		_detach_island(island, blast_center)


func _detach_island(island: PackedInt32Array, blast_center: Vector3) -> void:
	var n := island.size()
	if n == 0:
		return

	# Tiny pieces just become debris cubes
	if n < MIN_BODY_VOXELS:
		for i in island:
			var c := _decode(i)
			var m := vox[i]
			var wp := (Vector3(c) + Vector3(0.5, 0.5, 0.5)) * VOX
			_remove_voxel(c.x, c.y, c.z)
			_spawn_debris(wp, m, Vector3.ZERO)
		return

	# Larger pieces become one rigid body made of the voxels' surface
	var sum := Vector3.ZERO
	var vmap := {}
	var cmin := Vector3(1e9, 1e9, 1e9)
	var cmax := Vector3(-1e9, -1e9, -1e9)
	for i in island:
		var c := _decode(i)
		var cc := Vector3(c.x + 0.5, c.y + 0.5, c.z + 0.5)
		sum += cc
		vmap[i] = vox[i]
		cmin = cmin.min(cc)
		cmax = cmax.max(cc)
	var center := sum / float(n) * VOX

	var prev_ao := use_ao
	if n > 2500:
		use_ao = false   # keep big collapses fast
	var md := MeshData.new()
	for i in island:
		var c := _decode(i)
		_emit_faces(c.x, c.y, c.z, vox[i], center, md)
	use_ao = prev_ao
	var mesh := _to_mesh(md)
	for i in island:
		var c := _decode(i)
		_remove_voxel(c.x, c.y, c.z)
	if mesh.get_surface_count() == 0:
		return

	var body := RigidBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 9
	body.mass = clampf(float(n) * 0.03, 0.5, 300.0)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = body_mat
	body.add_child(mi)
	body.set_meta("vmap", vmap)
	body.set_meta("c0", center)
	body.set_meta("lmin", cmin * VOX - center - Vector3.ONE * VOX * 0.5)
	body.set_meta("lmax", cmax * VOX - center + Vector3.ONE * VOX * 0.5)
	var shape := mesh.create_convex_shape(true, true)
	if shape != null:
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
	debris_root.add_child(body)
	body.position = center

	var away := center - blast_center
	if away.length() > 0.01:
		body.linear_velocity = away.normalized() * 1.5
	body.angular_velocity = Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))

	body_list.append(body)
	if body_list.size() > max_bodies:
		var old = body_list.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	if sfx != null:
		sfx.play3d("collapse", center, lerpf(-10.0, 0.0, clampf(float(n) / 3000.0, 0.0, 1.0)), 1.0, 22.0)
	body.contact_monitor = true
	body.max_contacts_reported = 3
	body.body_entered.connect(_on_chunk_hit.bind(body, n))
	get_tree().create_timer(150.0).timeout.connect(body.queue_free)


func _debris_mat(m: int) -> ShaderMaterial:
	if debris_mats.has(m):
		return debris_mats[m]
	var sm := _make_shader_mat(true)
	sm.set_shader_parameter("use_vcol", false)
	sm.set_shader_parameter("mat_id", m)
	sm.set_shader_parameter("base_color", palette[m])
	debris_mats[m] = sm
	return sm


func _phys_mat(m: int) -> PhysicsMaterial:
	if phys_mats.has(m):
		return phys_mats[m]
	var pm := PhysicsMaterial.new()
	pm.bounce = MAT_PROPS[m][3]
	pm.friction = MAT_PROPS[m][4]
	phys_mats[m] = pm
	return pm


## Shared mesh + collision shape per debris shape/size class.
func _debris_assets(kind: int, size_mul: float) -> Array:
	var q := snappedf(size_mul, 0.1)
	var key := kind * 1000 + int(q * 10.0)
	if debris_assets.has(key):
		return debris_assets[key]
	var s := VOX * 1.6 * q
	var size := Vector3(s, s, s)
	if kind == 1:
		size = Vector3(s * 0.55, s * 0.55, s * 2.2)
	elif kind == 2:
		size = Vector3(s * 1.2, s * 0.25, s * 1.2)
	var bm := BoxMesh.new()
	bm.size = size
	var bs := BoxShape3D.new()
	bs.size = size
	var arr := [bm, bs]
	debris_assets[key] = arr
	return arr


func _spawn_debris(pos: Vector3, m: int, vel: Vector3) -> void:
	if m <= 0 or m >= palette.size():
		return
	var props: Array = MAT_PROPS[m]
	var fam: int = props[1]
	if debris_list.size() >= max_debris:
		var old = debris_list.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1
	rb.mass = props[2]
	rb.physics_material_override = _phys_mat(m)
	if fam == FAM_LEAF or fam == FAM_DIRT:
		rb.linear_damp = 0.6
		rb.angular_damp = 1.0
	if fam == FAM_LEAF:
		rb.gravity_scale = 0.35
	var assets := _debris_assets(props[7], float(props[5]) * rng.randf_range(0.85, 1.2))
	var mi := MeshInstance3D.new()
	mi.mesh = assets[0]
	mi.material_override = _debris_mat(m)
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = assets[1]
	rb.add_child(cs)
	debris_root.add_child(rb)
	rb.position = pos
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0))
	debris_list.append(rb)
	rb.set_meta("buoy", _buoyancy_for_family(fam))
	if sfx != null and fam != FAM_LEAF and rng.randi() % 3 == 0:
		rb.contact_monitor = true
		rb.max_contacts_reported = 1
		rb.body_entered.connect(_on_debris_hit.bind(rb, fam))
	get_tree().create_timer(rng.randf_range(6.0, 11.0) * float(props[6])).timeout.connect(rb.queue_free)


func _on_debris_hit(_other: Node, rb, fam: int) -> void:
	if sfx == null or not is_instance_valid(rb):
		return
	var speed: float = rb.linear_velocity.length()
	if speed < 1.6:
		return
	var now := Time.get_ticks_msec()
	if now - int(rb.get_meta("snd", 0)) < 250:
		return
	rb.set_meta("snd", now)
	sfx.play3d(IMPACT_NAMES[fam], rb.global_position, clampf(-20.0 + speed * 2.2, -20.0, -4.0), 1.0, 6.0)


func _on_chunk_hit(_other: Node, body, n: int) -> void:
	if sfx == null or not is_instance_valid(body):
		return
	var speed: float = body.linear_velocity.length()
	if speed < 2.5:
		return
	var now := Time.get_ticks_msec()
	if now - int(body.get_meta("snd", 0)) < 500:
		return
	body.set_meta("snd", now)
	var pos: Vector3 = body.global_position
	sfx.play3d("break_stone", pos, clampf(-12.0 + float(n) * 0.002 + speed, -12.0, 0.0), 0.8, 14.0)
	_emit(0, pos, Color(0.72, 0.7, 0.64, 0.8), Vector3.UP)


func _spawn_flash(pos: Vector3, radius: float) -> void:
	var sphere := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	sphere.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.7, 0.25, 0.9)
	sphere.material_override = mat
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sphere.scale = Vector3.ONE * radius * 0.4
	add_child(sphere)
	sphere.position = pos

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 6.0
	light.omni_range = radius * 5.0
	light.shadow_enabled = false
	add_child(light)
	light.position = pos

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sphere, "scale", Vector3.ONE * radius * 1.3, 0.25)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.chain().tween_callback(sphere.queue_free)
	tw.tween_callback(light.queue_free)


func place_block(center: Vector3, half: int, m: int) -> void:
	var cx := int(floor(center.x / VOX))
	var cy := int(floor(center.y / VOX))
	var cz := int(floor(center.z / VOX))
	var changed := false
	for y in range(maxi(cy - half, 1), mini(cy + half, SY - 1) + 1):
		for z in range(maxi(cz - half, 0), mini(cz + half, SZ - 1) + 1):
			for x in range(maxi(cx - half, 0), mini(cx + half, SX - 1) + 1):
				if vox[(y * SZ + z) * SX + x] == 0:
					_set_raw(x, y, z, m)
					changed = true
	if changed:
		_mark_dirty_box(cx - half - 1, cy - half - 1, cz - half - 1, cx + half + 1, cy + half + 1, cz + half + 1)
		flush()
		if sfx != null:
			sfx.play3d("place", center, -4.0, 1.0, 8.0)


# ---------------------------------------------------------------------------
# Generation helpers
# ---------------------------------------------------------------------------

func fill_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, m: int) -> void:
	for y in range(maxi(y0, 0), mini(y1, SY - 1) + 1):
		for z in range(maxi(z0, 0), mini(z1, SZ - 1) + 1):
			for x in range(maxi(x0, 0), mini(x1, SX - 1) + 1):
				_set_raw(x, y, z, m)


func fill_sphere(cx: int, cy: int, cz: int, r: int, m: int) -> void:
	var r2 := r * r + r
	for y in range(cy - r, cy + r + 1):
		for z in range(cz - r, cz + r + 1):
			for x in range(cx - r, cx + r + 1):
				var dx := x - cx
				var dy := y - cy
				var dz := z - cz
				if dx * dx + dy * dy + dz * dz <= r2:
					_set_raw(x, y, z, m)


func fill_cylinder(cx: int, y0: int, cz: int, r: int, h: int, m: int) -> void:
	var r2 := r * r + r
	for y in range(y0, y0 + h):
		for z in range(cz - r, cz + r + 1):
			for x in range(cx - r, cx + r + 1):
				var dx := x - cx
				var dz := z - cz
				if dx * dx + dz * dz <= r2:
					_set_raw(x, y, z, m)


## Fast ground fill: bedrock, dirt layers and a grass top; GROUND_TOP layers in total.
func _fill_ground() -> void:
	vox.clear()
	var layer_sz := SX * SZ
	var layers: Array = []
	layers.append(M_BEDROCK)
	for _i in range(GROUND_TOP - 2):
		layers.append(M_DIRT)
	layers.append(M_GRASS)
	for m in layers:
		var layer := PackedByteArray()
		layer.resize(layer_sz)
		layer.fill(m)
		vox.append_array(layer)
	var rest := PackedByteArray()
	rest.resize(layer_sz * (SY - layers.size()))
	vox.append_array(rest)
	solid_count.fill(0)
	for cy in range(NCY):
		var rows := clampi(layers.size() - cy * CS, 0, CS)
		if rows <= 0:
			break
		for cz in range(NCZ):
			for cx in range(NCX):
				solid_count[(cy * NCZ + cz) * NCX + cx] = CS * CS * rows


func _crate(x: int, y: int, z: int, s: int, m: int) -> void:
	fill_box(x, y, z, x + s - 1, y + s - 1, z + s - 1, m)


func _build_crates(x0: int, z0: int) -> void:
	var b := GROUND_TOP
	for i in range(3):
		_crate(x0 + i * 6, b, z0, 5, M_WOOD if i % 2 == 0 else M_DARKWOOD)
	for i in range(2):
		_crate(x0 + 3 + i * 6, b + 5, z0, 5, M_DARKWOOD if i % 2 == 0 else M_WOOD)
	_crate(x0 + 6, b + 10, z0, 5, M_WOOD)


func _build_tree(x: int, z: int, th: int) -> void:
	var b := GROUND_TOP
	fill_cylinder(x, b, z, 2, th, M_BARK)
	fill_sphere(x, b + th + 3, z, 8, M_LEAF)
	fill_sphere(x + 4, b + th + 7, z + 2, 5, M_LEAF)


func _lamp(x: int, z: int) -> void:
	var b := GROUND_TOP
	fill_box(x, b, z, x, b + 20, z, M_METAL)
	fill_box(x, b + 20, z, x + 4, b + 20, z, M_METAL)
	fill_box(x + 3, b + 19, z, x + 5, b + 19, z, M_YELLOW)


func _bench(x: int, z: int) -> void:
	var b := GROUND_TOP
	fill_box(x, b + 2, z, x + 5, b + 2, z + 1, M_WOOD)
	fill_box(x, b + 3, z + 1, x + 5, b + 5, z + 1, M_WOOD)
	fill_box(x, b, z, x, b + 1, z + 1, M_METAL)
	fill_box(x + 5, b, z, x + 5, b + 1, z + 1, M_METAL)


func _car_box(cx: int, cz: int, along_x: bool, u0: int, u1: int, v0: int, v1: int, y0: int, y1: int, m: int) -> void:
	if along_x:
		fill_box(cx + u0, y0, cz + v0, cx + u1, y1, cz + v1, m)
	else:
		fill_box(cx + v0, y0, cz + u0, cx + v1, y1, cz + u1, m)


func _car(cx: int, cz: int, along_x: bool, m: int) -> void:
	var g := GROUND_TOP
	for u in [-8, 5]:
		_car_box(cx, cz, along_x, u, u + 3, -6, 5, g, g + 2, M_BEDROCK)
	_car_box(cx, cz, along_x, -11, 10, -5, 4, g + 2, g + 5, m)
	_car_box(cx, cz, along_x, -5, 4, -4, 3, g + 6, g + 8, M_GLASS)
	_car_box(cx, cz, along_x, -5, 4, -4, 3, g + 9, g + 9, m)
	_car_box(cx, cz, along_x, 10, 10, -4, -3, g + 3, g + 3, M_YELLOW)
	_car_box(cx, cz, along_x, 10, 10, 2, 3, g + 3, g + 3, M_YELLOW)
	_car_box(cx, cz, along_x, -11, -11, -4, -3, g + 3, g + 3, M_RED)
	_car_box(cx, cz, along_x, -11, -11, 2, 3, g + 3, g + 3, M_RED)


func _roof_gable(x0: int, x1: int, z0: int, z1: int, top: int) -> void:
	var d := z1 - z0 + 1
	var k2 := 0
	while k2 < (d >> 2) + 1:
		var lz2 := z0 + 2 * k2
		var rz2 := z1 - 2 * k2
		if lz2 > rz2:
			break
		fill_box(x0 - 2, top + k2, lz2, x1 + 2, top + k2 + 1, lz2 + 1, M_ROOF)
		fill_box(x0 - 2, top + k2, rz2 - 1, x1 + 2, top + k2 + 1, rz2, M_ROOF)
		if lz2 + 2 < rz2 - 2:
			fill_box(x0, top + k2, lz2 + 2, x0 + 1, top + k2, rz2 - 2, M_BRICK)
			fill_box(x1 - 1, top + k2, lz2 + 2, x1, top + k2, rz2 - 2, M_BRICK)
		k2 += 1


## Stair core: interior 12 (x) x 18 (z); border voxels are walls.
## Builds `levels` flights from level 0 (surface yb) up to level `levels` (the roof).
## Doors: north wall at every level, south wall at level 0 only (or all levels if south_all).
func _stair_core(x0: int, z0: int, yb: int, levels: int, south_all: bool) -> void:
	var ytop := yb + levels * FH
	fill_box(x0 + 1, yb, z0 + 1, x0 + 10, ytop - 1, z0 + 16, 0)
	fill_box(x0, yb, z0, x0 + 11, ytop - 1, z0, M_CONCRETE)
	fill_box(x0, yb, z0 + 17, x0 + 11, ytop - 1, z0 + 17, M_CONCRETE)
	fill_box(x0, yb, z0, x0, ytop - 1, z0 + 17, M_CONCRETE)
	fill_box(x0 + 11, yb, z0, x0 + 11, ytop - 1, z0 + 17, M_CONCRETE)
	for k in range(1, levels + 1):
		var yk := yb + k * FH
		fill_box(x0 + 1, yk - 1, z0 + 1, x0 + 10, yk - 1, z0 + 16, M_CONCRETE)
		if (k - 1) % 2 == 0:
			fill_box(x0 + 1, yk - 1, z0 + 2, x0 + 5, yk - 1, z0 + 14, 0)
		else:
			fill_box(x0 + 6, yk - 1, z0 + 3, x0 + 10, yk - 1, z0 + 15, 0)
	for f in range(levels):
		var yf := yb + f * FH
		for i in range(FH):
			if f % 2 == 0:
				fill_box(x0 + 1, yf, z0 + 2 + i, x0 + 5, yf + i, z0 + 2 + i, M_CONCRETE)
			else:
				fill_box(x0 + 6, yf, z0 + 15 - i, x0 + 10, yf + i, z0 + 15 - i, M_CONCRETE)
		fill_box(x0 + 6, yf, z0, x0 + 9, yf + 9, z0, 0)
		if south_all or f == 0:
			fill_box(x0 + 2, yf, z0 + 17, x0 + 5, yf + 9, z0 + 17, 0)


## Multi-storey building with window bands, partitions, desks and a stair core in the middle.
func _tower_building(x0: int, z0: int, w: int, d: int, floors: int, wall: int, roof_detail: bool) -> void:
	var g := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	var xc := x0 + (w >> 1)
	var zm := z0 + (d >> 1)
	var cx := x0 + ((w - 12) >> 1)
	var cz := z0 + ((d - 18) >> 1)
	fill_box(x0, g - 1, z0, x1, g - 1, z1, M_TILE)
	for k in range(floors):
		var yk := g + k * FH
		fill_box(x0, yk, z0, x1, yk + 12, z0 + 1, wall)
		fill_box(x0, yk, z1 - 1, x1, yk + 12, z1, wall)
		fill_box(x0, yk, z0, x0 + 1, yk + 12, z1, wall)
		fill_box(x1 - 1, yk, z0, x1, yk + 12, z1, wall)
		var wx := x0 + 4
		while wx + 6 < x1 - 3:
			fill_box(wx, yk + 3, z0, wx + 5, yk + 9, z0 + 1, 0)
			fill_box(wx, yk + 3, z0, wx + 5, yk + 9, z0, M_GLASS)
			fill_box(wx, yk + 3, z1 - 1, wx + 5, yk + 9, z1, 0)
			fill_box(wx, yk + 3, z1, wx + 5, yk + 9, z1, M_GLASS)
			wx += 10
		var wz := z0 + 4
		while wz + 6 < z1 - 3:
			fill_box(x0, yk + 3, wz, x0 + 1, yk + 9, wz + 5, 0)
			fill_box(x0, yk + 3, wz, x0, yk + 9, wz + 5, M_GLASS)
			fill_box(x1 - 1, yk + 3, wz, x1, yk + 9, wz + 5, 0)
			fill_box(x1, yk + 3, wz, x1, yk + 9, wz + 5, M_GLASS)
			wz += 10
		# partitions with doorways
		fill_box(x0 + 8, yk, z0 + 2, x0 + 8, yk + 12, z1 - 2, M_PLASTER)
		fill_box(x0 + 8, yk, zm - 3, x0 + 8, yk + 9, zm + 2, 0)
		fill_box(x0 + 2, yk, z1 - 8, x1 - 2, yk + 12, z1 - 8, M_PLASTER)
		fill_box(xc - 7, yk, z1 - 8, xc + 6, yk + 11, z1 - 8, 0)
		# desks along the north wall
		var dx := x0 + 12
		while dx + 6 < x1 - 2:
			fill_box(dx, yk + 3, z0 + 4, dx + 5, yk + 3, z0 + 6, M_DARKWOOD)
			fill_box(dx, yk, z0 + 4, dx, yk + 2, z0 + 6, M_DARKWOOD)
			fill_box(dx + 5, yk, z0 + 4, dx + 5, yk + 2, z0 + 6, M_DARKWOOD)
			dx += 10
		# slab above this floor (the roof slab covers the walls too)
		var ys := yk + FH
		if k < floors - 1:
			fill_box(x0 + 2, ys - 1, z0 + 2, x1 - 2, ys - 1, z1 - 2, M_CONCRETE)
	# roof with parapet
	var yr := g + floors * FH
	fill_box(x0, yr - 1, z0, x1, yr - 1, z1, M_CONCRETE)
	fill_box(x0, yr, z0, x1, yr + 2, z0 + 1, wall)
	fill_box(x0, yr, z1 - 1, x1, yr + 2, z1, wall)
	fill_box(x0, yr, z0, x0 + 1, yr + 2, z1, wall)
	fill_box(x1 - 1, yr, z0, x1, yr + 2, z1, wall)
	# front door and canopy
	fill_box(xc - 8, g, z1 - 1, xc + 7, g + 10, z1, 0)
	fill_box(xc - 8, g + 11, z1 + 1, xc + 7, g + 12, z1 + 6, M_METAL)
	fill_box(xc - 8, g, z1 + 6, xc - 8, g + 10, z1 + 6, M_METAL)
	fill_box(xc + 7, g, z1 + 6, xc + 7, g + 10, z1 + 6, M_METAL)
	_stair_core(cx, cz, g, floors, true)
	if roof_detail:
		fill_box(x0 + 4, yr, z1 - 8, x0 + 9, yr + 2, z1 - 5, M_METAL)
		fill_box(x1 - 10, yr, z0 + 5, x1 - 5, yr + 2, z0 + 9, M_METAL)
		fill_cylinder(x1 - 8, yr, z1 - 8, 3, 6, M_BLUE)
		fill_box(xc, yr, zm, xc, yr + 24, zm, M_METAL)
		fill_box(xc, yr + 25, zm, xc, yr + 26, zm, M_RED)


# ---------------------------------------------------------------------------
# Map 0: yard
# ---------------------------------------------------------------------------

func _yard_a() -> void:
	_build_house(34, 28, 60, 44, 15)
	_build_tower(104, 44, 14, 36)
	_build_shed(8, 40, 22, 16, 12)
	var g := GROUND_TOP
	_add_puppet(50.0, g, 50.0, 0.0)
	_add_puppet(80.0, g, 52.0, 0.0)
	_add_puppet(110.0, g, 50.0, PI)


func _yard_b() -> void:
	var g := GROUND_TOP
	_build_wall(30, 90, 68, 9)
	_build_crates(12, 82)
	_build_crates(100, 84)
	for t3 in [[14, 104, 22], [112, 106, 26], [20, 14, 20], [108, 16, 24]]:
		_build_tree(t3[0], t3[1], t3[2])
	for bx in [50, 58, 70, 78]:
		fill_cylinder(bx, g, 100, 3, 9, M_RED)
	_add_puppet(56.0, g, 96.0, PI)
	_add_puppet(64.0, g, 97.0, PI)
	_add_puppet(72.0, g, 96.0, PI)
	_add_puppet(88.0, g, 98.0, PI)


func _build_house(x0: int, z0: int, w: int, d: int, h: int) -> void:
	var b := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	var xm := x0 + (w >> 1)
	var zm := z0 + (d >> 1)
	var xp := x0 + 40

	fill_box(x0, b - 1, z0, x1, b - 1, z1, M_WOOD)
	fill_box(x0, b, z0, x1, b + h - 1, z0 + 1, M_BRICK)
	fill_box(x0, b, z1 - 1, x1, b + h - 1, z1, M_BRICK)
	fill_box(x0, b, z0, x0 + 1, b + h - 1, z1, M_BRICK)
	fill_box(x1 - 1, b, z0, x1, b + h - 1, z1, M_BRICK)
	fill_box(x0 + 2, b + h - 1, z0 + 2, x1 - 2, b + h - 1, z1 - 2, M_PLASTER)
	fill_box(xm - 4, b, z1 - 1, xm + 3, b + 10, z1, 0)

	for wx in [x0 + 8, x1 - 17]:
		fill_box(wx, b + 5, z1 - 1, wx + 9, b + 10, z1, 0)
		fill_box(wx, b + 5, z1, wx + 9, b + 10, z1, M_GLASS)
		fill_box(wx, b + 5, z0, wx + 9, b + 10, z0 + 1, 0)
		fill_box(wx, b + 5, z0, wx + 9, b + 10, z0, M_GLASS)
	fill_box(x0, b + 5, zm - 5, x0 + 1, b + 10, zm + 4, 0)
	fill_box(x0, b + 5, zm - 5, x0, b + 10, zm + 4, M_GLASS)
	fill_box(x1 - 1, b + 5, zm - 5, x1, b + 10, zm + 4, 0)
	fill_box(x1, b + 5, zm - 5, x1, b + 10, zm + 4, M_GLASS)

	fill_box(xp, b, z0 + 2, xp + 1, b + h - 2, z1 - 2, M_PLASTER)
	fill_box(xp, b, zm - 4, xp + 1, b + 10, zm + 3, 0)

	var tx := x0 + 10
	var tz := z0 + 12
	fill_box(tx, b + 6, tz, tx + 11, b + 6, tz + 7, M_DARKWOOD)
	for lx in [tx, tx + 11]:
		for lz in [tz, tz + 7]:
			fill_box(lx, b, lz, lx, b + 5, lz, M_DARKWOOD)
	fill_box(tx + 2, b + 7, tz + 2, tx + 3, b + 8, tz + 3, M_RED)
	fill_box(tx + 6, b + 7, tz + 3, tx + 7, b + 8, tz + 4, M_YELLOW)

	var sx := x0 + 46
	fill_box(sx, b, z0 + 2, sx, b + 11, z0 + 4, M_DARKWOOD)
	fill_box(sx + 11, b, z0 + 2, sx + 11, b + 11, z0 + 4, M_DARKWOOD)
	for shy in [b + 2, b + 5, b + 8, b + 11]:
		fill_box(sx, shy, z0 + 2, sx + 11, shy, z0 + 4, M_DARKWOOD)
	var item_cols := [M_RED, M_BLUE, M_YELLOW]
	for shy in [b + 3, b + 6, b + 9]:
		for k in range(3):
			fill_box(sx + 2 + k * 3, shy, z0 + 2, sx + 3 + k * 3, shy + 1, z0 + 3, item_cols[(k + shy) % 3])

	_crate(x1 - 8, b, z1 - 8, 5, M_WOOD)
	_crate(x1 - 8, b + 5, z1 - 8, 5, M_DARKWOOD)
	_crate(x1 - 14, b, z1 - 8, 5, M_DARKWOOD)

	_roof_gable(x0, x1, z0, z1, b + h)


func _build_tower(x0: int, z0: int, s: int, hgt: int) -> void:
	var b := GROUND_TOP
	var x1 := x0 + s - 1
	var z1 := z0 + s - 1
	fill_box(x0, b, z0, x1, b + hgt - 1, z1, M_CONCRETE)
	fill_box(x0 + 2, b, z0 + 2, x1 - 2, b + hgt - 3, z1 - 2, 0)
	for fy in [b + 10, b + 22]:
		fill_box(x0 + 6, fy, z0 + 2, x1 - 2, fy, z1 - 2, M_CONCRETE)
	for i in range(10):
		fill_box(x0 + 2, b, z0 + 2 + i, x0 + 5, b + i, z0 + 2 + i, M_CONCRETE)
	fill_box(x0 + 5, b, z1 - 1, x0 + 8, b + 9, z1, 0)
	var mx := x0 + (s >> 1)
	for wy in [b + 13, b + 25]:
		fill_box(mx, wy, z1 - 1, mx + 1, wy + 4, z1, 0)
		fill_box(mx, wy, z0, mx + 1, wy + 4, z0 + 1, 0)
		fill_box(x0, wy, mx, x0 + 1, wy + 4, mx + 1, 0)
		fill_box(x1 - 1, wy, mx, x1, wy + 4, mx + 1, 0)


func _build_shed(x0: int, z0: int, w: int, d: int, h: int) -> void:
	var b := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	fill_box(x0, b, z0, x1, b + h - 1, z1, M_METAL)
	fill_box(x0 + 1, b, z0 + 1, x1 - 1, b + h - 2, z1 - 1, 0)
	var mx := x0 + (w >> 1)
	fill_box(mx - 3, b, z1, mx + 2, b + 9, z1, 0)
	fill_cylinder(x0 + 4, b, z0 + 4, 3, 8, M_RED)
	fill_cylinder(x1 - 4, b, z0 + 4, 3, 8, M_BLUE)


func _build_wall(x0: int, z: int, length: int, h: int) -> void:
	var b := GROUND_TOP
	fill_box(x0, b, z, x0 + length - 1, b + h - 1, z + 1, M_BRICK)
	var mid := x0 + (length >> 1)
	fill_box(mid - 5, b, z, mid + 4, b + h - 1, z + 1, 0)


# ---------------------------------------------------------------------------
# Map 1: subway station (hall carved into thick ground, tracks run along Z)
# ---------------------------------------------------------------------------

func _sub_surface() -> void:
	var t := GROUND_TOP - 1
	fill_box(18, t, 116, 85, t, 172, M_TILE)
	fill_box(34, t, 100, 65, t, 170, M_TILE)
	for pos in [[26, 126], [77, 126], [26, 160], [77, 160]]:
		_lamp(pos[0], pos[1])
	for pos in [[12, 150], [90, 150], [12, 122], [90, 122]]:
		_build_tree(pos[0], pos[1], 18)
	_bench(24, 140)
	_bench(72, 140)
	var g := GROUND_TOP
	_add_puppet(35.0, g, 152.0, 0.0)
	_add_puppet(70.0, g, 150.0, 0.0)


func _sub_hall() -> void:
	# lining first, then carve the hall and the tunnels
	fill_box(24, 5, 10, 75, 28, 99, M_CONCRETE)
	fill_box(26, 6, 12, 73, 26, 97, 0)
	fill_box(24, 6, 10, 25, 26, 99, M_TILE)
	fill_box(74, 6, 10, 75, 26, 99, M_TILE)
	fill_box(26, 6, 10, 73, 26, 11, M_TILE)
	fill_box(26, 6, 98, 73, 26, 99, M_TILE)
	fill_box(26, 5, 12, 73, 5, 97, M_BEDROCK)
	# tunnels (north and south of the hall)
	for tx in [28, 61]:
		fill_box(tx - 2, 5, 2, tx + 12, 23, 11, M_CONCRETE)
		fill_box(tx, 6, 4, tx + 10, 20, 11, 0)
		fill_box(tx - 2, 5, 98, tx + 12, 23, 113, M_CONCRETE)
		fill_box(tx, 6, 98, tx + 10, 20, 111, 0)
		fill_box(tx, 5, 4, tx + 10, 5, 111, M_BEDROCK)
		for z in range(4, 112, 4):
			fill_box(tx, 6, z, tx + 10, 6, z, M_DARKWOOD)
		fill_box(tx + 2, 7, 4, tx + 2, 7, 111, M_METAL)
		fill_box(tx + 8, 7, 4, tx + 8, 7, 111, M_METAL)
	# re-carve the hall part of the tracks (rails also run through the hall)
	# platform
	fill_box(41, 6, 14, 58, 8, 97, M_CONCRETE)
	fill_box(41, 9, 14, 58, 9, 97, M_TILE)
	fill_box(41, 9, 14, 42, 9, 97, M_YELLOW)
	fill_box(57, 9, 14, 58, 9, 97, M_YELLOW)
	for z in [22, 38, 54, 70, 86]:
		fill_box(48, 10, z, 50, 26, z + 2, M_CONCRETE)
	for z in [30, 46, 62, 78]:
		fill_box(52, 10, z, 53, 11, z + 6, M_WOOD)
	# station sign and ceiling light strips
	fill_box(40, 18, 12, 59, 22, 12, M_BLUE)
	for z in range(20, 95, 16):
		for lx in [33, 45, 53, 65]:
			fill_box(lx, 26, z, lx + 1, 26, z + 6, M_WHITE)
	for z in [20, 45, 70, 90]:
		indoor_lights.append(Vector3(49.5 * VOX, 24.0 * VOX, float(z) * VOX))
	var g := 10
	_add_puppet(45.0, g, 30.0, PI * 0.5)
	_add_puppet(54.0, g, 48.0, -PI * 0.5)
	_add_puppet(45.0, g, 64.0, PI * 0.5)
	_add_puppet(54.0, g, 82.0, -PI * 0.5)


func _sub_train() -> void:
	# one train car on the right-hand track (x 59..73)
	fill_box(60, 8, 24, 72, 9, 89, M_METAL)
	for bz in [30, 76]:
		fill_box(62, 7, bz, 70, 7, bz + 7, M_BEDROCK)
	fill_box(60, 10, 24, 61, 21, 89, M_METAL)
	fill_box(71, 10, 24, 72, 21, 89, M_METAL)
	fill_box(60, 10, 24, 72, 21, 25, M_METAL)
	fill_box(60, 10, 88, 72, 21, 89, M_METAL)
	fill_box(60, 22, 24, 72, 23, 89, M_PLASTER)
	fill_box(60, 13, 24, 60, 14, 89, M_BLUE)
	fill_box(72, 13, 24, 72, 14, 89, M_BLUE)
	for z in range(28, 84, 11):
		fill_box(60, 15, z, 61, 19, z + 5, 0)
		fill_box(60, 15, z, 60, 19, z + 5, M_GLASS)
		fill_box(71, 15, z, 72, 19, z + 5, 0)
		fill_box(72, 15, z, 72, 19, z + 5, M_GLASS)
	# open doors facing the platform
	fill_box(60, 10, 40, 61, 20, 47, 0)
	fill_box(60, 10, 66, 61, 20, 73, 0)
	# seats and poles
	fill_box(69, 10, 28, 70, 11, 84, M_RED)
	fill_box(70, 12, 28, 70, 14, 84, M_RED)
	fill_box(62, 10, 28, 63, 11, 37, M_RED)
	fill_box(62, 10, 49, 63, 11, 64, M_RED)
	fill_box(62, 10, 75, 63, 11, 84, M_RED)
	for z in [38, 50, 62, 74]:
		fill_box(66, 10, z, 66, 21, z, M_METAL)
	_add_puppet(66.0, 10, 44.0, PI * 0.5)
	_add_puppet(64.0, 10, 70.0, PI)


func _sub_stairs() -> void:
	# opening in the hall's south wall, platform continues into the stair trench
	fill_box(44, 10, 98, 55, 21, 99, 0)
	fill_box(44, 6, 98, 55, 8, 99, M_CONCRETE)
	fill_box(44, 9, 98, 55, 9, 99, M_TILE)
	for i in range(0, 53):
		var z := 100 + i
		var h := 10 + (i >> 1)
		fill_box(44, h, z, 55, GROUND_TOP, z, 0)
		fill_box(44, h - 1, z, 55, h - 1, z, M_TILE)
		fill_box(43, h - 1, z, 43, GROUND_TOP - 1, z, M_CONCRETE)
		fill_box(56, h - 1, z, 56, GROUND_TOP - 1, z, M_CONCRETE)
	# entrance canopy
	var g := GROUND_TOP
	for px in [41, 57]:
		for pz in [140, 150]:
			fill_box(px, g, pz, px + 1, g + 19, pz + 1, M_CONCRETE)
	fill_box(40, g + 20, 138, 59, g + 21, 153, M_METAL)
	fill_box(40, g + 22, 138, 59, g + 27, 139, M_BLUE)


# ---------------------------------------------------------------------------
# Map 2: school
# ---------------------------------------------------------------------------

func _school_building() -> void:
	var g := GROUND_TOP
	var x0 := 30
	var z0 := 16
	var w := 100
	var d := 32
	var floors := 3
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	fill_box(x0, g - 1, z0, x1, g - 1, z1, M_TILE)
	var centers := [x0 + 18, x0 + 50, x0 + 82]
	for k in range(floors):
		var yk := g + k * FH
		fill_box(x0, yk, z0, x1, yk + 12, z0 + 1, M_PLASTER)
		fill_box(x0, yk, z1 - 1, x1, yk + 12, z1, M_PLASTER)
		fill_box(x0, yk, z0, x0 + 1, yk + 12, z1, M_PLASTER)
		fill_box(x1 - 1, yk, z0, x1, yk + 12, z1, M_PLASTER)
		fill_box(x0, yk, z0, x1, yk + 1, z1, M_BRICK)
		# corridor wall and classroom partitions
		fill_box(x0 + 2, yk, z0 + 20, x1 - 2, yk + 12, z0 + 21, M_PLASTER)
		fill_box(x0 + 34, yk, z0 + 2, x0 + 34, yk + 12, z0 + 19, M_PLASTER)
		fill_box(x0 + 66, yk, z0 + 2, x0 + 66, yk + 12, z0 + 19, M_PLASTER)
		var wx := x0 + 6
		while wx + 8 < x1 - 4:
			fill_box(wx, yk + 3, z0, wx + 7, yk + 9, z0 + 1, 0)
			fill_box(wx, yk + 3, z0, wx + 7, yk + 9, z0, M_GLASS)
			fill_box(wx, yk + 3, z1 - 1, wx + 7, yk + 9, z1, 0)
			fill_box(wx, yk + 3, z1, wx + 7, yk + 9, z1, M_GLASS)
			wx += 12
		for cx in centers:
			fill_box(cx - 3, yk, z0 + 20, cx + 2, yk + 9, z0 + 21, 0)
			# blackboard and teacher desk
			fill_box(cx - 7, yk + 3, z0 + 2, cx + 7, yk + 7, z0 + 2, M_BOARD)
			fill_box(cx - 7, yk + 2, z0 + 2, cx + 7, yk + 2, z0 + 2, M_WOOD)
			fill_box(cx - 3, yk, z0 + 4, cx + 3, yk + 3, z0 + 5, M_DARKWOOD)
			# student desks
			for r in range(3):
				for c in range(5):
					var dx: int = cx - 12 + c * 6
					var dz: int = z0 + 9 + r * 4
					fill_box(dx, yk + 3, dz, dx + 3, yk + 3, dz + 2, M_WOOD)
					fill_box(dx, yk, dz, dx, yk + 2, dz + 2, M_DARKWOOD)
					fill_box(dx + 3, yk, dz, dx + 3, yk + 2, dz + 2, M_DARKWOOD)
		var ys := yk + FH
		if k < floors - 1:
			fill_box(x0 + 2, ys - 1, z0 + 2, x1 - 2, ys - 1, z1 - 2, M_CONCRETE)
	var yr := g + floors * FH
	fill_box(x0, yr - 1, z0, x1, yr - 1, z1, M_CONCRETE)
	fill_box(x0, yr, z0, x1, yr + 2, z0 + 1, M_PLASTER)
	fill_box(x0, yr, z1 - 1, x1, yr + 2, z1, M_PLASTER)
	fill_box(x0, yr, z0, x0 + 1, yr + 2, z1, M_PLASTER)
	fill_box(x1 - 1, yr, z0, x1, yr + 2, z1, M_PLASTER)
	# main entrance
	var xm := x0 + (w >> 1)
	fill_box(xm - 5, g, z1 - 1, xm + 4, g + 10, z1, 0)
	fill_box(xm - 8, g, z1 + 1, xm + 7, g, z1 + 3, M_CONCRETE)
	# stair annexes at both ends, entered from the corridor through the front wall
	for ax in [x0 + 6, x1 - 17]:
		_stair_core(ax, z1 + 1, g, floors, false)
		for f in range(floors):
			var yf := g + f * FH
			fill_box(ax + 6, yf, z1 - 1, ax + 9, yf + 9, z1, 0)
		fill_box(ax + 6, yr, z1 - 1, ax + 9, yr + 2, z1, 0)
	# students and teachers
	for cx in centers:
		_add_puppet(float(cx + 8), g, float(z0 + 7), 0.0)
	_add_puppet(float(centers[1] + 6), g + FH, float(z0 + 7), 0.0)
	_add_puppet(float(centers[2] - 5), g + 2 * FH, float(z0 + 7), 0.0)


func _school_field() -> void:
	var g := GROUND_TOP
	var t := g - 1
	# running track (stadium shape) around a soccer field
	for z in range(78, 144):
		for x in range(18, 142):
			var dx := maxf(absf(float(x) - 80.0) - 28.0, 0.0)
			var dz := float(z) - 110.0
			var dist := sqrt(dx * dx + dz * dz)
			if dist <= 26.0 and dist >= 18.0:
				_set_raw(x, t, z, M_TRACK)
				if absf(dist - 22.0) < 0.6:
					_set_raw(x, t, z, M_WHITE)
	# field markings
	fill_box(52, t, 94, 108, t, 94, M_WHITE)
	fill_box(52, t, 126, 108, t, 126, M_WHITE)
	fill_box(52, t, 94, 52, t, 126, M_WHITE)
	fill_box(108, t, 94, 108, t, 126, M_WHITE)
	fill_box(80, t, 94, 80, t, 126, M_WHITE)
	for z in range(102, 119):
		for x in range(72, 89):
			var rr := sqrt(float((x - 80) * (x - 80) + (z - 110) * (z - 110)))
			if absf(rr - 7.0) < 0.7:
				_set_raw(x, t, z, M_WHITE)
	# goals
	for gx in [50, 109]:
		fill_box(gx, g, 104, gx, g + 9, 104, M_WHITE)
		fill_box(gx, g, 116, gx, g + 9, 116, M_WHITE)
		fill_box(gx, g + 9, 104, gx, g + 9, 116, M_WHITE)
	# basketball court
	fill_box(120, t, 54, 152, t, 84, M_BLUE)
	fill_box(120, t, 54, 152, t, 54, M_WHITE)
	fill_box(120, t, 84, 152, t, 84, M_WHITE)
	fill_box(120, t, 54, 120, t, 84, M_WHITE)
	fill_box(152, t, 54, 152, t, 84, M_WHITE)
	fill_box(136, t, 54, 136, t, 84, M_WHITE)
	fill_box(118, g, 68, 119, g + 20, 69, M_METAL)
	fill_box(120, g + 17, 65, 120, g + 23, 72, M_WHITE)
	fill_box(121, g + 17, 67, 123, g + 17, 70, M_ORANGE)
	fill_box(153, g, 68, 154, g + 20, 69, M_METAL)
	fill_box(152, g + 17, 65, 152, g + 23, 72, M_WHITE)
	fill_box(149, g + 17, 67, 151, g + 17, 70, M_ORANGE)
	_add_puppet(80.0, g, 110.0, 0.0)
	_add_puppet(66.0, g, 104.0, PI * 0.5)
	_add_puppet(96.0, g, 116.0, -PI * 0.5)
	_add_puppet(136.0, g, 68.0, 0.0)


func _school_yard() -> void:
	var g := GROUND_TOP
	# flag pole
	fill_box(78, g, 60, 82, g, 63, M_CONCRETE)
	fill_box(80, g, 61, 80, g + 44, 61, M_METAL)
	fill_box(81, g + 36, 61, 90, g + 43, 61, M_RED)
	# fence with a gate in the middle of the south side
	for x in range(4, 156, 8):
		if x < 68 or x > 92:
			fill_box(x, g, 155, x, g + 8, 155, M_METAL)
	fill_box(4, g + 6, 155, 67, g + 6, 155, M_METAL)
	fill_box(93, g + 6, 155, 155, g + 6, 155, M_METAL)
	for z in range(4, 155, 8):
		fill_box(4, g, z, 4, g + 8, z, M_METAL)
		fill_box(155, g, z, 155, g + 8, z, M_METAL)
	fill_box(4, g + 6, 4, 4, g + 6, 155, M_METAL)
	fill_box(155, g + 6, 4, 155, g + 6, 155, M_METAL)
	fill_box(66, g, 154, 68, g + 13, 156, M_BRICK)
	fill_box(92, g, 154, 94, g + 13, 156, M_BRICK)
	fill_box(66, g + 14, 154, 94, g + 15, 156, M_BLUE)
	for pos in [[10, 70], [10, 130], [150, 30], [150, 140], [20, 100], [140, 100], [60, 62], [100, 62]]:
		_build_tree(pos[0], pos[1], 18)
	_bench(40, 62)
	_bench(112, 62)
	_add_puppet(80.0, g, 140.0, PI)
	_add_puppet(72.0, g, 66.0, PI)


# ---------------------------------------------------------------------------
# Map 3: city
# ---------------------------------------------------------------------------

func _city_roads() -> void:
	var t := GROUND_TOP - 1
	for bnd in [3, 73, 143]:
		fill_box(bnd, t, 0, bnd + 13, t, SZ - 1, M_ASPHALT)
		fill_box(0, t, bnd, SX - 1, t, bnd + 13, M_ASPHALT)
	for bnd in [3, 73, 143]:
		var c: int = bnd + 6
		for s in range(0, SZ, 8):
			fill_box(c, t, s, c + 1, t, s + 3, M_WHITE)
			fill_box(s, t, c, s + 3, t, c + 1, M_WHITE)
	for bx in [17, 87]:
		for bz in [17, 87]:
			fill_box(bx, t, bz, bx + 55, t, bz + 55, M_TILE)
			fill_box(bx + 3, t, bz + 3, bx + 52, t, bz + 52, M_GRASS)


func _city_tower() -> void:
	_tower_building(27, 27, 36, 36, 5, M_CONCRETE, true)
	var g := GROUND_TOP
	_add_puppet(36.0, g, 52.0, PI)
	_add_puppet(54.0, g + FH, 40.0, 0.0)
	_add_puppet(36.0, g + 2 * FH, 52.0, PI)


func _city_mall() -> void:
	_tower_building(94, 24, 42, 42, 2, M_PLASTER, false)
	var g := GROUND_TOP
	_add_puppet(104.0, g, 54.0, PI)
	_add_puppet(124.0, g, 44.0, 0.0)
	_add_puppet(104.0, g + FH, 54.0, PI)


func _city_park() -> void:
	var g := GROUND_TOP
	var t := g - 1
	fill_box(42, t, 90, 46, t, 139, M_TILE)
	fill_box(20, t, 112, 69, t, 116, M_TILE)
	fill_cylinder(44, g, 114, 7, 2, M_CONCRETE)
	fill_cylinder(44, g + 1, 114, 5, 1, 0)
	fill_cylinder(44, g, 114, 5, 1, M_BLUE)
	fill_box(43, g + 2, 113, 45, g + 10, 115, M_CONCRETE)
	fill_sphere(44, g + 12, 114, 3, M_METAL)
	for pos in [[26, 98], [62, 98], [26, 130], [62, 130], [30, 114], [58, 114]]:
		_build_tree(pos[0], pos[1], 16)
	_bench(36, 104)
	_bench(50, 104)
	_bench(36, 124)
	_bench(50, 124)
	_add_puppet(40.0, g, 100.0, 0.0)
	_add_puppet(52.0, g, 126.0, PI)


func _small_house(x0: int, z0: int, w: int, d: int, h: int, wall: int) -> void:
	var b := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	var xm := x0 + (w >> 1)
	fill_box(x0, b - 1, z0, x1, b - 1, z1, M_WOOD)
	fill_box(x0, b, z0, x1, b + h - 1, z0 + 1, wall)
	fill_box(x0, b, z1 - 1, x1, b + h - 1, z1, wall)
	fill_box(x0, b, z0, x0 + 1, b + h - 1, z1, wall)
	fill_box(x1 - 1, b, z0, x1, b + h - 1, z1, wall)
	fill_box(x0 + 2, b + h - 1, z0 + 2, x1 - 2, b + h - 1, z1 - 2, M_PLASTER)
	fill_box(xm - 3, b, z1 - 1, xm + 2, b + 9, z1, 0)
	for wx in [x0 + 4, x1 - 9]:
		fill_box(wx, b + 4, z1 - 1, wx + 4, b + 8, z1, 0)
		fill_box(wx, b + 4, z1, wx + 4, b + 8, z1, M_GLASS)
		fill_box(wx, b + 4, z0, wx + 4, b + 8, z0 + 1, 0)
		fill_box(wx, b + 4, z0, wx + 4, b + 8, z0, M_GLASS)
	fill_box(xm - 3, b + 4, z0 + 5, xm + 2, b + 4, z0 + 8, M_DARKWOOD)
	fill_box(xm - 3, b, z0 + 5, xm - 3, b + 3, z0 + 5, M_DARKWOOD)
	fill_box(xm + 2, b, z0 + 8, xm + 2, b + 3, z0 + 8, M_DARKWOOD)
	_roof_gable(x0, x1, z0, z1, b + h)


func _city_houses() -> void:
	_small_house(92, 95, 24, 22, 13, M_BRICK)
	_small_house(118, 95, 22, 22, 13, M_PLASTER)
	var g := GROUND_TOP
	_add_puppet(104.0, g, 105.0, PI)
	_add_puppet(129.0, g, 105.0, PI)


func _city_props() -> void:
	_car(9, 100, false, M_RED)
	_car(9, 40, false, M_BLUE)
	_car(79, 60, false, M_YELLOW)
	_car(150, 80, false, M_METAL)
	_car(40, 9, true, M_PLASTER)
	_car(110, 79, true, M_RED)
	_car(125, 149, true, M_BLUE)
	_car(50, 149, true, M_YELLOW)
	for bx in [17, 87]:
		for bz in [17, 87]:
			_lamp(bx + 1, bz + 1)
			_lamp(bx + 53, bz + 53)
	var g := GROUND_TOP
	_add_puppet(20.0, g, 60.0, 0.0)
	_add_puppet(70.0, g, 25.0, PI * 0.5)
	_add_puppet(95.0, g, 80.0, 0.0)
	_add_puppet(140.0, g, 120.0, PI)


# ---------------------------------------------------------------------------
# Map 4: skyscraper
# ---------------------------------------------------------------------------

# ---- 超市 ----
func _market_shell() -> void:
	var g := GROUND_TOP
	fill_box(16, g - 1, 16, 207, g - 1, 150, M_TILE)
	fill_box(16, g - 1, 151, 207, g - 1, 187, M_ASPHALT)
	for w in [[16, 16, 207, 17], [16, 16, 17, 150], [206, 16, 207, 150], [16, 149, 207, 150]]:
		fill_box(w[0], g, w[1], w[2], g + 24, w[3], M_WHITE)
	# 大门和橱窗
	fill_box(96, g, 149, 127, g + 15, 150, 0)
	for x in [28, 60, 136, 168]:
		fill_box(x, g + 3, 149, x + 27, g + 15, 150, 0)
		fill_box(x, g + 3, 150, x + 27, g + 15, 150, M_GLASS)
	fill_box(84, g + 18, 151, 139, g + 23, 152, M_RED)
	for z in [48, 92]:
		for x in [64, 112, 160]:
			fill_box(x, g, z, x + 1, g + 24, z + 1, M_CONCRETE)
	for z in [48, 92]:
		fill_box(16, g + 25, z, 207, g + 26, z + 1, M_METAL)


func _market_shelves() -> void:
	var g := GROUND_TOP
	var goods := [M_RED, M_BLUE, M_YELLOW, M_ORANGE, M_C_GREEN]
	var n := 0
	for x in range(32, 180, 22):
		for z0 in [36, 70]:
			fill_box(x + 2, g, z0, x + 3, g + 9, z0 + 25, M_METAL)
			for y in [g, g + 4, g + 8]:
				fill_box(x, y, z0, x + 5, y, z0 + 25, M_WOOD)
				for z in range(z0 + 1, z0 + 24, 5):
					n += 1
					fill_box(x, y + 1, z, x + 1, y + 2, z + 2, goods[n % 5])
					fill_box(x + 4, y + 1, z, x + 5, y + 2, z + 2, goods[(n + 2) % 5])
	# 冷柜和果蔬台
	for x in range(26, 190, 30):
		fill_box(x, g, 20, x + 22, g + 2, 25, M_WHITE)
		fill_box(x, g + 3, 25, x + 22, g + 7, 25, M_GLASS)
	for z in range(36, 90, 18):
		fill_box(188, g, z, 199, g + 3, z + 9, M_DARKWOOD)
		fill_box(189, g + 4, z + 1, 198, g + 5, z + 8, goods[int(z / 18) % 5])


func _market_front() -> void:
	var g := GROUND_TOP
	for x in [34, 56, 78, 140, 162, 184]:
		fill_box(x, g, 118, x + 7, g + 4, 134, M_DARKWOOD)
		fill_box(x + 2, g + 5, 126, x + 5, g + 8, 128, M_METAL)
	for x in [30, 62, 150, 182]:
		_car(x, 170, false, [M_RED, M_BLUE, M_YELLOW, M_METAL][int(x / 32) % 4])
	for x in [20, 90, 134, 203]:
		_lamp(x, 156)
	for p in [[42, 60], [86, 80], [130, 50], [174, 100], [70, 136], [150, 136], [112, 110]]:
		_add_puppet(float(p[0]), g, float(p[1]), 0.0)


func _tower_map() -> void:
	var g := GROUND_TOP
	var t := g - 1
	fill_box(14, t, 14, 81, t, 81, M_TILE)
	fill_box(14, t, 14, 81, t, 15, M_CONCRETE)
	fill_box(14, t, 80, 81, t, 81, M_CONCRETE)
	fill_box(14, t, 14, 15, t, 81, M_CONCRETE)
	fill_box(80, t, 14, 81, t, 81, M_CONCRETE)
	_tower_building(28, 28, 40, 40, 9, M_CONCRETE, true)
	for pos in [[8, 8], [86, 8], [8, 86], [86, 86]]:
		_build_tree(pos[0], pos[1], 16)
	for pos in [[20, 74], [74, 74], [20, 20], [74, 20]]:
		_lamp(pos[0], pos[1])
	_bench(30, 76)
	_bench(60, 76)
	_car(26, 84, true, M_RED)
	# people on several floors
	for k in range(8):
		var yk := g + k * FH
		_add_puppet(33.0, yk, 40.0, PI * 0.5)
		if k % 2 == 0:
			_add_puppet(62.0, yk, 50.0, -PI * 0.5)
	_add_puppet(33.0, g + 9 * FH, 34.0, 0.0)
	_add_puppet(48.0, g, 76.0, PI)


# ---------------------------------------------------------------------------
# Material queries
# ---------------------------------------------------------------------------

func material_at(p: Vector3) -> int:
	return get_vox(int(floor(p.x / VOX)), int(floor(p.y / VOX)), int(floor(p.z / VOX)))


func family_of(m: int) -> int:
	if m <= 0 or m >= MAT_PROPS.size():
		return FAM_STONE
	return MAT_PROPS[m][1]


func resist_of(m: int) -> float:
	if m <= 0 or m >= MAT_PROPS.size():
		return 0.0
	return MAT_PROPS[m][0]


## Material family of the voxel below a standing position (for footsteps).
func surface_family_at(pos: Vector3) -> int:
	var m := get_vox(int(floor(pos.x / VOX)), int(floor((pos.y - 0.05) / VOX)), int(floor(pos.z / VOX)))
	return family_of(m)


# ---------------------------------------------------------------------------
# Particle effects (small pools of one-shot CPU emitters)
# ---------------------------------------------------------------------------

func _make_fx() -> void:
	for _i in range(6):
		var p := _make_emitter(0)
		add_child(p)
		_dust_pool.append(p)
	for _i in range(5):
		var s := _make_emitter(1)
		add_child(s)
		_spark_pool.append(s)
	for _i in range(3):
		var m := _make_emitter(2)
		add_child(m)
		_smoke_pool.append(m)


## kind 0 = dust puff, 1 = sparks, 2 = smoke
func _make_emitter(kind: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.local_coords = false
	p.direction = Vector3.UP
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	if kind == 1:
		p.amount = 10
		p.lifetime = 0.45
		p.explosiveness = 1.0
		p.spread = 55.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		p.gravity = Vector3(0.0, -14.0, 0.0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.015, 0.015, 0.07)
		bm.material = mat
		p.mesh = bm
		g.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
		g.set_color(1, Color(1.0, 0.4, 0.1, 0.0))
	elif kind == 2:
		p.amount = 14
		p.lifetime = 2.2
		p.explosiveness = 0.85
		p.spread = 60.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 2.0
		p.gravity = Vector3(0.0, 0.6, 0.0)
		p.damping_min = 0.8
		p.damping_max = 1.5
		p.scale_amount_min = 1.5
		p.scale_amount_max = 3.0
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.3
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = mat
		p.mesh = sm
		g.set_color(0, Color(1.0, 1.0, 1.0, 0.6))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	else:
		p.amount = 16
		p.lifetime = 0.9
		p.explosiveness = 0.95
		p.spread = 75.0
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 3.5
		p.gravity = Vector3(0.0, -1.0, 0.0)
		p.damping_min = 1.5
		p.damping_max = 3.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.5
		var dm := SphereMesh.new()
		dm.radius = 0.1
		dm.height = 0.2
		dm.radial_segments = 8
		dm.rings = 4
		dm.material = mat
		p.mesh = dm
		g.set_color(0, Color(1.0, 1.0, 1.0, 0.8))
		g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = g
	return p


func _emit(kind: int, pos: Vector3, color: Color, dir: Vector3) -> void:
	if fx_level <= 0:
		return
	var pool: Array = _dust_pool
	if kind == 1:
		pool = _spark_pool
	elif kind == 2:
		pool = _smoke_pool
	if pool.is_empty():
		return
	var i: int = _fx_next[kind]
	_fx_next[kind] = (i + 1) % pool.size()
	var p: CPUParticles3D = pool[i]
	p.global_position = pos
	p.color = color
	p.direction = dir
	p.restart()
	p.emitting = true


## Small effect for a bullet / tool hit: impact sound plus dust or sparks depending on the material.
func hit_fx(point: Vector3, normal: Vector3, m: int) -> void:
	if m <= 0 or m >= MAT_PROPS.size():
		return
	var fam: int = MAT_PROPS[m][1]
	var pc: Color = palette[m]
	if sfx != null:
		sfx.play3d(IMPACT_NAMES[fam], point, -8.0, 1.0, 8.0)
	if fam == FAM_METAL:
		_emit(1, point, Color(1.0, 0.9, 0.6, 1.0), normal)
	elif fam == FAM_GLASS:
		_emit(0, point, Color(0.8, 0.92, 1.0, 0.5), normal)
	else:
		_emit(0, point, Color(minf(pc.r * 1.2, 1.0), minf(pc.g * 1.2, 1.0), minf(pc.b * 1.2, 1.0), 0.55), normal)


# ---------------------------------------------------------------------------
# Shader materials
# ---------------------------------------------------------------------------

func _surface_tables() -> Array:
	var rough := PackedFloat32Array()
	var metal := PackedFloat32Array()
	rough.resize(32)
	metal.resize(32)
	for i in range(32):
		rough[i] = 0.8
		metal[i] = 0.0
	for i in range(SURF.size()):
		rough[i] = SURF[i][0]
		metal[i] = SURF[i][1]
	return [rough, metal]


func _make_shader_mat(body_mode: bool) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = VoxShader
	var tabs := _surface_tables()
	sm.set_shader_parameter("rough_tab", tabs[0])
	sm.set_shader_parameter("metal_tab", tabs[1])
	sm.set_shader_parameter("body_mode", body_mode)
	sm.set_shader_parameter("detail", material_detail)
	_shader_mats.append(sm)
	return sm


## 0 = flat PBR values only, 1 = + procedural patterns, 2 = + bump mapping
func set_material_detail(level: int) -> void:
	material_detail = clampi(level, 0, 2)
	for sm in _shader_mats:
		sm.set_shader_parameter("detail", material_detail)


# ---------------------------------------------------------------------------
# Tracers, noise, AI helpers
# ---------------------------------------------------------------------------

func spawn_tracer(from: Vector3, to: Vector3, color: Color, width: float = 0.012) -> void:
	var length := from.distance_to(to)
	if length < 0.6:
		return
	var key := color.to_html()
	var mat: StandardMaterial3D
	if tracer_mats.has(key):
		mat = tracer_mats[key]
	else:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		tracer_mats[key] = mat
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = (from + to) * 0.5
	var dir := (to - from).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	mi.look_at(to, up)
	get_tree().create_timer(0.07).timeout.connect(mi.queue_free)


func make_noise(pos: Vector3, radius: float) -> void:
	noise_pos = pos
	noise_radius = radius
	noise_time = Time.get_ticks_msec() / 1000.0


## Highest solid voxel surface (meters) below hint_y + 1.2 m at x/z, or -100 if there is none.
func ground_y(x: float, z: float, hint_y: float) -> float:
	var vx := int(floor(x / VOX))
	var vz := int(floor(z / VOX))
	var vy := int(floor((hint_y + 1.2) / VOX))
	var steps := int(3.0 / VOX)
	for k in range(steps):
		var yy := vy - k
		if yy < 0:
			break
		if get_vox(vx, yy, vz) != 0:
			return float(yy + 1) * VOX
	return -100.0


## Can an AI character stand at p (roughly at height hint_y)?
func walkable(p: Vector3, hint_y: float) -> bool:
	var gy := ground_y(p.x, p.z, hint_y)
	if gy < -50.0 or absf(gy - hint_y) > 1.0:
		return false
	if water_y > -50.0 and gy < water_y + 0.05:
		return false
	var vx := int(floor(p.x / VOX))
	var vz := int(floor(p.z / VOX))
	var vy0 := int(floor(gy / VOX))
	for k in range(int(1.8 / VOX)):
		if get_vox(vx, vy0 + k, vz) != 0:
			return false
	return true


func spawn_enemy(pos: Vector3, yaw: float) -> bool:
	var alive: Array = []
	for e in enemies:
		if is_instance_valid(e):
			alive.append(e)
	enemies = alive
	if enemies.size() >= max_enemies:
		return false
	var shirts := [Color(0.75, 0.15, 0.15), Color(0.2, 0.3, 0.55), Color(0.25, 0.4, 0.2), Color(0.45, 0.3, 0.15), Color(0.3, 0.3, 0.33)]
	var en := EnemyScript.new()
	add_child(en)
	en.build(self, player_ref, pos, yaw, shirts[rng.randi() % shirts.size()])
	enemies.append(en)
	return true


func enemy_died(e) -> void:
	kills += 1
	enemies.erase(e)


# ---------------------------------------------------------------------------
# Water, collapsed chunks that settle back into voxels
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if water_y > -50.0:
		_water_step()
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	_settle_check()


func _buoyancy_for_family(fam: int) -> float:
	match fam:
		FAM_WOOD:
			return 1.5
		FAM_LEAF:
			return 1.8
		FAM_GLASS:
			return 0.9
		FAM_METAL:
			return 0.6
		FAM_DIRT:
			return 0.4
	return 0.5


func _water_body(rb, buoy: float) -> void:
	var y: float = rb.global_position.y
	var wet: bool = rb.get_meta("wet", false)
	if y < water_y:
		if not wet:
			rb.set_meta("wet", true)
			rb.linear_damp = 2.5
			rb.angular_damp = 2.0
			var sp := Vector3(rb.global_position.x, water_y, rb.global_position.z)
			_emit(0, sp, Color(0.85, 0.93, 1.0, 0.6), Vector3.UP)
			if sfx != null and rb.linear_velocity.length() > 2.0:
				sfx.play3d("splash", sp, -6.0, 1.0, 12.0)
		var depth := water_y - y
		rb.apply_central_force(Vector3.UP * rb.mass * 14.0 * buoy * clampf(depth * 3.0 + 0.3, 0.0, 1.0))
	elif wet:
		rb.set_meta("wet", false)
		rb.linear_damp = 0.0
		rb.angular_damp = 0.0


func _water_step() -> void:
	for rb in debris_list:
		if is_instance_valid(rb):
			_water_body(rb, float(rb.get_meta("buoy", 0.5)))
	for rb in body_list:
		if is_instance_valid(rb):
			_water_body(rb, 0.55)
	for pu in puppets:
		if is_instance_valid(pu):
			pu.water_step(water_y, 14.0)


func _settle_check() -> void:
	for b in body_list.duplicate():
		if not is_instance_valid(b):
			body_list.erase(b)
			continue
		if b.get_meta("nosettle", false):
			continue
		var slow: bool = b.linear_velocity.length() < 0.25 and b.angular_velocity.length() < 0.35
		var cnt: int = b.get_meta("rest", 0)
		cnt = cnt + 1 if slow else 0
		b.set_meta("rest", cnt)
		if cnt >= 3:
			_settle_body(b)
			return


func _touching(dest_idx: PackedInt32Array, off: int) -> bool:
	var layer := SX * SZ
	for j in range(dest_idx.size()):
		var ni := dest_idx[j] - off
		if ni < layer:
			continue
		if vox[ni] != 0:
			return true
		if vox[ni - layer] != 0:
			return true
	return false


## A fallen chunk that has come to rest turns back into ordinary voxels, so it can be destroyed again.
func _settle_body(b) -> void:
	var vmap: Dictionary = b.get_meta("vmap")
	var c0: Vector3 = b.get_meta("c0")
	var lmin: Vector3 = b.get_meta("lmin")
	var lmax: Vector3 = b.get_meta("lmax")
	var xf: Transform3D = b.global_transform
	var inv := xf.affine_inverse()
	var wmin := Vector3(1e9, 1e9, 1e9)
	var wmax := Vector3(-1e9, -1e9, -1e9)
	for ex in [lmin.x, lmax.x]:
		for ey in [lmin.y, lmax.y]:
			for ez in [lmin.z, lmax.z]:
				var w := xf * Vector3(ex, ey, ez)
				wmin = wmin.min(w)
				wmax = wmax.max(w)

	# never turn into solid voxels around something that is standing next to / on the chunk
	var box := AABB(wmin, wmax - wmin).grow(0.9)
	if player_ref != null and is_instance_valid(player_ref):
		if box.has_point(player_ref.global_position + Vector3(0.0, 0.9, 0.0)):
			b.set_meta("rest", 0)
			return
	for e in enemies:
		if is_instance_valid(e) and box.has_point(e.global_position + Vector3(0.0, 0.9, 0.0)):
			b.set_meta("rest", 0)
			return

	var x0 := clampi(int(floor(wmin.x / VOX)), 0, SX - 1)
	var y0 := clampi(int(floor(wmin.y / VOX)), 1, SY - 1)
	var z0 := clampi(int(floor(wmin.z / VOX)), 0, SZ - 1)
	var x1 := clampi(int(floor(wmax.x / VOX)), 0, SX - 1)
	var y1 := clampi(int(floor(wmax.y / VOX)), 1, SY - 1)
	var z1 := clampi(int(floor(wmax.z / VOX)), 0, SZ - 1)
	var cells := (x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1)
	if cells > 450000:
		b.set_meta("nosettle", true)
		return

	var dest_idx := PackedInt32Array()
	var dest_mat := PackedByteArray()
	for y in range(y0, y1 + 1):
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var di := (y * SZ + z) * SX + x
				if vox[di] != 0:
					continue
				var w := Vector3((float(x) + 0.5) * VOX, (float(y) + 0.5) * VOX, (float(z) + 0.5) * VOX)
				var lp := inv * w + c0
				var ox := int(floor(lp.x / VOX))
				var oy := int(floor(lp.y / VOX))
				var oz := int(floor(lp.z / VOX))
				if ox < 0 or oy < 0 or oz < 0 or ox >= SX or oy >= SY or oz >= SZ:
					continue
				var oi := (oy * SZ + oz) * SX + ox
				if vmap.has(oi):
					dest_idx.append(di)
					dest_mat.append(vmap[oi])

	var layer := SX * SZ
	var shift := 0
	for k in range(0, 5):
		if _touching(dest_idx, k * layer):
			shift = k
			break
	var bmin := Vector3i(SX, SY, SZ)
	var bmax := Vector3i(0, 0, 0)
	var placed := 0
	for j in range(dest_idx.size()):
		var ni := dest_idx[j] - shift * layer
		if ni < 0 or vox[ni] != 0:
			continue
		var c := _decode(ni)
		if c.y < 1:
			continue
		_set_raw(c.x, c.y, c.z, dest_mat[j])
		placed += 1
		bmin = Vector3i(mini(bmin.x, c.x), mini(bmin.y, c.y), mini(bmin.z, c.z))
		bmax = Vector3i(maxi(bmax.x, c.x), maxi(bmax.y, c.y), maxi(bmax.z, c.z))
	if placed > 0:
		_mark_dirty_box(bmin.x - 1, bmin.y - 1, bmin.z - 1, bmax.x + 1, bmax.y + 1, bmax.z + 1)
		_async_pending = true
		var pos: Vector3 = b.global_position
		if sfx != null:
			sfx.play3d("break_stone", pos, -8.0, 0.75, 14.0)
		_emit(0, pos, Color(0.72, 0.7, 0.64, 0.7), Vector3.UP)
	body_list.erase(b)
	b.queue_free()


# ---------------------------------------------------------------------------
# Map 5: harbour (100 x 100 m, 0.4 m voxels)
# ---------------------------------------------------------------------------

func _container_mat(i: int) -> int:
	var opts := [M_C_RED, M_C_BLUE, M_C_GREEN, M_C_YELLOW]
	return opts[(i * 7 + 3) % 4]


func _port_base() -> void:
	var g := GROUND_TOP
	# open water in front of the quay
	fill_box(0, 6, 0, SX - 1, g - 1, 79, 0)
	fill_box(0, 5, 0, SX - 1, 5, 79, M_SAND)
	fill_box(0, 6, 80, SX - 1, g - 1, 81, M_CONCRETE)
	# land surface, roads and markings
	fill_box(0, g - 1, 82, SX - 1, g - 1, SZ - 1, M_CONCRETE)
	fill_box(0, g - 1, 176, SX - 1, g - 1, 185, M_ASPHALT)
	fill_box(110, g - 1, 82, 119, g - 1, 175, M_ASPHALT)
	fill_box(110, g - 1, 186, 119, g - 1, SZ - 1, M_ASPHALT)
	for s in range(0, SX, 10):
		fill_box(s, g - 1, 180, s + 4, g - 1, 181, M_WHITE)
	for s in range(86, SZ, 10):
		fill_box(114, g - 1, s, 115, g - 1, s + 4, M_WHITE)
	fill_box(0, g - 1, 82, SX - 1, g - 1, 83, M_YELLOW)
	# pier and slipway
	fill_box(180, 6, 20, 195, g - 1, 79, M_CONCRETE)
	for z in range(60, 80):
		var h := 6 + int(float(z - 60) * 4.0 / 20.0)
		fill_box(205, 6, z, 220, h, z, M_CONCRETE)
	# bollards along the quay
	for x in range(10, SX, 24):
		fill_cylinder(x, g, 84, 1, 2, M_METAL)
	# fence on the land sides (gap for the roads)
	for x in range(4, SX, 6):
		if x < 106 or x > 124:
			fill_box(x, g, SZ - 3, x, g + 5, SZ - 3, M_METAL)
	fill_box(4, g + 4, SZ - 3, 105, g + 4, SZ - 3, M_METAL)
	fill_box(125, g + 4, SZ - 3, SX - 5, g + 4, SZ - 3, M_METAL)
	for z in range(90, SZ, 6):
		fill_box(3, g, z, 3, g + 5, z, M_METAL)
		fill_box(SX - 4, g, z, SX - 4, g + 5, z, M_METAL)
	fill_box(3, g + 4, 90, 3, g + 4, SZ - 3, M_METAL)
	fill_box(SX - 4, g + 4, 90, SX - 4, g + 4, SZ - 3, M_METAL)
	for pos in [[30, 88], [80, 88], [150, 88], [200, 88], [30, 190], [80, 190], [150, 190], [200, 190]]:
		_lamp(pos[0], pos[1])
	_lighthouse(187, 24)
	_boat(30, 24)
	_boat(70, 14)
	_boat(150, 40)


func _lighthouse(x: int, z: int) -> void:
	var g := GROUND_TOP
	fill_cylinder(x, g, z, 5, 40, M_WHITE)
	fill_cylinder(x, g, z, 4, 40, 0)
	for k in range(4):
		fill_cylinder(x, g + 6 + k * 10, z, 5, 2, M_RED)
	fill_cylinder(x, g + 40, z, 6, 1, M_METAL)
	fill_cylinder(x, g + 41, z, 4, 6, M_GLASS)
	fill_cylinder(x, g + 41, z, 3, 6, 0)
	fill_cylinder(x, g + 47, z, 5, 1, M_METAL)
	fill_cylinder(x, g + 48, z, 3, 2, M_RED)
	fill_cylinder(x, g + 50, z, 1, 2, M_RED)
	fill_box(x + 5, g, z, x + 5, g + 6, z, 0)
	fill_box(x - 5, g, z - 1, x - 3, g + 6, z + 1, 0)


func _boat(x: int, z: int) -> void:
	for i in range(28):
		var hw := 5
		if i > 20:
			hw = maxi(1, 5 - (i - 20))
		fill_box(x + i, 6, z + 5 - hw, x + i, 8, z + 5 + hw, M_WOOD if i % 2 == 0 else M_DARKWOOD)
	fill_box(x + 6, 9, z + 3, x + 12, 13, z + 7, M_PLASTER)
	fill_box(x + 7, 9, z + 4, x + 11, 12, z + 6, 0)
	fill_box(x + 6, 14, z + 3, x + 12, 14, z + 7, M_ROOF)
	fill_box(x + 9, 15, z + 5, x + 9, 24, z + 5, M_METAL)


func _port_ship() -> void:
	var zc := 62
	for x in range(14, 140):
		var hw := 14
		if x >= 112:
			hw = maxi(1, int(14.0 * float(139 - x) / 27.0))
		fill_box(x, 6, zc - hw, x, 7, zc + hw, M_RED)
		fill_box(x, 8, zc - hw, x, 12, zc + hw, M_HULL)
		fill_box(x, 13, zc - hw, x, 13, zc + hw, M_METAL)
	# gangway from the quay
	var tops := [10, 11, 12, 13, 13]
	for i in range(5):
		fill_box(60, 6, 81 - i, 64, tops[i], 81 - i, M_METAL)
	# stern superstructure: hollow, 4 levels, stairs in a straight chain along x
	var sx0 := 16
	var sx1 := 40
	var sz0 := 50
	var sz1 := 74
	var yb := 14
	fill_box(sx0, yb, sz0, sx1, yb + 27, sz1, M_PLASTER)
	fill_box(sx0 + 1, yb, sz0 + 1, sx1 - 1, yb + 26, sz1 - 1, 0)
	for k in range(1, 4):
		fill_box(sx0 + 1, yb + 7 * k - 1, sz0 + 1, sx1 - 1, yb + 7 * k - 1, sz1 - 1, M_CONCRETE)
	for k in range(3):
		var xs := 18 + 7 * k
		var yk := yb + 7 * k
		for i in range(7):
			fill_box(xs + i, yk, 52, xs + i, yk + i, 55, M_CONCRETE)
		fill_box(xs, yk + 6, 52, xs + 6, yk + 6, 55, M_CONCRETE)
		# hole in the slab above the flight
		fill_box(xs, yk + 6, 52, xs + 5, yk + 6, 55, 0)
	fill_box(sx0, yb + 27, sz0, sx1, yb + 28, sz1, M_METAL)
	for k in range(4):
		var y0 := yb + 7 * k + 2
		for wz in range(52, 72, 6):
			fill_box(sx0, y0, wz, sx0, y0 + 2, wz + 3, M_GLASS)
			fill_box(sx1, y0, wz, sx1, y0 + 2, wz + 3, M_GLASS)
		for wx in range(18, 38, 6):
			fill_box(wx, y0, sz0, wx + 3, y0 + 2, sz0, M_GLASS)
			fill_box(wx, y0, sz1, wx + 3, y0 + 2, sz1, M_GLASS)
	fill_box(sx1, yb, 60, sx1, yb + 5, 63, 0)
	fill_cylinder(28, yb + 29, 62, 4, 12, M_RED)
	fill_cylinder(28, yb + 38, 62, 4, 2, M_YELLOW)
	fill_box(30, yb + 29, 62, 30, yb + 50, 62, M_METAL)
	fill_box(26, yb + 50, 62, 34, yb + 50, 62, M_METAL)
	# containers on deck (merged blocks, mixed colours)
	var n := 0
	for bay in [44, 75]:
		for col in range(4):
			for lvl in range(3):
				n += 1
				fill_box(bay, yb + lvl * 6, 50 + col * 6, bay + 29, yb + lvl * 6 + 5, 55 + col * 6, _container_mat(n))
	_add_puppet(42.0, yb, 62.0, PI * 0.5, true)
	_add_puppet(108.0, yb, 62.0, -PI * 0.5, true)


func _port_crane() -> void:
	var g := GROUND_TOP
	for lx in [84, 100]:
		for lz in [86, 100]:
			fill_box(lx, g, lz, lx + 2, g + 45, lz + 2, M_ORANGE)
	fill_box(84, g + 44, 86, 102, g + 46, 88, M_ORANGE)
	fill_box(84, g + 44, 100, 102, g + 46, 102, M_ORANGE)
	fill_box(84, g + 44, 86, 86, g + 46, 102, M_ORANGE)
	fill_box(100, g + 44, 86, 102, g + 46, 102, M_ORANGE)
	for bx in [88, 98]:
		fill_box(bx, g + 46, 30, bx + 1, g + 48, 102, M_ORANGE)
	fill_box(88, g + 44, 58, 99, g + 45, 62, M_METAL)
	fill_box(91, g + 35, 60, 91, g + 43, 60, M_METAL)
	fill_box(96, g + 35, 60, 96, g + 43, 60, M_METAL)
	fill_box(90, g + 33, 56, 97, g + 34, 65, M_METAL)
	fill_box(91, g + 27, 46, 96, g + 32, 75, M_C_RED)
	fill_box(86, g + 44, 98, 90, g + 50, 102, M_METAL)
	fill_box(87, g + 45, 99, 89, g + 49, 101, M_GLASS)
	_add_puppet(92.0, g, 108.0, 0.0, true)


func _port_warehouse(x0: int, z0: int, w: int, d: int, h: int, wall: int) -> void:
	var g := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	var xm := x0 + (w >> 1)
	fill_box(x0, g, z0, x1, g + h - 1, z0, wall)
	fill_box(x0, g, z1, x1, g + h - 1, z1, wall)
	fill_box(x0, g, z0, x0, g + h - 1, z1, wall)
	fill_box(x1, g, z0, x1, g + h - 1, z1, wall)
	fill_box(xm - 6, g, z1, xm + 5, g + 9, z1, 0)
	fill_box(x0, g, z0 + (d >> 1) - 2, x0, g + 6, z0 + (d >> 1) + 2, 0)
	var wx := x0 + 6
	while wx + 6 < x1 - 3:
		fill_box(wx, g + h - 4, z0, wx + 5, g + h - 3, z0, M_GLASS)
		fill_box(wx, g + h - 4, z1, wx + 5, g + h - 3, z1, M_GLASS)
		wx += 10
	_roof_gable(x0, x1, z0, z1, g + h)
	# stored goods
	for i in range(4):
		for j in range(3):
			var sx := x0 + 5 + i * 14
			var sz := z0 + 5 + j * 8
			_crate(sx, g, sz, 4, M_WOOD)
			_crate(sx, g + 4, sz, 4, M_DARKWOOD)
			if (i + j) % 2 == 0:
				_crate(sx + 5, g, sz, 4, M_DARKWOOD)
	for k in range(3):
		fill_cylinder(x1 - 6, g, z0 + 6 + k * 5, 1, 3, M_RED)


func _port_office(x0: int, z0: int, w: int, d: int) -> void:
	var g := GROUND_TOP
	var x1 := x0 + w - 1
	var z1 := z0 + d - 1
	var xm := x0 + (w >> 1)
	fill_box(x0, g, z0, x1, g + 8, z0, M_PLASTER)
	fill_box(x0, g, z1, x1, g + 8, z1, M_PLASTER)
	fill_box(x0, g, z0, x0, g + 8, z1, M_PLASTER)
	fill_box(x1, g, z0, x1, g + 8, z1, M_PLASTER)
	fill_box(x0, g + 9, z0, x1, g + 9, z1, M_CONCRETE)
	fill_box(xm - 2, g, z1, xm + 2, g + 6, z1, 0)
	var wx := x0 + 3
	while wx + 4 < x1 - 2:
		fill_box(wx, g + 3, z0, wx + 3, g + 5, z0, M_GLASS)
		fill_box(wx, g + 3, z1, wx + 3, g + 5, z1, M_GLASS)
		wx += 7
	fill_box(x0 + 3, g, z0 + 3, x0 + 9, g + 2, z0 + 4, M_DARKWOOD)
	fill_box(x1 - 9, g, z0 + 3, x1 - 3, g + 2, z0 + 4, M_DARKWOOD)
	fill_box(x0 + 4, g + 3, z0 + 3, x0 + 5, g + 3, z0 + 3, M_BLUE)
	fill_box(x1 - 6, g + 3, z0 + 3, x1 - 5, g + 3, z0 + 3, M_YELLOW)
	fill_box(x0, g + 10, z0, x1, g + 10, z0, M_METAL)
	fill_box(x0, g + 10, z1, x1, g + 10, z1, M_METAL)
	fill_box(x0, g + 10, z0, x0, g + 10, z1, M_METAL)
	fill_box(x1, g + 10, z0, x1, g + 10, z1, M_METAL)


func _truck(x: int, z: int, trailer: int) -> void:
	var g := GROUND_TOP
	fill_box(x, g + 1, z, x + 40, g + 1, z + 5, M_METAL)
	for wx in [x + 4, x + 16, x + 20, x + 32, x + 36]:
		fill_box(wx, g, z - 1, wx + 2, g + 2, z + 6, M_BEDROCK)
	fill_box(x, g + 2, z, x + 6, g + 7, z + 5, M_RED)
	fill_box(x + 6, g + 4, z + 1, x + 6, g + 6, z + 4, M_GLASS)
	fill_box(x + 9, g + 2, z, x + 38, g + 7, z + 5, trailer)


func _port_yard() -> void:
	var g := GROUND_TOP
	var n := 10
	for r in range(4):
		for c in range(3):
			var x0 := 10 + c * 34
			var z0 := 110 + r * 16
			n += 1
			var hgt := 1 + (n * 5) % 3
			for lvl in range(hgt):
				fill_box(x0, g + lvl * 6, z0, x0 + 29, g + lvl * 6 + 5, z0 + 5, _container_mat(n + lvl))
			if r == 1 and c == 0:
				# an open container you can walk into
				fill_box(x0 + 1, g, z0 + 1, x0 + 29, g + 4, z0 + 4, 0)
	_truck(20, 177, M_C_BLUE)
	_truck(160, 182, M_C_GREEN)
	for k in range(5):
		fill_cylinder(215 + (k % 2) * 4, g, 100 + k * 3, 1, 3, M_RED if k % 2 == 0 else M_BLUE)
	for pos in [[225, 120], [225, 142], [225, 164]]:
		fill_cylinder(pos[0], g, pos[1], 9, 22, M_METAL)
		fill_cylinder(pos[0], g + 22, pos[1], 9, 1, M_WHITE)
		fill_cylinder(pos[0], g + 23, pos[1], 3, 2, M_ORANGE)
	_add_puppet(60.0, g, 106.0, 0.0, false)
	_add_puppet(20.0, g, 170.0, PI, false)
	_add_puppet(46.0, g, 150.0, PI * 0.5, true)
	_add_puppet(80.0, g, 166.0, -PI * 0.5, true)
	_add_puppet(28.0, g, 126.0, 0.0, true)


func _port_buildings() -> void:
	var g := GROUND_TOP
	_port_warehouse(130, 120, 80, 40, 14, M_METAL)
	_port_warehouse(130, 195, 70, 36, 14, M_C_BLUE)
	_port_office(150, 96, 40, 20)
	_add_puppet(150.0, g, 140.0, PI, true)
	_add_puppet(176.0, g, 132.0, 0.0, true)
	_add_puppet(165.0, g, 106.0, 0.0, false)
	_add_puppet(160.0, g, 212.0, PI * 0.5, true)
