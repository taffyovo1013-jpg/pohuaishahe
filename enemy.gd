extends CharacterBody3D
## 敌人 AI:会巡逻;听到枪声会去查看;看到玩家会追击、横移并开枪反击。
## 敌人的子弹能穿透薄墙(木头、石膏最容易,混凝土和金属很难),打到的墙会留下弹孔。
## 被打死后会变成布娃娃。

const EYE := 1.55
const WALK := 1.9
const RUN := 4.4
const GRAVITY := 20.0
const STEP_HEIGHT := 0.45
const SIGHT := 55.0

var world = null
var player = null
var home := Vector3.ZERO
var health := 100.0
var state := 0              # 0 巡逻, 1 攻击, 2 调查
var target := Vector3.ZERO
var last_seen := Vector3.ZERO
var has_los := false
var alert := 0.0   # 察觉值,满 1 才会攻击
var react := 0.0
var fire_cd := 0.0
var burst_left := 0
var strafe := 1.0
var strafe_t := 2.0
var idle_t := 0.0
var lost_t := 0.0
var accuracy := 0.045
var damage := 9.0

var _los_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _avoid_t := 0.0
var _avoid_dir := Vector3.ZERO
var _phase := 0.0
var _hit_flash := 0.0
var _flash_t := 0.0
var _heard := -100.0
var _aim_blend := 0.0
var rig := {}
var mats: Array = []
var gun_flash: MeshInstance3D = null
var shirt := Color(0.7, 0.2, 0.2)


func build(world_ref, player_ref, pos: Vector3, yaw: float, shirt_col: Color) -> void:
	world = world_ref
	player = player_ref
	position = pos
	rotation.y = yaw
	home = pos
	shirt = shirt_col
	collision_layer = 64
	collision_mask = 29
	floor_snap_length = 0.5
	set_meta("enemy", self)
	_last_pos = pos
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0.0, 0.875, 0.0)
	add_child(cs)
	_build_rig()
	add_to_group("enemy")
	_pick_patrol()
	idle_t = randf_range(0.5, 2.5)


# ---------------------------------------------------------------------------
# 外观(分节的小人,带摆动动画)
# ---------------------------------------------------------------------------

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	mats.append(m)
	return mi


func _bm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _build_rig() -> void:
	var skin := Color(0.86, 0.68, 0.55)
	var pants := Color(0.2, 0.22, 0.32)
	var body := Node3D.new()
	add_child(body)
	rig["body"] = body
	_part(body, _bm(Vector3(0.34, 0.18, 0.2)), Vector3(0.0, 0.95, 0.0), pants)
	_part(body, _bm(Vector3(0.38, 0.5, 0.22)), Vector3(0.0, 1.3, 0.0), shirt)
	_part(body, _bm(Vector3(0.4, 0.06, 0.24)), Vector3(0.0, 1.06, 0.0), Color(0.12, 0.12, 0.13))
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 12
	sm.rings = 6
	var head := _part(body, sm, Vector3(0.0, 1.73, 0.0), skin)
	_part(head, _bm(Vector3(0.28, 0.1, 0.26)), Vector3(0.0, 0.07, 0.0), Color(0.25, 0.28, 0.22))
	for ex in [-0.045, 0.045]:
		_part(head, _bm(Vector3(0.03, 0.03, 0.02)), Vector3(ex, 0.0, -0.11), Color(0.05, 0.05, 0.07))
	for side in [-1.0, 1.0]:
		var s: float = side
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.1, 0.92, 0.0)
		body.add_child(leg)
		_part(leg, _bm(Vector3(0.14, 0.92, 0.14)), Vector3(0.0, -0.46, 0.0), pants)
		_part(leg, _bm(Vector3(0.15, 0.08, 0.22)), Vector3(0.0, -0.9, -0.03), Color(0.1, 0.1, 0.1))
		rig["leg_r" if s > 0.0 else "leg_l"] = leg
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.28, 1.46, 0.0)
		body.add_child(arm)
		_part(arm, _bm(Vector3(0.09, 0.3, 0.09)), Vector3(0.0, -0.15, 0.0), shirt)
		_part(arm, _bm(Vector3(0.08, 0.3, 0.08)), Vector3(0.0, -0.45, 0.0), skin)
		rig["arm_r" if s > 0.0 else "arm_l"] = arm
	# 枪:挂在右臂上,手臂朝前时枪就朝前
	var arm_r: Node3D = rig["arm_r"]
	var gun := Node3D.new()
	gun.position = Vector3(0.0, -0.62, 0.0)
	arm_r.add_child(gun)
	_part(gun, _bm(Vector3(0.05, 0.42, 0.07)), Vector3(0.0, -0.1, 0.0), Color(0.12, 0.12, 0.14))
	_part(gun, _bm(Vector3(0.045, 0.14, 0.05)), Vector3(0.0, 0.04, -0.06), Color(0.1, 0.1, 0.11))
	var fm := SphereMesh.new()
	fm.radius = 0.05
	fm.height = 0.1
	fm.radial_segments = 8
	fm.rings = 4
	gun_flash = MeshInstance3D.new()
	gun_flash.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.8, 0.3)
	gun_flash.material_override = fmat
	gun_flash.position = Vector3(0.0, -0.36, 0.0)
	gun_flash.scale = Vector3(1.0, 2.2, 1.0)
	gun_flash.visible = false
	gun.add_child(gun_flash)


