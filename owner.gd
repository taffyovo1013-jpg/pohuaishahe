extends CanvasLayer
## 指令框 / 脱离卡死 / 所有者面板 / 灾难
const KEY_CODE := "TaffyovoNB"
const LINK := "https://discord.gg/352yhwAeE"
var main
static var forever_night := false   # 换地图也保持
var day := []
var unlocked := false
var root: Control
var panel: PanelContainer
var box: VBoxContainer
var bar: HBoxContainer
var note: Label
var disaster := ""
var time_left := 0.0
var tick := 0.0
var fx: Node3D
var tint: ColorRect
var eggs: Array = []
var egg_wait := 1.0
var stars := 0
var seen_kills := 0
var calm := 0.0
var police := 0.0
const SECRETS := ["月球漫步", "闪电侠", "弹簧腿", "满血复活", "烟花大会", "彩虹世界", "大力出奇迹", "金钟罩", "小人国", "气球派对", "蹦迪时间", "小鸭跟班", "一飞冲天"]
var ducks: Array = []
var texts: Array = []
var text_tick := 0.5
var boosted := {}
var star_label: Label

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = SystemFont.new()
	th.default_font_size = 22
	root.theme = th
	add_child(root)
	tint = ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.color = Color.TRANSPARENT
	root.add_child(tint)
	bar = HBoxContainer.new()
	bar.position = Vector2(16, 60)
	root.add_child(bar)
	_btn(bar, "指令(Enter)", _open_cmd)
	_btn(bar, "所有者(F8)", _open_owner)
	_btn(bar, "脱离卡死(F9)", unstuck)
	_btn(bar, "背包", _open_bag)
	_btn(bar, "视距/地图", _open_view)
	_btn(bar, "载具", _open_cars)
	note = Label.new()
	note.position = Vector2(16, 110)
	root.add_child(note)
	star_label = Label.new()
	star_label.position = Vector2(16, 145)
	star_label.add_theme_color_override("font_color", Color.GOLD)
	root.add_child(star_label)
	fx = Node3D.new()
	main.add_child(fx)
	if forever_night:
		_set_night(true)

func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 46)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _process(delta: float) -> void:
	if main.touch != null:
		main.touch.ignore_rects = [bar.get_global_rect()]
		if main.world.lift != null:
			main.touch.ignore_rects.append(main.world.lift.touch_rect())
		if main.world.shelter != null:
			main.touch.ignore_rects.append_array(main.world.shelter.touch_rects())
		main.touch.blocked = panel != null
	if main.world.lift != null and main.player != null:
		main.world.lift.update_ui(main.player.global_position)
	_wanted(delta)
	_eggs(delta)
	if disaster != "":
		time_left -= delta
		tick -= delta
		if tick <= 0.0:
			_disaster_step()
		if time_left <= 0.0:
			_stop_disaster()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ENTER: _open_cmd()
			KEY_F8: _open_owner()
			KEY_F9: unstuck()

func close() -> void:
	if panel != null:
		panel.queue_free()
		panel = null

func _open(title: String) -> void:
	close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel = PanelContainer.new()
	root.add_child(panel)
	var vs := root.size
	panel.position = Vector2(vs.x * 0.2, 30)
	panel.size = Vector2(vs.x * 0.6, vs.y - 60)
	var sc := ScrollContainer.new()
	panel.add_child(sc)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	_btn(box, "关闭 " + title, close)

# ---- 指令框(与所有者功能互不相通) ----
func _open_cmd() -> void:
	_open("指令框")
	var le := LineEdit.new()
	le.placeholder_text = "输入指令后回车"
	le.text_submitted.connect(_run_cmd)
	box.add_child(le)
	le.grab_focus()

