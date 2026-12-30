extends Node3D
## 体素破坏沙盒(手机版)- 类 Teardown 的小型破坏沙盒,Godot 4

const WorldScript = preload("res://voxel_world.gd")
const PlayerScript = preload("res://player.gd")
const TouchScript = preload("res://touch_controls.gd")
const SfxScript = preload("res://sfx.gd")
const Models = preload("res://weapon_models.gd")
const SETTINGS_PATH := "user://voxel_sandbox.cfg"
const MAP_NAMES := ["庭院", "地铁", "学校", "城市", "高楼", "港口", "超市", "飞机", "地下室", "军事基地", "大型商场", "白宫", "山巅基地", "跨年夜"]
const TOOL_COUNT := 15
const RAY_MASK := 97   # 世界(1) + 人偶部件(32) + 敌人(64)

var world
var player
var touch
var rng := RandomNumberGenerator.new()

var touch_mode := false
var ready_to_play := false
var quality := 1
var map_id := 0
var look_sens := 0.0045
var ai_enabled := true
var sun: DirectionalLight3D
var env: Environment
var ui_font: Font
var sfx
var volume := 0.8
var cutter_on := false
var c4_list: Array = []

var tools: Array = [
	{"name": "大锤", "short": "锤", "cooldown": 0.35, "auto": false, "recoil": 0.0},
	{"name": "霰弹枪", "short": "霰", "cooldown": 0.8, "auto": false, "recoil": 0.05},
	{"name": "管状炸弹(3秒引信)", "short": "管", "cooldown": 0.8, "auto": false, "recoil": 0.01},
	{"name": "火箭筒", "short": "箭", "cooldown": 1.2, "auto": false, "recoil": 0.045},
	{"name": "建造(混凝土方块)", "short": "建", "cooldown": 0.2, "auto": true, "recoil": 0.0},
	{"name": "突击步枪", "short": "步", "cooldown": 0.09, "auto": true, "recoil": 0.012},
	{"name": "狙击枪(可穿透墙)", "short": "狙", "cooldown": 1.4, "auto": false, "recoil": 0.08},
	{"name": "手雷(2秒引信)", "short": "雷", "cooldown": 0.9, "auto": false, "recoil": 0.01},
	{"name": "切割枪", "short": "割", "cooldown": 0.07, "auto": true, "recoil": 0.0},
	{"name": "敌人生成器", "short": "偶", "cooldown": 0.4, "auto": false, "recoil": 0.0},
	{"name": "手枪", "short": "手", "cooldown": 0.2, "auto": false, "recoil": 0.02},
	{"name": "冲锋枪", "short": "冲", "cooldown": 0.065, "auto": true, "recoil": 0.008},
	{"name": "榴弹发射器", "short": "榴", "cooldown": 0.9, "auto": false, "recoil": 0.04},
	{"name": "遥控炸药 C4(最多4个)", "short": "遥", "cooldown": 0.5, "auto": false, "recoil": 0.0},
	{"name": "轨道炮(穿透一切)", "short": "轨", "cooldown": 2.4, "auto": false, "recoil": 0.1},
]
var tool_index := 0
var extra := -1   # 背包里的新武器,-1 = 使用原工具栏
# 近战: range=距离; 枪: n=弹数 sp=散布 boom=爆炸
var extras: Array = [
	{"name": "武士刀", "model": 15, "melee": true, "range": 3.8, "r": 0.3, "dmg": 80.0, "cooldown": 0.25},
	{"name": "消防斧", "model": 16, "melee": true, "range": 3.2, "r": 0.7, "dmg": 90.0, "cooldown": 0.6},
	{"name": "长矛", "model": 17, "melee": true, "range": 5.5, "r": 0.25, "dmg": 70.0, "cooldown": 0.5},
	{"name": "棒球棍", "model": 18, "melee": true, "range": 3.0, "r": 0.4, "dmg": 45.0, "cooldown": 0.3},
	{"name": "雷神巨锤", "model": 19, "melee": true, "range": 4.0, "r": 1.6, "dmg": 150.0, "cooldown": 1.0},
	{"name": "加特林", "model": 5, "n": 1, "sp": 0.04, "r": 0.2, "dmg": 14.0, "cooldown": 0.05, "auto": true},
	{"name": "马格南", "model": 10, "n": 1, "sp": 0.005, "r": 0.5, "dmg": 75.0, "cooldown": 0.5},
	{"name": "双管霰弹枪", "model": 1, "n": 18, "sp": 0.11, "r": 0.3, "dmg": 12.0, "cooldown": 1.2},
	{"name": "精确射手步枪", "model": 6, "n": 1, "sp": 0.002, "r": 0.35, "dmg": 55.0, "cooldown": 0.3},
	{"name": "三连发步枪", "model": 5, "n": 3, "sp": 0.02, "r": 0.25, "dmg": 25.0, "cooldown": 0.35},
	{"name": "激光枪", "model": 14, "n": 1, "sp": 0.0, "r": 0.2, "dmg": 20.0, "cooldown": 0.08, "auto": true},
	{"name": "爆炸弩", "model": 12, "n": 1, "sp": 0.0, "r": 1.4, "dmg": 60.0, "cooldown": 0.9, "boom": true},
	{"name": "迷你火箭炮", "model": 3, "n": 1, "sp": 0.02, "r": 1.0, "dmg": 50.0, "cooldown": 0.25, "auto": true, "boom": true},
]
const NEW_WEAPONS := [
	{"name": "匕首", "model": 100, "melee": true, "range": 2.2, "r": 0.15, "dmg": 35.0, "cooldown": 0.18},
	{"name": "大砍刀", "model": 101, "melee": true, "range": 3.0, "r": 0.45, "dmg": 65.0, "cooldown": 0.4},
	{"name": "撬棍", "model": 102, "melee": true, "range": 3.1, "r": 0.5, "dmg": 50.0, "cooldown": 0.45},
	{"name": "平底锅", "model": 103, "melee": true, "range": 2.6, "r": 0.6, "dmg": 40.0, "cooldown": 0.4},
	{"name": "铁铲", "model": 104, "melee": true, "range": 3.6, "r": 0.8, "dmg": 55.0, "cooldown": 0.65},
	{"name": "十字镐", "model": 105, "melee": true, "range": 3.3, "r": 0.9, "dmg": 85.0, "cooldown": 0.75},
	{"name": "镰刀", "model": 106, "melee": true, "range": 4.2, "r": 0.35, "dmg": 75.0, "cooldown": 0.55},
	{"name": "狼牙棒", "model": 107, "melee": true, "range": 2.9, "r": 0.7, "dmg": 95.0, "cooldown": 0.8},
	{"name": "能量剑", "model": 108, "melee": true, "range": 4.5, "r": 0.4, "dmg": 110.0, "cooldown": 0.35},
	{"name": "巨型战斧", "model": 109, "melee": true, "range": 3.8, "r": 1.2, "dmg": 130.0, "cooldown": 1.1},
	{"name": "袖珍手枪", "model": 110, "range": 30.0, "n": 1, "sp": 0.02, "r": 0.15, "dmg": 18.0, "cooldown": 0.22, "auto": false},
	{"name": "沙漠之鹰", "model": 111, "range": 55.0, "n": 1, "sp": 0.012, "r": 0.45, "dmg": 60.0, "cooldown": 0.45, "auto": false},
	{"name": "左轮手枪", "model": 112, "range": 50.0, "n": 1, "sp": 0.008, "r": 0.35, "dmg": 50.0, "cooldown": 0.5, "auto": false},
	{"name": "连射手枪", "model": 113, "range": 35.0, "n": 1, "sp": 0.04, "r": 0.18, "dmg": 16.0, "cooldown": 0.07, "auto": true},
	{"name": "微型冲锋枪", "model": 114, "range": 40.0, "n": 1, "sp": 0.05, "r": 0.18, "dmg": 15.0, "cooldown": 0.055, "auto": true},
	{"name": "P90冲锋枪", "model": 115, "range": 60.0, "n": 1, "sp": 0.03, "r": 0.2, "dmg": 19.0, "cooldown": 0.07, "auto": true},
	{"name": "AK步枪", "model": 116, "range": 90.0, "n": 1, "sp": 0.02, "r": 0.35, "dmg": 34.0, "cooldown": 0.12, "auto": true},
	{"name": "卡宾枪", "model": 117, "range": 100.0, "n": 1, "sp": 0.013, "r": 0.28, "dmg": 27.0, "cooldown": 0.085, "auto": true},
	{"name": "无托步枪", "model": 118, "range": 95.0, "n": 1, "sp": 0.015, "r": 0.28, "dmg": 30.0, "cooldown": 0.1, "auto": true},
	{"name": "泵动霰弹枪", "model": 119, "range": 25.0, "n": 9, "sp": 0.07, "r": 0.3, "dmg": 14.0, "cooldown": 0.9, "auto": false},
	{"name": "自动霰弹枪", "model": 120, "range": 22.0, "n": 8, "sp": 0.09, "r": 0.25, "dmg": 9.0, "cooldown": 0.28, "auto": true},
	{"name": "短管喷子", "model": 121, "range": 12.0, "n": 12, "sp": 0.16, "r": 0.4, "dmg": 16.0, "cooldown": 0.7, "auto": false},
	{"name": "轻机枪", "model": 122, "range": 110.0, "n": 1, "sp": 0.03, "r": 0.3, "dmg": 28.0, "cooldown": 0.09, "auto": true},
	{"name": "重机枪", "model": 123, "range": 130.0, "n": 1, "sp": 0.035, "r": 0.5, "dmg": 42.0, "cooldown": 0.13, "auto": true},
	{"name": "栓动步枪", "model": 124, "range": 160.0, "n": 1, "sp": 0.001, "r": 0.45, "dmg": 90.0, "cooldown": 1.2, "auto": false},
	{"name": "反器材狙击枪", "model": 125, "range": 220.0, "n": 1, "sp": 0.0, "r": 0.9, "dmg": 180.0, "cooldown": 2.0, "auto": false},
	{"name": "连发射手步枪", "model": 126, "range": 140.0, "n": 1, "sp": 0.004, "r": 0.35, "dmg": 48.0, "cooldown": 0.25, "auto": false},
	{"name": "等离子步枪", "model": 127, "range": 70.0, "n": 1, "sp": 0.01, "r": 0.6, "dmg": 38.0, "cooldown": 0.18, "auto": true},
	{"name": "脉冲手炮", "model": 128, "range": 45.0, "n": 1, "sp": 0.0, "r": 1.0, "dmg": 70.0, "cooldown": 0.8, "auto": false},
	{"name": "四管速射枪", "model": 129, "range": 75.0, "n": 1, "sp": 0.045, "r": 0.22, "dmg": 13.0, "cooldown": 0.04, "auto": true},
]
var cooldown := 0.0
var bigmap
var vehicle
const Vehicle := preload("res://vehicle.gd")
var prev_fire := false
var block_fire := false
var spark_light: OmniLight3D

