extends Node3D
## A ragdoll puppet (mannequin). It stands frozen until it is shot, hit by a blast,
## or the voxel floor under its feet is destroyed. Then it turns into a ragdoll.

var parts: Array = []
var shins: Array = []
var world = null
var active := false
var _timer := 0.0
var _snd_t := 0
var torso: RigidBody3D = null


func build(world_ref, pos: Vector3, yaw: float, shirt: Color) -> void:
	world = world_ref
	position = pos
	rotation.y = yaw
	var skin := Color(0.86, 0.68, 0.55)
	var pants := Color(0.2, 0.22, 0.32)

	var pelvis := _part(Vector3(0.34, 0.18, 0.2), Vector3(0.0, 0.95, 0.0), pants, 4.0)
	torso = _part(Vector3(0.38, 0.5, 0.22), Vector3(0.0, 1.3, 0.0), shirt, 7.0)
	torso.contact_monitor = true
	torso.max_contacts_reported = 2
	torso.body_entered.connect(_on_torso_hit)
	var head := _head(Vector3(0.0, 1.73, 0.0), skin)
	_joint(pelvis, torso, Vector3(0.0, 1.04, 0.0), true, 0.6, 0.4)
	_joint(torso, head, Vector3(0.0, 1.57, 0.0), true, 0.7, 0.5)

	for sx in [-1.0, 1.0]:
		var side: float = sx
		var upper_arm := _part(Vector3(0.09, 0.3, 0.09), Vector3(side * 0.28, 1.31, 0.0), shirt, 1.6)
		var forearm := _part(Vector3(0.08, 0.28, 0.08), Vector3(side * 0.28, 1.02, 0.0), skin, 1.2)
		_joint(torso, upper_arm, Vector3(side * 0.28, 1.46, 0.0), false, 1.8, 0.8)
		_joint(upper_arm, forearm, Vector3(side * 0.28, 1.16, 0.0), false, 1.5, 0.3)

		var thigh := _part(Vector3(0.14, 0.42, 0.14), Vector3(side * 0.1, 0.71, 0.0), pants, 3.2)
		var shin := _part(Vector3(0.12, 0.5, 0.12), Vector3(side * 0.1, 0.25, 0.0), pants, 2.4)
		_joint(pelvis, thigh, Vector3(side * 0.1, 0.92, 0.0), false, 1.3, 0.5)
		_joint(thigh, shin, Vector3(side * 0.1, 0.5, 0.0), false, 1.6, 0.2)
		shins.append(shin)

	for p in parts:
		p.freeze = true


func _part(size: Vector3, local_pos: Vector3, color: Color, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 32
	rb.collision_mask = 1
	rb.mass = mass
	rb.linear_damp = 0.3
	rb.angular_damp = 1.2
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	rb.set_meta("puppet", self)
	add_child(rb)
	rb.position = local_pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mi.material_override = mat
	rb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)
	parts.append(rb)
	return rb


func _head(local_pos: Vector3, skin: Color) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 32
	rb.collision_mask = 1
	rb.mass = 3.0
	rb.linear_damp = 0.3
	rb.angular_damp = 1.2
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	rb.set_meta("puppet", self)
	add_child(rb)
	rb.position = local_pos
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = skin
	mat.roughness = 0.8
	mi.material_override = mat
	rb.add_child(mi)
	# simple face: two dark eyes on the front (-Z)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.05, 0.05, 0.07)
	for ex in [-0.045, 0.045]:
		var eye := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.03, 0.03, 0.02)
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.02, -0.11)
		rb.add_child(eye)
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = 0.12
	cs.shape = ss
	rb.add_child(cs)
	parts.append(rb)
	return rb


func _joint(a: RigidBody3D, b: RigidBody3D, anchor: Vector3, up: bool, swing: float, twist: float) -> void:
	var j := ConeTwistJoint3D.new()
	add_child(j)
	j.position = anchor
	j.basis = Basis(Vector3.BACK, PI * 0.5 if up else -PI * 0.5)
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, swing)
	j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, twist)


func activate() -> void:
	if active:
		return
	active = true
	for p in parts:
		p.freeze = false
		p.sleeping = false


## Hit by a bullet / tool at a world point.
func hit(point: Vector3, dir: Vector3, power: float, part: RigidBody3D) -> void:
	activate()
	_play("body_hit", point, clampf(-14.0 + power * 0.8, -14.0, 0.0))
	part.apply_impulse(dir * power, point - part.global_position)


## Explosion at center with the given radius.
func blast(center: Vector3, radius: float) -> void:
	var reach := radius * 2.4 + 0.6
	var near := false
	for p in parts:
		if p.global_position.distance_to(center) < reach:
			near = true
			break
	if not near:
		return
	if not active:
		_play("body_hit", global_position + Vector3(0.0, 1.0, 0.0), -4.0)
	activate()
	for p in parts:
		var d: Vector3 = p.global_position - center
		var dist := maxf(d.length(), 0.3)
		var f := minf(radius * 55.0 / (dist * dist + 0.5), 120.0)
		var dir := d.normalized() + Vector3(0.0, 0.35, 0.0)
		p.apply_central_impulse(dir.normalized() * f * p.mass * 0.12)


func _physics_process(delta: float) -> void:
	_timer += delta
	if _timer < 0.3:
		return
	_timer = 0.0
	if active:
		var root_part: RigidBody3D = parts[0]
		if root_part.global_position.y < -10.0:
			queue_free()
		return
	if world == null or not is_instance_valid(world):
		return
	# no voxel under the feet any more -> fall down as a ragdoll
	var supported := false
	for s in shins:
		var sp: Vector3 = s.global_position
		var vx := int(floor(sp.x / world.VOX))
		var vy := int(floor((sp.y - 0.3) / world.VOX))
		var vz := int(floor(sp.z / world.VOX))
		if world.get_vox(vx, vy, vz) != 0:
			supported = true
	if not supported:
		activate()


func _play(sound: String, pos: Vector3, vol_db: float) -> void:
	if world != null and is_instance_valid(world) and world.sfx != null:
		world.sfx.play3d(sound, pos, vol_db, 1.0, 8.0)


func _on_torso_hit(_other: Node) -> void:
	if not active or torso == null:
		return
	var v := torso.linear_velocity.length()
	if v < 2.5:
		return
	var now := Time.get_ticks_msec()
	if now - _snd_t < 250:
		return
	_snd_t = now
	_play("body_hit", torso.global_position, clampf(-14.0 + v * 1.2, -14.0, -2.0))


## 敌人死亡时:把站着的小人立刻变成布娃娃,保留敌人的速度并在命中点加冲击
func apply_death(vel: Vector3, point: Vector3, dir: Vector3, power: float) -> void:
	activate()
	for part in parts:
		part.linear_velocity = vel * 0.8
	var best: RigidBody3D = parts[0]
	var best_d := 1e9
	for part in parts:
		var dd: float = part.global_position.distance_to(point)
		if dd < best_d:
			best_d = dd
			best = part
	best.apply_impulse(dir * power, point - best.global_position)


## 在水里:浮力 + 阻尼
func water_step(water_y: float, g: float) -> void:
	if not active:
		return
	for part in parts:
		if part.global_position.y < water_y:
			part.apply_central_force(Vector3.UP * part.mass * g * 1.15)
			part.linear_damp = 2.0
		else:
			part.linear_damp = 0.3