func _run_cmd(t: String) -> void:
	var s := t.strip_edges().to_lower().replace(" ", "")
	if s in ["披萨派对", "披薩派對", "pizzaparty"]:
		_party()
	elif s == "永夜":
		_set_night(true)
		note.text = "永夜降临(输入“取消永夜”恢复)"
	elif s == "取消永夜":
		_set_night(false)
		note.text = "已恢复白天"
	elif s == "2027":
		close()
		if main.map_id == 13:
			main.world.shelter.start_show()
		else:
			preload("res://newyear.gd").autostart = true
			main._on_map_selected.call_deferred(13)
		return
	elif s == "1013":
		close()
		main._on_map_selected.call_deferred(8)
		return
	elif s in SECRETS:
		_secret(SECRETS.find(s))
	else:
		note.text = "未知指令"
	close()

func _set_night(on: bool) -> void:
	forever_night = on
	var env: Environment = main.env
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	if on:
		if day.is_empty():
			day = [sky.sky_top_color, sky.sky_horizon_color, sky.ground_horizon_color, sky.ground_bottom_color,
				env.fog_light_color, env.ambient_light_energy, main.sun.light_color, main.sun.light_energy]
		sky.sky_top_color = Color(0.01, 0.015, 0.06)
		sky.sky_horizon_color = Color(0.09, 0.07, 0.18)
		sky.ground_horizon_color = Color(0.09, 0.07, 0.18)
		sky.ground_bottom_color = Color(0.01, 0.01, 0.03)
		env.fog_light_color = Color(0.08, 0.07, 0.16)
		env.ambient_light_energy = 1.0
		main.sun.light_color = Color(0.55, 0.65, 1.0)
		main.sun.light_energy = 0.3
	elif not day.is_empty():
		sky.sky_top_color = day[0]
		sky.sky_horizon_color = day[1]
		sky.ground_horizon_color = day[2]
		sky.ground_bottom_color = day[3]
		env.fog_light_color = day[4]
		env.ambient_light_energy = day[5]
		main.sun.light_color = day[6]
		main.sun.light_energy = day[7]
		day = []

func _party() -> void:
	main.world.party = true
	note.text = "披萨派对开始!敌人不会攻击"
	var p: Vector3 = main.player.global_position - main.player.global_transform.basis.z * 3.0
	var pizza := _mesh(CylinderMesh.new(), p + Vector3(0, 0.6, 0), Color(0.95, 0.75, 0.25))
	pizza.mesh.height = 0.12
	pizza.mesh.top_radius = 1.0
	pizza.mesh.bottom_radius = 1.0
	for i in 8:
		var s := _mesh(SphereMesh.new(), Vector3.ZERO, Color(0.8, 0.15, 0.1))
		s.reparent(pizza, false)
		s.scale = Vector3(0.25, 0.1, 0.25)
		s.position = Vector3(cos(i * TAU / 8.0), 0.12, sin(i * TAU / 8.0)) * Vector3(0.65, 1, 0.65)

func _mesh(m: Mesh, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	main.add_child(mi)
	mi.global_position = pos
	return mi

# ---- 隐藏彩蛋 ----
func _hide_eggs() -> void:
	if main.map_id == 8:
		note.text = "恭喜找到秘密地下室!"
		_plan_note()
		return
	var r := RandomNumberGenerator.new()
	r.seed = 7919 + main.map_id * 131
	var w = main.world
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var base: Vector3 = w.spawn_pos
	var id := 0
	for i in 300:
		if id >= 5:
			break
		var a := Vector3(r.randf_range(2.0, w.SX * w.VOX - 2.0), base.y + 2.0, r.randf_range(2.0, w.SZ * w.VOX - 2.0))
		var q := PhysicsRayQueryParameters3D.create(a, a + Vector3(0, -8, 0), 1)
		var h := space.intersect_ray(q)
		if h.is_empty() or h.position.y <= w.water_y:
			continue
		var m := SphereMesh.new()
		m.radius = 0.14
		m.height = 0.38
		var col := Color.from_hsv(id / 5.0, 0.7, 1.0)
		var egg := _mesh(m, h.position + Vector3(0, 0.2, 0), col)
		egg.set_meta("id", id)
		eggs.append(egg)
		id += 1

func _eggs(delta: float) -> void:
	if egg_wait > 0.0:
		egg_wait -= delta
		if egg_wait <= 0.0:
			_hide_eggs()
			_hide_texts()
		return
	_check_texts(delta)
	_follow_ducks(delta)
	for egg in eggs.duplicate():
		if egg.global_position.distance_to(main.player.global_position + Vector3(0, 0.5, 0)) < 1.3:
			eggs.erase(egg)
			_egg_effect(egg.get_meta("id"))
			egg.queue_free()

func _temp(prop: String, value, secs: float, obj = null) -> void:
	var o = obj if obj != null else main.player
	if boosted.has(prop):
		boosted[prop][0].kill()
	var old = boosted[prop][1] if boosted.has(prop) else o.get(prop)
	o.set(prop, value)
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func():
		o.set(prop, old)
		boosted.erase(prop))
	boosted[prop] = [tw, old]