var help_label: Label
var tool_label: Label
var crosshair: ColorRect
var loading_layer: CanvasLayer
var loading_label: Label
var hp_back: ColorRect
var hp_fill: ColorRect
var hp_label: Label
var hurt_overlay: ColorRect
var dead_label: Label


func _ready() -> void:
	rng.randomize()
	touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")
	quality = 1 if touch_mode else 2
	_load_settings()
	_make_font()
	Engine.max_fps = 60

	_setup_environment()
	_setup_loading()

	sfx = SfxScript.new()
	add_child(sfx)
	sfx.set_master(volume)
	world = WorldScript.new()
	world.map_id = map_id
	world.sfx = sfx
	world.ai_enabled = ai_enabled
	add_child(world)
	_setup_surroundings()
	_apply_map_env()
	_apply_quality(quality)
	await world.build_all(_on_load_progress)

	loading_layer.queue_free()
	_make_indoor_lights()
	player = PlayerScript.new()
	add_child(player)
	player.position = world.spawn_pos
	player.spawn_pos = world.spawn_pos
	player.sfx = sfx
	player.world = world
	player.died.connect(_on_player_died)
	world.player_ref = player
	_setup_hud()
	if touch_mode:
		_setup_touch()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	extras.append_array(NEW_WEAPONS)
	_select_tool(0)
	var owner_ui = preload("res://owner.gd").new()
	owner_ui.main = self
	add_child(owner_ui)
	_start_ambience()
	ready_to_play = true


