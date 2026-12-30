extends CharacterBody3D
## First-person player. Touch: fed by main.gd (touch_move / touch_jump / look()).
## Keyboard + mouse also work (WASD, Shift, Space, mouse look).

const Models = preload("res://weapon_models.gd")

const WALK_SPEED := 5.0
const SPRINT_SPEED := 9.0
const JUMP_VELOCITY := 6.0
const GRAVITY := 20.0
const MOUSE_SENS := 0.0022
const STEP_HEIGHT := 0.45
const MAX_HEALTH := 100.0

signal died

var camera: Camera3D
var weapon: Node3D
var weapon_base := Vector3.ZERO
var flash_node: Node3D
var flash_time := 0.0
var spawn_pos := Vector3(12.8, 1.3, 23.2)
var pitch := 0.0
var recoil := 0.0
var shake := 0.0
var kick_amt := 0.0
var bob_t := 0.0
var health := 100.0
var dead := false
var hurt_flash := 0.0
var _since_hurt := 99.0
var _was_in_water := false
var _in_water := false
var sfx = null
var world = null
var _step_dist := 0.0
var _was_on_floor := true
var _fall_speed := 0.0

# Touch input (set by main.gd every physics frame)
var touch_move := Vector2.ZERO
var touch_sprint := false
var touch_jump := false

var fly := false
var noclip := false
var regen := false
var god := false
var custom := false
var custom_radius := 2.0
var speed_v := 16.0
var jump_v := 50.0
var grav_v := 197.65


func _ready() -> void:
	collision_layer = 4
	collision_mask = 121
	floor_snap_length = 0.5

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0.0, 0.875, 0.0)
	add_child(cs)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 1.65, 0.0)
	camera.fov = 80.0
	camera.near = 0.05
	camera.far = 300.0
	add_child(camera)
	camera.make_current()


func set_weapon(i: int) -> void:
	if weapon != null and is_instance_valid(weapon):
		weapon.queue_free()
	weapon = Models.build(i)
	weapon_base = weapon.position
	camera.add_child(weapon)
	flash_node = weapon.get_node_or_null("Muzzle/Flash")
	flash_time = 0.0
	kick_amt = 0.0


func flash() -> void:
	if flash_node != null and is_instance_valid(flash_node):
		flash_node.visible = true
		flash_node.rotation.z = randf_range(0.0, TAU)
		var s := randf_range(0.8, 1.3)
		flash_node.scale = Vector3(s, s, 2.4 * s)
		flash_time = 0.05


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func kick(recoil_rad: float = 0.0) -> void:
	kick_amt = 1.0
	recoil += recoil_rad