func _egg_effect(id: int) -> void:
	var msg := ""
	match id:
		0:
			msg = "月球漫步!"
			_temp("grav_v", 35.0, 20.0)
		1:
			msg = "闪电脚!"
			_temp("speed_v", 48.0, 20.0)
		2:
			msg = "超级弹簧!"
			_temp("jump_v", 130.0, 20.0)
		3:
			msg = "烟花时间!"
			_fireworks()
		4:
			msg = "彩虹祝福!血量回满"
			main.player.health = 100.0
			_rainbow()
	note.text = "找到彩蛋 %d/5:%s" % [5 - eggs.size(), msg]

func _fireworks() -> void:
	for i in 24:
		var m := SphereMesh.new()
		m.radius = 0.2
		m.height = 0.4
		var from: Vector3 = main.player.global_position + Vector3(0, 1, 0)
		var s := _mesh(m, from, Color.from_hsv(randf(), 0.9, 1.0))
		var tw := s.create_tween()
		tw.tween_property(s, "global_position", from + Vector3(randf_range(-9, 9), randf_range(6, 16), randf_range(-9, 9)), 1.5)
		tw.tween_callback(s.queue_free)

func _rainbow() -> void:
	var tw := create_tween()
	for i in 12:
		tw.tween_property(tint, "color", Color.from_hsv(i / 12.0, 0.8, 1.0, 0.25), 0.25)
	tw.tween_property(tint, "color", Color.TRANSPARENT, 0.3)

# ---- 8 个秘密指令 ----
func _secret(i: int) -> void:
	match i:
		0: _temp("grav_v", 35.0, 30.0)
		1: _temp("speed_v", 48.0, 30.0)
		2: _temp("jump_v", 130.0, 30.0)
		3: main.player.health = 100.0
		4: _fireworks()
		5: _rainbow()
		6: _temp("dmg_scale", 2.0, 30.0, main.world)
		7: _temp("god", true, 20.0)
		8: _shrink()
		9: _balloons()
		10: _disco()
		11: _spawn_ducks()
		12: main.player.velocity.y = 30.0
	note.text = "秘密指令发动:" + SECRETS[i]

# 小人国:现有敌人外形缩小 30 秒(碰撞不变)
func _shrink() -> void:
	for e in main.world.enemies:
		if not is_instance_valid(e):
			continue
		for c in e.get_children():
			if c is Node3D and not c is CollisionShape3D and not c.has_meta("small"):
				c.set_meta("small", true)
				var old: Vector3 = c.scale
				c.scale = old * 0.4
				var tw: Tween = c.create_tween()
				tw.tween_interval(30.0)
				tw.tween_callback(func():
					c.scale = old
					c.remove_meta("small"))

func _balloons() -> void:
	for i in 30:
		var m := SphereMesh.new()
		m.radius = 0.3
		m.height = 0.75
		var from: Vector3 = main.player.global_position + Vector3(randf_range(-8, 8), randf_range(0, 2), randf_range(-8, 8))
		var b := _mesh(m, from, Color.from_hsv(randf(), 0.8, 1.0))
		var tw := b.create_tween()
		tw.tween_property(b, "global_position", from + Vector3(0, randf_range(10, 18), 0), randf_range(4.0, 8.0))
		tw.tween_callback(b.queue_free)

func _disco() -> void:
	var tw := create_tween()
	for i in 40:
		tw.tween_property(tint, "color", Color.from_hsv(randf(), 1.0, 1.0, 0.3), 0.15)
		if i % 8 == 0:
			tw.tween_callback(_fireworks)
	tw.tween_property(tint, "color", Color.TRANSPARENT, 0.3)