# ---------------------------------------------------------------------------
# 初始化
# ---------------------------------------------------------------------------

func _make_font() -> void:
	var path := "res://fonts/ui_font.otf"
	if ResourceLoader.exists(path):
		ui_font = load(path)
		var backup := SystemFont.new()
		backup.font_names = PackedStringArray(["Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback", "PingFang SC", "Microsoft YaHei", "sans-serif"])
		ui_font.fallbacks = [backup]
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback", "PingFang SC", "Microsoft YaHei", "sans-serif"])
		ui_font = sf


func _setup_loading() -> void:
	loading_layer = CanvasLayer.new()
	loading_layer.layer = 20
	add_child(loading_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	loading_layer.add_child(bg)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading_label = Label.new()
	loading_label.text = "正在生成地图…  0%"
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(loading_label, 32)
	loading_layer.add_child(loading_label)
	loading_label.set_anchors_preset(Control.PRESET_FULL_RECT)


func _on_load_progress(p: float) -> void:
	if loading_label != null and is_instance_valid(loading_label):
		loading_label.text = "正在生成地图(%s)…  %d%%" % [MAP_NAMES[map_id], int(p * 100.0)]


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.52, 0.86)
	sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.92)
	sky_mat.ground_horizon_color = Color(0.55, 0.6, 0.62)
	sky_mat.ground_bottom_color = Color(0.2, 0.22, 0.25)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.92)
	env.fog_density = 0.004
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.directional_shadow_blend_splits = true
	add_child(sun)


func _apply_map_env() -> void:
	env.ambient_light_energy = world.ambient
	env.fog_density = world.fog_density
	sun.light_energy = world.sun_energy


## 地图边界(隐形墙)、远处的地面、港口的海水
func _setup_surroundings() -> void:
	var vox: float = world.VOX
	var size_x: float = float(world.SX) * vox
	var size_z: float = float(world.SZ) * vox
	var wall_h := float(world.SY) * vox + 20.0
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	add_child(body)
	var defs := [
		[Vector3(-0.5, wall_h * 0.5, size_z * 0.5), Vector3(1.0, wall_h, size_z + 2.0)],
		[Vector3(size_x + 0.5, wall_h * 0.5, size_z * 0.5), Vector3(1.0, wall_h, size_z + 2.0)],
		[Vector3(size_x * 0.5, wall_h * 0.5, -0.5), Vector3(size_x + 2.0, wall_h, 1.0)],
		[Vector3(size_x * 0.5, wall_h * 0.5, size_z + 0.5), Vector3(size_x + 2.0, wall_h, 1.0)],
	]
	for def in defs:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = def[1]
		cs.shape = bs
		cs.position = def[0]
		body.add_child(cs)

	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1600.0, 1600.0)
	plane.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = world.outer_color
	plane.material_override = pmat
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	plane.position = Vector3(size_x * 0.5, -0.05, size_z * 0.5)
	bigmap = preload("res://big.gd").new()
	bigmap.main = self
	bigmap.bounds = body
	bigmap.plane = plane
	add_child.call_deferred(bigmap)

	if world.water_y > -50.0:
		var water := MeshInstance3D.new()
		var wm := PlaneMesh.new()
		wm.size = Vector2(1600.0, 1600.0)
		water.mesh = wm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.05, 0.32, 0.42, 0.7)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.roughness = 0.06
		wmat.metallic = 0.1
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		water.position = Vector3(size_x * 0.5, world.water_y, size_z * 0.5)


func _make_indoor_lights() -> void:
	for lp in world.indoor_lights:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.95, 0.85)
		l.light_energy = 1.8
		l.omni_range = 9.0
		l.shadow_enabled = false
		add_child(l)
		l.position = lp