func _animate(delta: float, speed: float, aiming: bool) -> void:
	var swing := sin(_phase) * clampf(speed / RUN, 0.0, 1.0) * 0.9
	var leg_l: Node3D = rig["leg_l"]
	var leg_r: Node3D = rig["leg_r"]
	var arm_l: Node3D = rig["arm_l"]
	var arm_r: Node3D = rig["arm_r"]
	var body: Node3D = rig["body"]
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	_aim_blend = move_toward(_aim_blend, 1.0 if aiming else 0.0, delta * 6.0)
	var aim_pitch := PI * 0.5
	arm_r.rotation.x = lerpf(-swing * 0.8, aim_pitch, _aim_blend)
	arm_l.rotation.x = lerpf(swing * 0.8, aim_pitch * 0.9, _aim_blend)
	arm_l.rotation.y = lerpf(0.0, 0.5, _aim_blend)
	body.position.y = absf(sin(_phase)) * 0.03 * clampf(speed / RUN, 0.0, 1.0)


# ---------------------------------------------------------------------------
# 行为
# ---------------------------------------------------------------------------

func _pick_patrol() -> void:
	for _i in range(8):
		var a := randf() * TAU
		var r := randf_range(4.0, 14.0)
		var p := home + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if world.walkable(p, home.y):
			target = Vector3(p.x, home.y, p.z)
			return
	target = home