func _spawn_ducks() -> void:
	for d in ducks:
		d.queue_free()
	ducks.clear()
	for i in 6:
		var body := SphereMesh.new()
		body.radius = 0.2
		body.height = 0.3
		var d := _mesh(body, main.player.global_position, Color(1.0, 0.85, 0.1))
		var head := SphereMesh.new()
		head.radius = 0.11
		head.height = 0.22
		var h := _mesh(head, Vector3.ZERO, Color(1.0, 0.85, 0.1))
		h.reparent(d, false)
		h.position = Vector3(0, 0.2, -0.14)
		var beak := BoxMesh.new()
		beak.size = Vector3(0.09, 0.04, 0.1)
		var k := _mesh(beak, Vector3.ZERO, Color(1.0, 0.45, 0.0))
		k.reparent(d, false)
		k.position = Vector3(0, 0.19, -0.27)
		ducks.append(d)

# 小鸭排队跟在玩家后面
func _follow_ducks(delta: float) -> void:
	var lead: Vector3 = main.player.global_position + Vector3(0, 0.2, 0)
	for d in ducks:
		var to: Vector3 = lead - d.global_position
		if to.length() > 0.7:
			d.global_position += to * minf(delta * 5.0, 1.0)
			if Vector2(to.x, to.z).length() > 0.1:
				d.rotation.y = atan2(-to.x, -to.z)
		lead = d.global_position

# 把指令写在墙上(找不到墙就写在地上),每张地图位置固定
func _hide_texts() -> void:
	if main.map_id == 8:
		return
	var r := RandomNumberGenerator.new()
	r.seed = 4243 + main.map_id * 977
	var w = main.world
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	for i in 3000:
		if texts.size() >= SECRETS.size():
			break
		var a := Vector3(r.randf_range(2.0, w.SX * w.VOX - 2.0), w.spawn_pos.y + 2.0, r.randf_range(2.0, w.SZ * w.VOX - 2.0))
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3(0, -8, 0), 1))
		if down.is_empty() or down.position.y <= w.water_y:
			continue
		var from: Vector3 = down.position + Vector3(0, r.randf_range(0.5, 1.8), 0)
		var dir := Vector3.RIGHT.rotated(Vector3.UP, r.randi_range(0, 3) * PI / 2.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 12.0, 1))
		var on_wall: bool = not hit.is_empty() and absf(hit.normal.y) < 0.3
		if not on_wall and i < 2000:
			continue
		var pos: Vector3 = hit.position if on_wall else down.position
		var n: Vector3 = hit.normal if on_wall else Vector3.UP
		if texts.any(func(t): return t.global_position.distance_to(pos) < 4.0):
			continue
		var l := Label3D.new()
		l.text = SECRETS[texts.size()]
		l.font = root.theme.default_font
		l.font_size = 48
		l.pixel_size = 0.003
		l.modulate = Color(1, 1, 1, 0.45)
		l.outline_modulate = Color(0, 0, 0, 0.45)
		l.set_meta("n", n)
		main.add_child(l)
		l.global_position = pos + n * 0.03
		if on_wall:
			l.rotation.y = atan2(n.x, n.z)
		else:
			l.rotation.x = -PI / 2.0
		texts.append(l)

	if main.map_id == 7:
		_password_clue()

# 客机机头地板上的地下室密码
func _password_clue() -> void:
	var w = main.world
	var l := Label3D.new()
	l.text = "密码 1013"
	l.font = root.theme.default_font
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = Color(0.1, 0.1, 0.1, 0.85)
	l.outline_size = 0
	l.set_meta("n", Vector3.UP)
	main.add_child(l)
	l.global_position = Vector3(158.0, w.GROUND_TOP + 14.0, 90.5) * w.VOX + Vector3(0, 0.02, 0)
	l.rotation = Vector3(-PI / 2.0, -PI / 2.0, 0)
	texts.append(l)