## 0 = 低, 1 = 中, 2 = 高
func _apply_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	var vp := get_viewport()
	var method := RenderingServer.get_current_rendering_method()
	var advanced := method != "gl_compatibility"

	var res_scale := 1.0
	var msaa := Viewport.MSAA_DISABLED
	var shadows := false
	var splits := DirectionalLight3D.SHADOW_ORTHOGONAL
	var shadow_dist := 40.0
	var atlas := 2048
	var ao := false
	var glow := false
	var debris := 80
	var bodies := 20
	match quality:
		0:
			res_scale = 0.7
		1:
			res_scale = 0.85
			msaa = Viewport.MSAA_2X
			shadows = true
			splits = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			shadow_dist = 45.0
			atlas = 2048
			ao = true
			debris = 90
			bodies = 18
		2:
			res_scale = 1.0
			msaa = Viewport.MSAA_4X
			shadows = true
			splits = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			shadow_dist = 80.0
			atlas = 4096
			ao = true
			glow = true
			debris = 260
			bodies = 40

	vp.msaa_3d = msaa
	vp.scaling_3d_scale = res_scale
	if advanced and res_scale < 0.99:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR

	sun.shadow_enabled = shadows
	sun.directional_shadow_mode = splits
	sun.directional_shadow_max_distance = shadow_dist
	RenderingServer.directional_shadow_atlas_set_size(atlas, true)

	env.glow_enabled = glow
	env.adjustment_enabled = quality > 0

	world.set_ao(ao)
	world.set_material_detail(quality)
	world.max_debris = debris
	world.max_bodies = bodies
	world.fx_level = quality
	if touch != null:
		touch.quality = quality
	_save_settings()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		quality = clampi(int(cfg.get_value("game", "quality", quality)), 0, 2)
		look_sens = float(cfg.get_value("game", "look_sens", look_sens))
		volume = clampf(float(cfg.get_value("game", "volume", volume)), 0.0, 1.0)
		map_id = clampi(int(cfg.get_value("game", "map", map_id)), 0, MAP_NAMES.size() - 1)
		ai_enabled = bool(cfg.get_value("game", "ai", ai_enabled))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "quality", quality)
	cfg.set_value("game", "look_sens", look_sens)
	cfg.set_value("game", "volume", volume)
	cfg.set_value("game", "map", map_id)
	cfg.set_value("game", "ai", ai_enabled)
	cfg.save(SETTINGS_PATH)


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	hurt_overlay = ColorRect.new()
	hurt_overlay.color = Color(0.8, 0.05, 0.05, 0.0)
	hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hurt_overlay)

	crosshair = ColorRect.new()
	crosshair.size = Vector2(5.0, 5.0) if touch_mode else Vector2(4.0, 4.0)
	crosshair.color = Color(1.0, 1.0, 1.0, 0.85)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(crosshair)

	hp_back = ColorRect.new()
	hp_back.size = Vector2(220.0, 20.0)
	hp_back.color = Color(0.0, 0.0, 0.0, 0.5)
	hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hp_back)
	hp_fill = ColorRect.new()
	hp_fill.size = Vector2(216.0, 16.0)
	hp_fill.color = Color(0.25, 0.85, 0.3)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hp_fill)
	hp_label = Label.new()
	hp_label.text = "生命 100"
	_style_label(hp_label, 18)
	layer.add_child(hp_label)

	dead_label = Label.new()
	dead_label.text = "你被击倒了… 3 秒后重生"
	dead_label.visible = false
	_style_label(dead_label, 40)
	layer.add_child(dead_label)

	if not touch_mode:
		help_label = Label.new()
		help_label.position = Vector2(16.0, 12.0)
		help_label.text = "WASD 移动   Shift 冲刺   空格 跳跃\n1-9、0、Z X C V B 或滚轮:切换武器   左键:使用   G:引爆 C4\nR:重置地图   Esc:释放鼠标   F1-F6:切换地图\n当前地图:%s" % MAP_NAMES[map_id]
		_style_label(help_label, 18)
		layer.add_child(help_label)

		tool_label = Label.new()
		_style_label(tool_label, 26)
		layer.add_child(tool_label)


func _setup_touch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	touch = TouchScript.new()
	layer.add_child(touch)
	touch.font = ui_font
	touch.look_sens = look_sens
	touch.quality = quality
	touch.map_id = map_id
	touch.volume = volume
	touch.ai_enabled = ai_enabled
	var names: Array = []
	var shorts: Array = []
	for t in tools:
		names.append(t["name"])
		shorts.append(t["short"])
	touch.tool_names = names
	touch.tool_shorts = shorts
	touch.tool_selected.connect(_select_tool)
	touch.quality_selected.connect(_apply_quality)
	touch.map_selected.connect(_on_map_selected)
	touch.look_moved.connect(_on_look)
	touch.reset_requested.connect(_on_reset)
	touch.settings_changed.connect(_on_settings_changed)
	touch.button_pressed.connect(_on_ui_click)
	touch.detonate_pressed.connect(_detonate_c4)
	touch.ai_toggled.connect(_on_ai_toggled)


func _style_label(l: Label, font_size: int) -> void:
	l.add_theme_font_override("font", ui_font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)


func _on_look(rel: Vector2) -> void:
	if ready_to_play and not touch.panel_open and not player.dead:
		player.look(rel, touch.look_sens)


func _on_reset() -> void:
	get_tree().reload_current_scene()


func _on_map_selected(id: int) -> void:
	map_id = id
	_save_settings()
	get_tree().reload_current_scene()


func _on_ai_toggled() -> void:
	ai_enabled = touch.ai_enabled
	_save_settings()
	get_tree().reload_current_scene()


func _on_settings_changed() -> void:
	look_sens = touch.look_sens
	volume = touch.volume
	sfx.set_master(volume)
	_save_settings()


func _on_ui_click() -> void:
	sfx.play2d("ui_click", -5.0)


func _start_ambience() -> void:
	match map_id:
		1:
			sfx.start_loop("amb", "amb_subway", -10.0)
		3:
			sfx.start_loop("amb", "amb_city", -14.0)
		4:
			sfx.start_loop("amb", "amb_wind", -9.0)
		5:
			sfx.start_loop("amb", "amb_wind", -11.0)
		_:
			sfx.start_loop("amb", "amb_wind", -16.0)


func _on_player_died() -> void:
	dead_label.visible = true
	get_tree().create_timer(3.0).timeout.connect(_respawn)