func _physics_process(delta: float) -> void:
	if world == null:
		return
	if player == null or not is_instance_valid(player):
		player = world.player_ref
		if player == null:
			return
	var now := Time.get_ticks_msec() / 1000.0
	fire_cd = maxf(fire_cd - delta, 0.0)
	if _hit_flash > 0.0:
		_hit_flash -= delta
		if _hit_flash <= 0.0:
			_set_flash(false)
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and gun_flash != null:
			gun_flash.visible = false

	var eye := global_position + Vector3(0.0, EYE, 0.0)
	var ppos: Vector3 = player.global_position + Vector3(0.0, 1.2, 0.0)
	var to_p := ppos - eye
	var dist := to_p.length()

	# 视线检测(每秒 5 次)
	_los_t -= delta
	if _los_t <= 0.0:
		_los_t = 0.2
		has_los = false
		if dist < SIGHT and not player.dead:
			var fwd := -global_transform.basis.z
			var facing := fwd.dot(to_p.normalized())
			if facing > 0.4 or dist < 2.5 or state == 1:
				var q := PhysicsRayQueryParameters3D.create(eye, ppos)
				q.collision_mask = 1
				has_los = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if state != 1:
		var rate := clampf(1.6 - dist / 30.0, 0.35, 1.5)
		alert = clampf(alert + (rate if has_los else -0.5) * delta, 0.0, 1.0)
	if has_los and (state == 1 or alert >= 1.0):
		last_seen = player.global_position
		lost_t = 0.0
		if state != 1:
			state = 1
			react = randf_range(0.45, 0.75)
	else:
		lost_t += delta
		if state == 1 and lost_t > 3.5:
			state = 2
			alert = 0.4
			target = last_seen

	# 听到枪声
	if state != 1 and world.noise_time > _heard:
		_heard = world.noise_time
		if global_position.distance_to(world.noise_pos) < world.noise_radius:
			state = 2
			target = world.noise_pos
			idle_t = 0.0

	if world.party:
		state = 3
		has_los = false
	var want := Vector3.ZERO
	var aiming := false
	match state:
		3:
			var go := Vector3(to_p.x, 0.0, to_p.z)
			if go.length() > 3.0:
				want = go.normalized() * WALK
			elif is_on_floor() and randf() < 0.02:
				velocity.y = 4.0
		0:
			if idle_t > 0.0:
				idle_t -= delta
			else:
				var to_t := target - global_position
				to_t.y = 0.0
				if to_t.length() < 0.8:
					idle_t = randf_range(1.0, 3.5)
					_pick_patrol()
				else:
					want = to_t.normalized() * WALK
		2:
			var to_t2 := target - global_position
			to_t2.y = 0.0
			if to_t2.length() < 1.3:
				state = 0
				idle_t = 2.0
				_pick_patrol()
			else:
				want = to_t2.normalized() * RUN * 0.75
		1:
			aiming = true
			var flat := to_p
			flat.y = 0.0
			var dir := flat.normalized()
			react = maxf(react - delta, 0.0)
			strafe_t -= delta
			if strafe_t <= 0.0:
				strafe = -strafe
				strafe_t = randf_range(1.2, 3.0)
			var side := Vector3(-dir.z, 0.0, dir.x) * strafe
			if not has_los:
				want = dir * RUN * 0.8
			elif dist > 22.0:
				want = dir * RUN
			elif dist < 9.0:
				want = -dir * WALK + side * WALK
			else:
				want = side * WALK
			if has_los and react <= 0.0:
				_try_fire(dist)

	# 朝向:攻击时面对玩家,其他时候朝移动方向
	var face := want
	if state == 1:
		face = to_p
	face.y = 0.0
	if face.length() > 0.05:
		var yaw := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))

	# 与其他敌人保持距离
	for e in world.enemies:
		if e != self and is_instance_valid(e):
			var away: Vector3 = global_position - e.global_position
			away.y = 0.0
			if away.length() < 1.1 and away.length() > 0.01:
				want += away.normalized() * 1.2

	# 被墙挡住时绕开
	if _avoid_t > 0.0:
		_avoid_t -= delta
		want = _avoid_dir * maxf(want.length(), WALK)
	_stuck_t += delta
	if _stuck_t >= 0.6:
		if want.length() > 0.5 and global_position.distance_to(_last_pos) < 0.12:
			var ang := randf_range(1.0, 2.2) * (1.0 if randf() < 0.5 else -1.0)
			_avoid_dir = want.normalized().rotated(Vector3.UP, ang)
			_avoid_t = 0.9
			if state == 0:
				_pick_patrol()
		_last_pos = global_position
		_stuck_t = 0.0

	velocity.x = move_toward(velocity.x, want.x, 25.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 25.0 * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and horizontal.length() > 0.5:
		var motion := horizontal * delta * 1.5
		if test_move(global_transform, motion):
			var up := Vector3(0.0, STEP_HEIGHT, 0.0)
			if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
				global_position += up
	move_and_slide()

	var spd := horizontal.length()
	_phase += delta * (3.0 + spd * 1.6)
	_animate(delta, spd, aiming)

	if global_position.y < -20.0:
		world.enemy_died(self)
		queue_free()


# ---------------------------------------------------------------------------
# 射击(子弹能穿透薄墙)
# ---------------------------------------------------------------------------

func _try_fire(dist: float) -> void:
	if fire_cd > 0.0:
		return
	if burst_left <= 0:
		burst_left = 3
	_shoot(dist)
	burst_left -= 1
	fire_cd = 0.14 if burst_left > 0 else randf_range(0.9, 1.6)


func _shoot(dist: float) -> void:
	var b := global_transform.basis
	var muzzle := global_position + Vector3(0.0, 1.35, 0.0) + (-b.z) * 0.75 + b.x * 0.25
	var target_pt: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	var d := (target_pt - muzzle).normalized()
	var spread := accuracy + dist * 0.0012
	d = (d + b.x * randf_range(-spread, spread) + b.y * randf_range(-spread, spread)).normalized()
	if gun_flash != null:
		gun_flash.visible = true
		_flash_t = 0.05
	if world.sfx != null:
		world.sfx.play3d("enemy_shot", muzzle, -3.0, 1.0, 14.0)
	var space := get_world_3d().direct_space_state
	var from := muzzle
	var end := muzzle + d * 80.0
	var power := 1.0
	for _seg in range(4):
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 80.0)
		q.collision_mask = 5   # 世界(1) + 玩家(4)
		var r := space.intersect_ray(q)
		if r.is_empty():
			end = from + d * 80.0
			break
		var p: Vector3 = r["position"]
		end = p
		if r["collider"] == player:
			player.damage(damage * clampf(power, 0.3, 1.0), global_position)
			break
		var n: Vector3 = r["normal"]
		var inside := p - n * 0.06
		var mid: int = world.material_at(inside)
		world.hit_fx(p, n, mid)
		world.explode(inside, 0.1, false)
		power -= 0.2 + world.resist_of(mid) * 0.8
		if power <= 0.0:
			break
		from = p + d * (world.VOX * 1.2 + 0.1)
	world.spawn_tracer(muzzle, end, Color(1.0, 0.7, 0.3), 0.01)