# 地下室字条:未来计划
func _plan_note() -> void:
	var w = main.world
	var l := Label3D.new()
	l.text = "未来计划\n做一个 10000×10000 的地图\n增加载具:飞机、船\n做多人游戏"
	l.font = root.theme.default_font
	l.font_size = 64
	l.pixel_size = 0.005
	l.modulate = Color(0.1, 0.08, 0.05)
	l.outline_size = 0
	l.set_meta("n", Vector3.BACK)
	main.add_child(l)
	l.global_position = Vector3(64.5, 16.0, 79.0) * w.VOX + Vector3(0, 0, 0.02)
	texts.append(l)

# 背后的方块被拆掉,字也一起消失
func _check_texts(delta: float) -> void:
	text_tick -= delta
	if text_tick > 0.0:
		return
	text_tick = 0.5
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	for l in texts.duplicate():
		var n: Vector3 = l.get_meta("n")
		var q := PhysicsRayQueryParameters3D.create(l.global_position + n * 0.05, l.global_position - n * 0.15, 1)
		if space.intersect_ray(q).is_empty():
			texts.erase(l)
			l.queue_free()

# ---- 通缉 ----
func _wanted(delta: float) -> void:
	var w = main.world
	calm += delta
	if w.kills > seen_kills:
		stars = mini(5, stars + w.kills - seen_kills)
		seen_kills = w.kills
		calm = 0.0
	if stars > 0 and (main.player.dead or w.party):
		stars = 0
	elif stars > 0 and calm > 25.0:
		stars -= 1
		calm = 0.0
	star_label.text = "通缉 " + "★".repeat(stars) + "☆".repeat(5 - stars) if stars > 0 else ""
	police -= delta
	if stars == 0 or police > 0.0 or w.party or not w.ai_enabled:
		return
	police = 9.0 - stars
	var p: Vector3 = main.player.global_position
	var a := randf() * TAU
	var at := p + Vector3(cos(a) * 18.0, 0.5, sin(a) * 18.0)
	if w.walkable(at, p.y) and w.spawn_enemy(at, 0.0):
		var e = w.enemies.back()
		e.state = 2
		e.target = p
		e.damage = 6.0 + stars * 2.0

# ---- 背包 ----
func _open_bag() -> void:
	_open("背包")
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for i in main.tools.size():
		_btn(grid, main.tools[i]["short"] + " 原装", func():
			main._select_tool(i)
			close())
	for i in main.extras.size():
		_btn(grid, main.extras[i]["name"], func():
			main._select_extra(i)
			close())

# ---- 视距 / 大地图 ----
func _open_view() -> void:
	_open("视距/地图")
	var b = main.bigmap
	var l := Label.new()
	l.text = "视距: %d 米" % b.view
	var s := HSlider.new()
	s.min_value = 100
	s.max_value = 1500
	s.step = 50
	s.value = b.view
	s.custom_minimum_size = Vector2(0, 46)
	s.value_changed.connect(func(v: float):
		b.set_view(v)
		l.text = "视距: %d 米" % v)
	box.add_child(l)
	box.add_child(s)
	_btn(box, "进入山巅基地地图", func():
		close()
		main._on_map_selected.call_deferred(12))
	_btn(box, "进入白宫地图", func():
		close()
		main._on_map_selected.call_deferred(11))
	_btn(box, "进入军事基地地图", func():
		close()
		main._on_map_selected.call_deferred(9))
	_btn(box, "进入大型商场地图", func():
		close()
		main._on_map_selected.call_deferred(10))
	var c := CheckButton.new()
	c.text = "1000×1000 城市地图"
	c.button_pressed = b.big
	c.toggled.connect(b.toggle_big)
	box.add_child(c)

# ---- 载具 ----
func _open_cars() -> void:
	_open("载具")
	_btn(box, "下车(收回载具)", func():
		main.leave_vehicle()
		close())
	if main.vehicle != null:
		_btn(box, "改色 / 改装当前载具", _open_garage)
		_btn(box, "维修当前载具", func():
			main.respawn_vehicle()
			close())
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for i in main.Vehicle.TYPES.size():
		_btn(grid, main.Vehicle.TYPES[i]["name"], func():
			main.drive(i)
			close())