func _respawn() -> void:
	if player == null or not is_instance_valid(player):
		return
	leave_vehicle()
	player.respawn(world.spawn_pos)
	dead_label.visible = false


func _select_tool(i: int) -> void:
	if player == null:
		return
	extra = -1
	var changed := tool_index != clampi(i, 0, TOOL_COUNT - 1)
	tool_index = clampi(i, 0, TOOL_COUNT - 1)
	if changed and ready_to_play:
		sfx.play2d("switch", -6.0)
	var t: Dictionary = tools[tool_index]
	if tool_label != null:
		tool_label.text = "%d  %s" % [tool_index + 1, t["name"]]
	if touch != null:
		touch.tool_index = tool_index
	player.set_weapon(tool_index)


# ---------------------------------------------------------------------------
# 每帧
# ---------------------------------------------------------------------------

func _c4_alive() -> int:
	var alive: Array = []
	for c in c4_list:
		if is_instance_valid(c):
			alive.append(c)
	c4_list = alive
	return c4_list.size()


func _process(_delta: float) -> void:
	if not ready_to_play:
		return
	var vs := get_viewport().get_visible_rect().size
	crosshair.position = vs * 0.5 - crosshair.size * 0.5
	if tool_label != null:
		tool_label.position = Vector2(vs.x * 0.5 - tool_label.size.x * 0.5, vs.y - 60.0)

	# 生命条、受伤红屏、倒下提示
	var hp_y := 16.0 if touch_mode else vs.y - 50.0
	hp_back.position = Vector2(16.0, hp_y)
	hp_fill.position = Vector2(18.0, hp_y + 2.0)
	var ratio := clampf(player.health / 100.0, 0.0, 1.0)
	hp_fill.size.x = 216.0 * ratio
	hp_fill.color = Color(0.9, 0.25, 0.2) if ratio < 0.3 else Color(0.25, 0.85, 0.3)
	hp_label.text = "生命 %d" % int(ceil(player.health))
	hp_label.position = Vector2(244.0, hp_y - 5.0)
	hurt_overlay.size = vs
	var a: float = player.hurt_flash * 0.5
	if ratio < 0.3 and not player.dead:
		a += 0.12
	if player.dead:
		a = 0.45
	hurt_overlay.color.a = a
	dead_label.position = vs * 0.5 - dead_label.size * 0.5
	if touch != null:
		touch.detonate_visible = _c4_alive() > 0


func _unhandled_input(event: InputEvent) -> void:
	if touch_mode or not ready_to_play:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.physical_keycode:
				KEY_1: _select_tool(0)
				KEY_2: _select_tool(1)
				KEY_3: _select_tool(2)
				KEY_4: _select_tool(3)
				KEY_5: _select_tool(4)
				KEY_6: _select_tool(5)
				KEY_7: _select_tool(6)
				KEY_8: _select_tool(7)
				KEY_9: _select_tool(8)
				KEY_0: _select_tool(9)
				KEY_Z: _select_tool(10)
				KEY_X: _select_tool(11)
				KEY_C: _select_tool(12)
				KEY_V: _select_tool(13)
				KEY_B: _select_tool(14)
				KEY_G: _detonate_c4()
				KEY_R: get_tree().reload_current_scene()
				KEY_F1: _on_map_selected(0)
				KEY_F2: _on_map_selected(1)
				KEY_F3: _on_map_selected(2)
				KEY_F4: _on_map_selected(3)
				KEY_F5: _on_map_selected(4)
				KEY_F6: _on_map_selected(5)
				KEY_F7: _on_map_selected(6)
				KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				block_fire = true
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_select_tool((tool_index + TOOL_COUNT - 1) % TOOL_COUNT)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_select_tool((tool_index + 1) % TOOL_COUNT)


func _physics_process(delta: float) -> void:
	if not ready_to_play:
		return
	cooldown = maxf(cooldown - delta, 0.0)

	var firing := false
	if touch_mode:
		var blocked: bool = touch.panel_open
		player.touch_move = Vector2.ZERO if blocked else touch.move_vec
		player.touch_sprint = touch.sprint and not blocked
		player.touch_jump = touch.jump_held and not blocked
		firing = touch.fire_held and not blocked
	else:
		var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if not lmb:
			block_fire = false
		firing = lmb and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not block_fire
	if player.dead:
		firing = false

	# 切割枪:按住时持续嗡鸣
	if firing and player.custom:
		if cooldown <= 0.0:
			var from: Vector3 = player.camera.global_position
			var h := _ray_dir(from, -player.camera.global_transform.basis.z, 150.0)
			if not h.is_empty():
				world.explode(h["position"], player.custom_radius, false)
				for e in world.enemies.duplicate():
					if is_instance_valid(e):
						e.blast(h["position"], player.custom_radius)
			cooldown = 0.25
		firing = false
	var want_cutter := firing and extra < 0 and tool_index == 8
	if want_cutter != cutter_on:
		cutter_on = want_cutter
		if cutter_on:
			sfx.start_loop("cutter", "cutter_loop", -8.0)
		else:
			sfx.stop_loop("cutter")

	var t: Dictionary = extras[extra] if extra >= 0 else tools[tool_index]
	var trigger: bool = firing and (t.get("auto", false) or not prev_fire)
	prev_fire = firing
	if vehicle != null:
		if firing:
			vehicle.fire()
	elif trigger and cooldown <= 0.0:
		cooldown = t["cooldown"]
		if extra >= 0:
			_use_extra(t)
		else:
			_use_tool(tool_index)


# ---------------------------------------------------------------------------
# 射线 / 弹道
# ---------------------------------------------------------------------------

func _select_extra(i: int) -> void:
	extra = i
	player.set_weapon(extras[i]["model"])
	sfx.play2d("switch", -6.0)
	if tool_label != null:
		tool_label.text = extras[i]["name"]