## Look around by a screen-space delta (touch drag or mouse motion).
func look(rel: Vector2, sens: float) -> void:
	rotate_y(-rel.x * sens)
	pitch = clampf(pitch - rel.y * sens, -1.5, 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		look(mm.relative, MOUSE_SENS)


func damage(amount: float, from: Vector3 = Vector3.ZERO) -> void:
	if dead or god or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	hurt_flash = minf(hurt_flash + 0.5 + amount * 0.02, 1.0)
	_since_hurt = 0.0
	shake = maxf(shake, 0.25)
	if sfx != null:
		sfx.play2d("hurt", -3.0)
	if health <= 0.0:
		dead = true
		died.emit()


func respawn(pos: Vector3) -> void:
	health = MAX_HEALTH
	dead = false
	hurt_flash = 0.0
	global_position = pos
	velocity = Vector3.ZERO


func _process(delta: float) -> void:
	_since_hurt += delta
	if regen and not dead:
		health = MAX_HEALTH
	hurt_flash = move_toward(hurt_flash, 0.0, delta * 1.2)
	if not dead and health < MAX_HEALTH and _since_hurt > 6.0:
		health = minf(health + 8.0 * delta, MAX_HEALTH)
	shake = move_toward(shake, 0.0, delta * 2.5)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.06
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.06
	recoil = move_toward(recoil, 0.0, delta * (0.12 + recoil * 5.0))
	camera.rotation.x = clampf(pitch + recoil, -1.55, 1.55)
	kick_amt = move_toward(kick_amt, 0.0, delta * 6.0)

	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := clampf(speed / WALK_SPEED, 0.0, 1.6) if is_on_floor() else 0.0
	bob_t += delta * (4.0 + speed * 1.1)
	var bob := Vector3(sin(bob_t) * 0.008, absf(cos(bob_t)) * 0.01, 0.0) * moving
	if weapon != null and is_instance_valid(weapon):
		weapon.position = weapon_base + bob + Vector3(0.0, 0.025, 0.1) * kick_amt
		weapon.rotation.x = deg_to_rad(5.0) * kick_amt

	if flash_time > 0.0:
		flash_time -= delta
		if flash_time <= 0.0 and flash_node != null and is_instance_valid(flash_node):
			flash_node.visible = false


func _physics_process(delta: float) -> void:
	var ix := touch_move.x
	var iz := touch_move.y
	var jump := touch_jump
	var sprint := touch_sprint
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_physical_key_pressed(KEY_W):
			iz -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			iz += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			ix -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			ix += 1.0
		jump = jump or Input.is_physical_key_pressed(KEY_SPACE)
		sprint = sprint or Input.is_physical_key_pressed(KEY_SHIFT)

	if dead:
		ix = 0.0
		iz = 0.0
		jump = false
		sprint = false

	var wish := global_transform.basis * Vector3(ix, 0.0, iz)
	wish.y = 0.0
	wish = wish.limit_length(1.0)
	var spd := SPRINT_SPEED if sprint else WALK_SPEED
	_in_water = world != null and world.water_y > -50.0 and global_position.y < world.water_y - 0.15
	if _in_water:
		spd *= 0.55
	if _in_water != _was_in_water:
		_was_in_water = _in_water
		if _in_water and sfx != null:
			sfx.play2d("splash", -8.0)
	spd *= speed_v / 16.0
	var accel := 50.0 * maxf(speed_v / 16.0, 1.0) if is_on_floor() else 15.0
	velocity.x = move_toward(velocity.x, wish.x * spd, accel * delta)
	velocity.z = move_toward(velocity.z, wish.z * spd, accel * delta)

	collision_mask = 0 if noclip else 121
	if fly or noclip:
		var dir := camera.global_transform.basis * Vector3(ix, 0.0, iz)
		velocity = dir * spd * 1.5
		if jump:
			velocity.y += spd
		if noclip:
			global_position += velocity * delta
		else:
			move_and_slide()
		return
	if _in_water and jump:
		velocity.y = 4.5  # 游泳上浮,可爬上岸
	elif not is_on_floor():
		velocity.y -= GRAVITY * grav_v / 197.65 * delta
	elif jump:
		velocity.y = JUMP_VELOCITY * jump_v / 50.0
		if sfx != null:
			sfx.play2d("jump", -9.0)

	# Simple step-up so the player can walk over rubble, stairs and small ledges
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and horizontal.length() > 0.5:
		var motion := horizontal * delta * 1.5
		if test_move(global_transform, motion):
			var up := Vector3(0.0, STEP_HEIGHT, 0.0)
			if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
				global_position += up

	move_and_slide()

	var on_floor := is_on_floor()
	if on_floor:
		if not _was_on_floor and _fall_speed < -4.0 and sfx != null:
			sfx.play2d("land", clampf(-12.0 + absf(_fall_speed) * 0.7, -12.0, 0.0))
		var hs := Vector2(velocity.x, velocity.z).length()
		_step_dist += hs * delta
		var stride := 2.7 if sprint else 1.9
		if _step_dist >= stride and hs > 0.6:
			_step_dist = 0.0
			_footstep(sprint)
	else:
		_fall_speed = velocity.y
	_was_on_floor = on_floor

	if global_position.y < -20.0:
		global_position = spawn_pos
		velocity = Vector3.ZERO


func _footstep(running: bool) -> void:
	if sfx == null:
		return
	var fam := 1
	if world != null:
		fam = world.surface_family_at(global_position)
	if _in_water:
		sfx.play2d("splash", -16.0)
		return
	sfx.play2d(world.STEP_NAMES[fam] if world != null else "step_stone", -7.0 if running else -10.0)