# ---------------------------------------------------------------------------
# 受伤 / 死亡
# ---------------------------------------------------------------------------

func _set_flash(on: bool) -> void:
	for m in mats:
		m.emission_enabled = on
		if on:
			m.emission = Color(1.0, 0.1, 0.1)


func take_damage(amount: float, point: Vector3, dir: Vector3, zone: float = 1.0) -> void:
	if health <= 0.0:
		return
	health -= amount * zone
	_hit_flash = 0.12
	_set_flash(true)
	if state != 1:
		state = 1
		react = 0.3
		lost_t = 0.0
		if player != null and is_instance_valid(player):
			last_seen = player.global_position
	if world.sfx != null:
		world.sfx.play3d("body_hit", point, -4.0, 1.0, 8.0)
	if health <= 0.0:
		_die(point, dir, amount * zone)


func blast(center: Vector3, radius: float) -> void:
	var c := global_position + Vector3(0.0, 1.0, 0.0)
	var d := c.distance_to(center)
	var reach := radius * 2.2 + 0.6
	if d > reach:
		return
	take_damage(160.0 * (1.0 - d / reach), c, (c - center).normalized(), 1.0)


func _die(point: Vector3, dir: Vector3, power: float) -> void:
	var pu = world.spawn_puppet(global_position, rotation.y, true)
	if pu != null:
		pu.apply_death(velocity, point, dir, clampf(power * 0.5, 2.0, 40.0))
	if world.sfx != null:
		world.sfx.play3d("body_hit", global_position + Vector3(0.0, 1.0, 0.0), 0.0, 0.8, 10.0)
	world.enemy_died(self)
	queue_free()