func _use_extra(w: Dictionary) -> void:
	var cam: Camera3D = player.camera
	var origin := cam.global_position
	var cb := cam.global_transform.basis
	var fwd := -cb.z
	player.kick(0.0 if w.has("melee") else 0.015)
	if w.has("melee"):
		world.make_noise(origin, 12.0)
		var hit := _ray_dir(origin, fwd, w["range"])
		if hit.is_empty():
			sfx.play2d("swing", -6.0)
		else:
			sfx.play2d("sledge", -2.0)
			_hit(hit, fwd, w["r"], 14.0, true, w["dmg"])
		return
	world.make_noise(origin, 55.0)
	sfx.play2d("rocket" if w.has("boom") else "rifle", -3.0)
	player.flash()
	var muzzle := origin + fwd * 0.9 + cb.x * 0.2 - cb.y * 0.12
	for _n in range(w["n"]):
		var s: float = w["sp"]
		var dir := (fwd + cb.x * rng.randf_range(-s, s) + cb.y * rng.randf_range(-s, s)).normalized()
		if w.has("boom"):
			var h := _ray_dir(origin, dir, 150.0)
			if not h.is_empty():
				world.spawn_tracer(muzzle, h["position"], Color(1.0, 0.6, 0.2), 0.03)
				world.explode(h["position"], w["r"], false)
				for e in world.enemies.duplicate():
					if is_instance_valid(e):
						e.blast(h["position"], w["r"])
		else:
			_ballistic(origin, dir, 0.4, w["r"], w["dmg"], Color(1.0, 0.85, 0.5), false, 0.008, muzzle, w.get("range", 150.0))
	world.flush()


func drive(i: int) -> void:
	leave_vehicle()
	var fwd: Vector3 = -player.global_transform.basis.z
	var v = Vehicle.new()
	v.setup(self, i)
	add_child(v)
	v.global_position = player.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 4.0 + Vector3(0, 1.0, 0)
	v.rotation.y = player.rotation.y
	vehicle = v
	player.set_physics_process(false)
	if player.weapon != null:
		player.weapon.visible = false
	v.cam.make_current()


## 改装后原地重建当前载具
func respawn_vehicle() -> void:
	if vehicle == null:
		return
	var old = vehicle
	var v = Vehicle.new()
	v.setup(self, old.index)
	add_child(v)
	v.global_transform = old.global_transform
	v.global_position.y += 0.2
	vehicle = v
	old.queue_free()
	v.cam.make_current()


func leave_vehicle() -> void:
	if vehicle == null:
		return
	var side: Vector3 = vehicle.global_transform.basis.x * (vehicle.t["size"].x * 0.5 + 1.0)
	player.global_position = vehicle.global_position + side + Vector3(0, 1.0, 0)
	vehicle.queue_free()
	vehicle = null
	player.set_physics_process(true)
	if player.weapon != null:
		player.weapon.visible = true
	player.camera.make_current()


func _ray_dir(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_dist)
	q.collision_mask = RAY_MASK
	return get_world_3d().direct_space_state.intersect_ray(q)


## 近战 / 范围工具命中:人偶和敌人受冲击,体素被打掉。返回命中的材质编号(人偶/敌人为 0)
func _hit(hit: Dictionary, dir: Vector3, radius: float, power: float, flush_now: bool, dmg: float = 0.0) -> int:
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var col = hit.get("collider")
	if col != null and col.has_meta("enemy"):
		col.take_damage(dmg if dmg > 0.0 else power * 2.0, p, dir, 1.0)
		if radius >= 0.8:
			world.explode(p, radius, flush_now)
		return 0
	if col != null and col.has_meta("puppet"):
		col.get_meta("puppet").hit(p, dir, power, col)
		if radius >= 0.8:
			world.explode(p, radius, flush_now)
		return 0
	var inside := p - n * 0.06
	var mid: int = world.material_at(inside)
	world.hit_fx(p, n, mid)
	world.explode(inside, radius, flush_now)
	if radius >= 0.8:
		var dist: float = player.global_position.distance_to(p)
		player.add_shake(clampf(radius * 2.0 / (dist + 1.0), 0.0, 1.5))
	return mid


## 子弹:沿射线前进,穿过每种材质会损失威力(木头/石膏/玻璃容易穿,混凝土/金属难穿),
## 也能穿过人偶和敌人。打到哪里,哪里留下弹孔 / 火花 / 灰尘,并画出弹道线。
func _ballistic(origin: Vector3, dir: Vector3, power: float, radius: float, dmg: float, color: Color, flush_now: bool, width: float = 0.012, tracer_from: Vector3 = Vector3.ZERO, max_dist: float = 150.0) -> void:
	var from := origin
	var end := origin + dir * max_dist
	var hits := 0
	while power > 0.0 and hits < 7:
		var left := maxf(max_dist - origin.distance_to(from), 0.0)
		var hit := _ray_dir(from, dir, left)
		if hit.is_empty():
			end = from + dir * left
			break
		hits += 1
		var p: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		end = p
		var col = hit.get("collider")
		if col != null and col.has_meta("enemy"):
			var zone := 1.0
			var rel: float = p.y - col.global_position.y
			if rel > 1.5:
				zone = 2.5
			elif rel < 0.7:
				zone = 0.7
			col.take_damage(dmg * clampf(power, 0.3, 1.0), p, dir, zone)
			power -= 0.3
			from = p + dir * 0.15
			continue
		if col != null and col.has_meta("puppet"):
			col.get_meta("puppet").hit(p, dir, dmg * 0.15, col)
			power -= 0.2
			from = p + dir * 0.1
			continue
		var inside := p - n * 0.06
		var mid: int = world.material_at(inside)
		world.hit_fx(p, n, mid)
		world.explode(inside, radius * (0.6 + 0.4 * clampf(power, 0.0, 1.0)), flush_now)
		power -= 0.18 + world.resist_of(mid) * 0.7
		from = p + dir * (world.VOX * 1.2 + 0.15)
	var start := tracer_from if tracer_from != Vector3.ZERO else origin + dir * 0.6
	world.spawn_tracer(start, end, color, width)