func _open_garage() -> void:
	var v = main.vehicle
	if v == null:
		return
	var i: int = v.index
	var m: Dictionary = main.Vehicle.load_mods(i)
	_open("改装 " + v.t["name"])
	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	for n in main.Vehicle.PAINTS.size():
		_btn(grid, main.Vehicle.PAINTS[n][0], _apply_mod.bind(i, "paint", n))
	for it in [["引擎", "engine"], ["涡轮", "turbo"], ["轮胎", "tires"]]:
		_btn(box, "%s 等级 %d/3(点按升级)" % [it[0], m[it[1]]], _apply_mod.bind(i, it[1], (m[it[1]] + 1) % 4))
	for it in [["尾翼", "spoiler"], ["霓虹灯", "neon"], ["撞角", "ram"], ["氮气加速", "nitro"], ["氮气飞行", "fly"]]:
		_btn(box, "%s:%s" % [it[0], "开" if m[it[1]] else "关"], _apply_mod.bind(i, it[1], not m[it[1]]))

func _apply_mod(i: int, key: String, value) -> void:
	main.Vehicle.save_mod(i, key, value)
	main.respawn_vehicle()
	_open_garage.call_deferred()

# ---- 脱离卡死 ----
func unstuck() -> void:
	var w = main.world
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var base: Vector3 = w.spawn_pos
	var dest := base + Vector3(0, 8, 0)
	for i in 60:
		var a := base + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (i * 0.4)
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 3, 0), a + Vector3(0, -8, 0), 1)
		var r := space.intersect_ray(q)
		if not r.is_empty() and r.position.y > w.water_y:
			dest = r.position + Vector3(0, 0.3, 0)
			break
	main.player.global_position = dest
	main.player.velocity = Vector3.ZERO
	note.text = "已传送到安全区域"

# ---- 所有者面板 ----
func _open_owner() -> void:
	_open("所有者")
	if not unlocked:
		var lock := Control.new()
		lock.custom_minimum_size = Vector2(0, 110)
		lock.draw.connect(func():
			var x := lock.size.x * 0.5
			lock.draw_arc(Vector2(x, 50), 24, PI, TAU, 20, Color.GOLD, 8)
			lock.draw_rect(Rect2(x - 36, 50, 72, 52), Color.GOLD))
		box.add_child(lock)
		_btn(box, "前往 Discord(打开外部链接)", func(): OS.shell_open(LINK))
		var le := LineEdit.new()
		le.placeholder_text = "游戏审核中｜输入卡密后回车"
		le.secret = true
		le.text_submitted.connect(func(t: String):
			if t.strip_edges() == KEY_CODE:
				unlocked = true
				_open_owner.call_deferred()
			else:
				le.clear()
				le.placeholder_text = "游戏审核中｜卡密错误")
		box.add_child(le)
		return
	var p = main.player
	for it in [["飞行(跳跃键上升)", "fly"], ["穿墙", "noclip"], ["秒回血", "regen"], ["无敌", "god"], ["自制武器(开火即爆破)", "custom"]]:
		var c := CheckButton.new()
		c.text = it[0]
		c.button_pressed = p.get(it[1])
		c.toggled.connect(func(on: bool): p.set(it[1], on))
		box.add_child(c)
	_slider("速度", "speed_v", 1, 1000)
	_slider("跳跃", "jump_v", 1, 1000)
	_slider("重力", "grav_v", 1, 1000)
	_slider("自制武器爆破半径", "custom_radius", 0.2, 6)
	_slider("破坏范围倍率", "dmg_scale", 0.5, 2, main.world)
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for n in ["海啸", "流星雨", "陨石", "月球陨落", "超新星", "地震", "黑客入侵", "洪水", "暴雪", "外星人入侵"]:
		_btn(grid, n, start_disaster.bind(n))
	_btn(grid, "停止灾难", _stop_disaster)