func _spark(pos: Vector3, energy: float, color: Color) -> void:
	if spark_light == null or not is_instance_valid(spark_light):
		spark_light = OmniLight3D.new()
		spark_light.omni_range = 3.0
		spark_light.shadow_enabled = false
		add_child(spark_light)
	spark_light.light_color = color
	spark_light.light_energy = energy
	spark_light.global_position = pos
	var tw := create_tween()
	tw.tween_property(spark_light, "light_energy", 0.0, 0.08)


# ---------------------------------------------------------------------------
# 武器
# ---------------------------------------------------------------------------

func _use_tool(i: int) -> void:
	var cam: Camera3D = player.camera
	var origin := cam.global_position
	var cb := cam.global_transform.basis
	var fwd := -cb.z
	var muzzle := origin + fwd * 0.9 + cb.x * 0.2 - cb.y * 0.12
	var tdef: Dictionary = tools[i]
	player.kick(tdef["recoil"])
	match i:
		0:
			world.make_noise(origin, 12.0)
			var hit := _ray_dir(origin, fwd, 3.5)
			if hit.is_empty():
				sfx.play2d("swing", -6.0)
			else:
				sfx.play2d("sledge", -2.0)
				_hit(hit, fwd, 0.5, 14.0, true, 50.0)
		1:
			sfx.play2d("shotgun", -1.0)
			world.make_noise(origin, 55.0)
			for _n in range(10):
				var dir := (fwd + cb.x * rng.randf_range(-0.07, 0.07) + cb.y * rng.randf_range(-0.07, 0.07)).normalized()
				_ballistic(origin, dir, 0.3, 0.3, 12.0, Color(1.0, 0.85, 0.5), false, 0.008, muzzle)
			world.flush()
			player.flash()
			player.add_shake(0.3)
		2:
			sfx.play2d("swing", -8.0)
			_throw_bomb(0, origin + fwd * 0.8, fwd * 13.0 + Vector3.UP * 2.0, 3.0, 2.2, true)
		3:
			sfx.play2d("rocket", 0.0)
			world.make_noise(origin, 80.0)
			var hit := _ray_dir(origin, fwd, 150.0)
			player.flash()
			world.spawn_tracer(muzzle, origin + fwd * (origin.distance_to(hit["position"]) if not hit.is_empty() else 150.0), Color(1.0, 0.7, 0.3), 0.03)
			if not hit.is_empty():
				var p: Vector3 = hit["position"]
				var dist: float = player.global_position.distance_to(p)
				_hit(hit, fwd, 1.8, 20.0, true)
				player.add_shake(clampf(4.0 / (dist + 1.0), 0.15, 1.5))
		4:
			var hit := _ray_dir(origin, fwd, 10.0)
			if not hit.is_empty():
				var col = hit.get("collider")
				if col != null and col is RigidBody3D:
					return
				if col != null and col.has_meta("enemy"):
					return
				var p: Vector3 = hit["position"]
				var n: Vector3 = hit["normal"]
				var c := p + n * 0.5
				var head: Vector3 = player.global_position + Vector3(0.0, 0.9, 0.0)
				if c.distance_to(head) > 1.4:
					world.place_block(c, 1 if world.VOX > 0.3 else 2, WorldScript.M_CONCRETE)
		5:
			sfx.play2d("rifle", -3.0)
			world.make_noise(origin, 45.0)
			player.flash()
			var spread := 0.012
			var dir := (fwd + cb.x * rng.randf_range(-spread, spread) + cb.y * rng.randf_range(-spread, spread)).normalized()
			_ballistic(origin, dir, 0.7, 0.13, 28.0, Color(1.0, 0.8, 0.35), false, 0.012, muzzle)
		6:
			sfx.play2d("sniper", 0.0)
			world.make_noise(origin, 75.0)
			player.flash()
			player.add_shake(0.25)
			_ballistic(origin, fwd, 1.6, 0.22, 120.0, Color(1.0, 0.9, 0.6), true, 0.02, muzzle)
		7:
			sfx.play2d("grenade_pin", -5.0)
			sfx.play2d("swing", -8.0)
			_throw_bomb(1, origin + fwd * 0.6, fwd * 15.0 + Vector3.UP * 3.0, 2.0, 1.5, false)
		8:
			world.make_noise(origin, 14.0)
			var hit := _ray_dir(origin, fwd, 7.0)
			player.flash()
			if not hit.is_empty():
				_hit(hit, fwd, 0.17, 0.4, false, 3.0)
				var p: Vector3 = hit["position"]
				_spark(p, 2.5, Color(0.4, 0.9, 1.0))
		9:
			var hit := _ray_dir(origin, fwd, 12.0)
			if not hit.is_empty():
				var col = hit.get("collider")
				if col != null and col is RigidBody3D:
					return
				if col != null and col.has_meta("enemy"):
					return
				var p: Vector3 = hit["position"]
				var n: Vector3 = hit["normal"]
				if n.y > 0.5 and p.distance_to(player.global_position) > 1.2:
					var yaw := atan2(fwd.x, fwd.z)
					var spawn_at := p + Vector3(0.0, 0.03, 0.0)
					if world.ai_enabled and world.spawn_enemy(spawn_at, yaw):
						pass
					else:
						world.spawn_puppet(spawn_at, yaw)
					sfx.play2d("place", -4.0)
		10:
			sfx.play2d("pistol", -2.0)
			world.make_noise(origin, 32.0)
			player.flash()
			var dir := (fwd + cb.x * rng.randf_range(-0.004, 0.004) + cb.y * rng.randf_range(-0.004, 0.004)).normalized()
			_ballistic(origin, dir, 0.5, 0.12, 34.0, Color(1.0, 0.85, 0.4), false, 0.01, muzzle)
		11:
			sfx.play2d("smg", -4.0)
			world.make_noise(origin, 40.0)
			player.flash()
			var sp := 0.03
			var dir := (fwd + cb.x * rng.randf_range(-sp, sp) + cb.y * rng.randf_range(-sp, sp)).normalized()
			_ballistic(origin, dir, 0.4, 0.1, 16.0, Color(1.0, 0.8, 0.4), false, 0.009, muzzle)
		12:
			sfx.play2d("launcher", -1.0)
			world.make_noise(origin, 70.0)
			player.flash()
			_launch_shell(origin + fwd * 0.9, fwd * 26.0)
		13:
			if _c4_alive() >= 4:
				_detonate_c4()
			else:
				sfx.play2d("swing", -8.0)
				var c4 := _make_projectile(3, origin + fwd * 0.7, fwd * 12.0 + Vector3.UP * 1.5)
				c4.contact_monitor = true
				c4.max_contacts_reported = 2
				c4.body_entered.connect(_c4_contact.bind(c4))
				c4_list.append(c4)
		14:
			sfx.play2d("railgun", 0.0)
			get_tree().create_timer(0.35).timeout.connect(_rail_fire.bind(origin, fwd, muzzle))


func _rail_fire(origin: Vector3, dir: Vector3, muzzle: Vector3) -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	world.make_noise(origin, 100.0)
	player.flash()
	player.add_shake(0.5)
	_ballistic(origin, dir, 3.5, 0.38, 220.0, Color(0.4, 0.9, 1.0), true, 0.05, muzzle)


# ---------------------------------------------------------------------------
# 投掷物 / 发射物(带模型)
# ---------------------------------------------------------------------------

## kind: 0 管状炸弹, 1 手雷, 2 榴弹, 3 C4
func _make_projectile(kind: int, pos: Vector3, vel: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 2
	rb.collision_mask = 1
	rb.mass = 1.0
	rb.continuous_cd = true
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.05 if kind == 3 else 0.3
	pmat.friction = 0.9 if kind == 3 else 0.6
	rb.physics_material_override = pmat
	rb.add_child(Models.projectile(kind))
	var cs := CollisionShape3D.new()
	if kind == 3:
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.14, 0.045, 0.09)
		cs.shape = bs
	else:
		var ss := SphereShape3D.new()
		ss.radius = 0.06 if kind == 0 else (0.05 if kind == 1 else 0.03)
		cs.shape = ss
	rb.add_child(cs)
	add_child(rb)
	rb.global_position = pos
	rb.linear_velocity = vel
	if kind == 2:
		rb.global_transform = Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP), pos)
		rb.angular_damp = 3.0
	else:
		rb.angular_velocity = Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0))
	return rb


func _throw_bomb(kind: int, pos: Vector3, vel: Vector3, fuse: float, radius: float, beeps: bool) -> void:
	var bomb := _make_projectile(kind, pos, vel)
	get_tree().create_timer(fuse).timeout.connect(_detonate.bind(bomb, radius))
	if beeps:
		for bt in [fuse - 1.5, fuse - 0.8, fuse - 0.4, fuse - 0.2, fuse - 0.1]:
			if bt > 0.0:
				get_tree().create_timer(bt).timeout.connect(_beep.bind(bomb))


func _launch_shell(pos: Vector3, vel: Vector3) -> void:
	var shell := _make_projectile(2, pos, vel)
	shell.contact_monitor = true
	shell.max_contacts_reported = 2
	shell.set_meta("t", Time.get_ticks_msec())
	shell.body_entered.connect(_shell_hit.bind(shell))
	get_tree().create_timer(4.0).timeout.connect(_detonate.bind(shell, 1.3))


func _shell_hit(_other: Node, shell) -> void:
	if not is_instance_valid(shell):
		return
	if Time.get_ticks_msec() - int(shell.get_meta("t", 0)) < 80:
		return
	_detonate(shell, 1.3)


func _c4_contact(_other: Node, c4) -> void:
	call_deferred("_stick_c4", c4)


func _stick_c4(c4) -> void:
	if not is_instance_valid(c4) or c4.get_meta("stuck", false):
		return
	c4.set_meta("stuck", true)
	c4.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	c4.freeze = true
	sfx.play3d("c4_beep", c4.global_position, -6.0, 1.0, 6.0)


func _detonate_c4() -> void:
	var charges := c4_list.duplicate()
	c4_list = []
	var delay := 0.0
	for c in charges:
		if is_instance_valid(c):
			get_tree().create_timer(delay).timeout.connect(_detonate.bind(c, 1.9))
			delay += 0.08


func _beep(bomb) -> void:
	if is_instance_valid(bomb):
		sfx.play3d("bomb_beep", bomb.global_position, -4.0, 1.0, 6.0)


func _detonate(bomb, radius: float) -> void:
	if not is_instance_valid(bomb):
		return
	var p: Vector3 = bomb.global_position
	bomb.queue_free()
	world.explode(p, radius)
	var dist: float = player.global_position.distance_to(p)
	player.add_shake(clampf(radius * 2.2 / (dist + 1.0), 0.15, 1.5))