func _slider(label: String, prop: String, lo: float, hi: float, obj = null) -> void:
	var o = obj if obj != null else main.player
	var l := Label.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = o.get(prop)
	s.custom_minimum_size = Vector2(0, 40)
	l.text = "%s: %.2f" % [label, s.value]
	s.value_changed.connect(func(v: float):
		o.set(prop, v)
		l.text = "%s: %.2f" % [label, v])
	box.add_child(l)
	box.add_child(s)

# ---- 灾难 ----
func start_disaster(n: String) -> void:
	_stop_disaster()
	close()
	disaster = n
	time_left = 15.0
	tick = 0.0
	note.text = "灾难:" + n
	var colors := {"超新星": Color(1, 1, 0.8, 0.8), "黑客入侵": Color(0, 1, 0.2, 0.25), "暴雪": Color(0.85, 0.92, 1, 0.35), "洪水": Color(0.1, 0.3, 0.8, 0.3)}
	tint.color = colors.get(n, Color.TRANSPARENT)

func _stop_disaster() -> void:
	disaster = ""
	tint.color = Color.TRANSPARENT
	note.text = ""
	for c in fx.get_children():
		c.queue_free()

func _boom(pos: Vector3, r: float) -> void:
	main.world.explode(pos, r, false)
	if main.player.global_position.distance_to(pos) < r + 1.0:
		main.player.damage(20.0, pos)
	for e in main.world.enemies.duplicate():
		if is_instance_valid(e):
			e.blast(pos, r)

func _fall(to: Vector3, size: float, col: Color, r: float) -> void:
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	var b := _mesh(m, to + Vector3(8, 30, 0), col)
	b.reparent(fx)
	var tw := b.create_tween()
	tw.tween_property(b, "global_position", to, 1.2)
	tw.tween_callback(func():
		_boom(to, r)
		b.queue_free())

func _near(d: float) -> Vector3:
	var p: Vector3 = main.player.global_position
	return Vector3(p.x + randf_range(-d, d), 1.0, p.z + randf_range(-d, d))

func _disaster_step() -> void:
	var p = main.player
	tick = 0.6
	match disaster:
		"流星雨": _fall(_near(18), 0.35, Color(1, 0.5, 0.1), 1.2)
		"陨石":
			_fall(_near(10), 2.0, Color(0.4, 0.2, 0.1), 4.0)
			tick = 4.0
		"月球陨落":
			_fall(_near(3), 7.0, Color(0.75, 0.75, 0.78), 7.0)
			tick = 20.0
		"超新星":
			tint.color.a *= 0.6
			_boom(_near(20), 3.0)
		"地震":
			p.add_shake(1.0)
			_boom(_near(14) * Vector3(1, 0, 1) + Vector3(0, 1.2, 0), 0.8)
			tick = 0.3
		"海啸":
			var x: float = p.global_position.x - 20.0 + (15.0 - time_left) * 3.0
			if fx.get_child_count() == 0:
				var wall := BoxMesh.new()
				wall.size = Vector3(1.5, 5, 40)
				_mesh(wall, Vector3(x, 2.5, p.global_position.z), Color(0.1, 0.4, 0.8)).reparent(fx)
			fx.get_child(0).global_position.x = x
			_boom(Vector3(x, 1.5, p.global_position.z + randf_range(-12, 12)), 1.8)
			if absf(p.global_position.x - x) < 2.0:
				p.velocity += Vector3(12, 4, 0)
			tick = 0.2
		"洪水":
			if fx.get_child_count() == 0:
				var sea := BoxMesh.new()
				sea.size = Vector3(200, 1.6, 200)
				_mesh(sea, Vector3(p.global_position.x, 0.2, p.global_position.z), Color(0.1, 0.3, 0.7)).reparent(fx)
			p.damage(2.0 if p.global_position.y < 1.0 else 0.0)
		"暴雪":
			p.velocity += Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			p.damage(1.0)
		"黑客入侵":
			tint.color.a = randf_range(0.05, 0.5)
			note.text = "SYSTEM HACKED %08X" % randi()
			tick = 0.15
		"外星人入侵":
			var at := _near(12)
			main.world.spawn_enemy(at, randf() * TAU)
			_fall(_near(14), 0.25, Color(0.2, 1, 0.4), 1.0)
			tick = 1.5
