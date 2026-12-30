extends Node2D
## 触控界面(横屏):
##   左半屏   浮动移动摇杆(推到最边缘 = 冲刺)
##   右半屏   任意位置滑动 = 转视角
##   按钮     开火(按住时可拖动瞄准)、跳跃、顶部武器栏、菜单

signal tool_selected(index: int)
signal quality_selected(level: int)
signal map_selected(id: int)
signal look_moved(rel: Vector2)
signal reset_requested
signal settings_changed
signal button_pressed
signal detonate_pressed
signal ai_toggled

const JOY_RADIUS := 105.0
const JOY_DEAD := 0.12
const TOOL_COUNT := 15
const MAP_NAMES := ["庭院", "地铁", "学校", "城市", "高楼", "港口", "超市", "飞机"]

var move_vec := Vector2.ZERO
var sprint := false
var fire_held := false
var jump_held := false
var look_sens := 0.0045
var volume := 0.8
var ai_enabled := true
var detonate_visible := false
var quality := 1
var map_id := 0
var tool_index := 0
var tool_names: Array = []
var tool_shorts: Array = []
var panel_open := false
var blocked := false
var ignore_rects: Array = []
var font: Font

var _fingers := {}
var _joy_active := false
var _joy_origin := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _vs := Vector2(1280.0, 720.0)
var _u := 1.0


func _process(_delta: float) -> void:
	_vs = get_viewport().get_visible_rect().size
	_u = _vs.y / 720.0
	queue_redraw()


# ---------------------------------------------------------------------------
# 布局
# ---------------------------------------------------------------------------

func _fire_center() -> Vector2:
	return Vector2(_vs.x - 170.0 * _u, _vs.y - 160.0 * _u)


func _fire_radius() -> float:
	return 90.0 * _u


func _jump_center() -> Vector2:
	return Vector2(_vs.x - 380.0 * _u, _vs.y - 100.0 * _u)


func _jump_radius() -> float:
	return 62.0 * _u


func _det_center() -> Vector2:
	return Vector2(_vs.x - 380.0 * _u, _vs.y - 250.0 * _u)


func _ai_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(p.position.x + p.size.x - 220.0 * _u, p.position.y + 14.0 * _u, 190.0 * _u, 46.0 * _u)


func _gear_center() -> Vector2:
	return Vector2(_vs.x - 56.0 * _u, 56.0 * _u)


func _tool_rect(i: int) -> Rect2:
	var s := 50.0 * _u
	var gap := 4.0 * _u
	var total := float(TOOL_COUNT) * s + float(TOOL_COUNT - 1) * gap
	return Rect2(_vs.x * 0.5 - total * 0.5 + float(i) * (s + gap), 10.0 * _u, s, s)


func _panel_rect() -> Rect2:
	var sz := Vector2(860.0, 520.0) * _u
	return Rect2(_vs * 0.5 - sz * 0.5, sz)


func _q_rect(i: int) -> Rect2:
	var p := _panel_rect()
	var gap := 16.0 * _u
	var bw := (p.size.x - 80.0 * _u - 2.0 * gap) / 3.0
	return Rect2(p.position.x + 40.0 * _u + float(i) * (bw + gap), p.position.y + 104.0 * _u, bw, 56.0 * _u)


func _sens_minus_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(p.position.x + 40.0 * _u, p.position.y + 198.0 * _u, 70.0 * _u, 56.0 * _u)


func _sens_plus_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(p.position.x + 340.0 * _u, p.position.y + 198.0 * _u, 70.0 * _u, 56.0 * _u)


func _vol_minus_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(p.position.x + 450.0 * _u, p.position.y + 198.0 * _u, 70.0 * _u, 56.0 * _u)


func _vol_plus_rect() -> Rect2:
	var p := _panel_rect()
	return Rect2(p.position.x + 750.0 * _u, p.position.y + 198.0 * _u, 70.0 * _u, 56.0 * _u)


func _m_rect(i: int) -> Rect2:
	var p := _panel_rect()
	var gap := 12.0 * _u
	var n := MAP_NAMES.size()
	var bw := (p.size.x - 80.0 * _u - float(n - 1) * gap) / float(n)
	return Rect2(p.position.x + 40.0 * _u + float(i) * (bw + gap), p.position.y + 292.0 * _u, bw, 60.0 * _u)


func _reset_rect() -> Rect2:
	var p := _panel_rect()
	var bw := (p.size.x - 80.0 * _u - 16.0 * _u) / 2.0
	return Rect2(p.position.x + 40.0 * _u, p.position.y + 410.0 * _u, bw, 76.0 * _u)


func _close_rect() -> Rect2:
	var p := _panel_rect()
	var bw := (p.size.x - 80.0 * _u - 16.0 * _u) / 2.0
	return Rect2(p.position.x + 40.0 * _u + bw + 16.0 * _u, p.position.y + 410.0 * _u, bw, 76.0 * _u)


func _hit(pos: Vector2) -> String:
	if _gear_center().distance_to(pos) <= 42.0 * _u:
		return "gear"
	if panel_open:
		if _ai_rect().has_point(pos):
			return "ai"
		for i in range(3):
			if _q_rect(i).has_point(pos):
				return "q%d" % i
		for i in range(MAP_NAMES.size()):
			if _m_rect(i).has_point(pos):
				return "m%d" % i
		if _sens_minus_rect().has_point(pos):
			return "sens_minus"
		if _sens_plus_rect().has_point(pos):
			return "sens_plus"
		if _vol_minus_rect().has_point(pos):
			return "vol_minus"
		if _vol_plus_rect().has_point(pos):
			return "vol_plus"
		if _reset_rect().has_point(pos):
			return "reset"
		if _close_rect().has_point(pos):
			return "close"
		if _panel_rect().has_point(pos):
			return "panel"
		return ""
	if _fire_center().distance_to(pos) <= _fire_radius() * 1.1:
		return "fire"
	if _jump_center().distance_to(pos) <= _jump_radius() * 1.15:
		return "jump"
	if detonate_visible and _det_center().distance_to(pos) <= 58.0 * _u:
		return "det"
	for i in range(TOOL_COUNT):
		if _tool_rect(i).grow(4.0 * _u).has_point(pos):
			return "tool%d" % i
	return ""


# ---------------------------------------------------------------------------
# 输入
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if blocked:
		_fingers.clear()
		_joy_active = false
		move_vec = Vector2.ZERO
		fire_held = false
		jump_held = false
		sprint = false
		return
	if event is InputEventScreenTouch and event.pressed:
		for r in ignore_rects:
			if r.has_point(event.position):
				return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_press(st.index, st.position)
		else:
			_release(st.index)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_drag(sd.index, sd.position, sd.relative)


func _press(idx: int, pos: Vector2) -> void:
	var id := _hit(pos)
	if id != "":
		_fingers[idx] = {"role": "btn", "id": id}
		_on_button_down(id)
		return
	if panel_open:
		return
	if pos.x < _vs.x * 0.42 and not _joy_active:
		_joy_active = true
		var r := JOY_RADIUS * _u
		_joy_origin = Vector2(
			clampf(pos.x, r + 12.0 * _u, _vs.x * 0.42),
			clampf(pos.y, r + 12.0 * _u, _vs.y - r - 12.0 * _u)
		)
		_fingers[idx] = {"role": "joy"}
		_update_joy(pos)
	else:
		_fingers[idx] = {"role": "look"}


func _release(idx: int) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	_fingers.erase(idx)
	var role: String = f["role"]
	if role == "joy":
		_joy_active = false
		move_vec = Vector2.ZERO
		sprint = false
	elif role == "btn":
		if f["id"] == "fire":
			fire_held = false
		elif f["id"] == "jump":
			jump_held = false


func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	if not _fingers.has(idx):
		return
	var f: Dictionary = _fingers[idx]
	var role: String = f["role"]
	if role == "look":
		look_moved.emit(rel)
	elif role == "joy":
		_update_joy(pos)
	elif role == "btn" and f["id"] == "fire":
		look_moved.emit(rel)


func _update_joy(pos: Vector2) -> void:
	var r := JOY_RADIUS * _u
	var v := pos - _joy_origin
	if v.length() > r:
		v = v.normalized() * r
		_joy_origin = pos - v
	_joy_pos = _joy_origin + v
	var m := v.length() / r
	if m < JOY_DEAD:
		move_vec = Vector2.ZERO
		sprint = false
	else:
		var scaled := (m - JOY_DEAD) / (1.0 - JOY_DEAD)
		move_vec = v.normalized() * scaled
		sprint = m >= 0.97


func _on_button_down(id: String) -> void:
	if id != "fire" and id != "jump" and id != "panel":
		button_pressed.emit()
	match id:
		"fire":
			fire_held = true
		"jump":
			jump_held = true
		"det":
			detonate_pressed.emit()
		"ai":
			ai_enabled = not ai_enabled
			ai_toggled.emit()
		"gear":
			panel_open = not panel_open
			fire_held = false
			jump_held = false
		"sens_minus":
			look_sens = maxf(0.0015, look_sens - 0.0005)
			settings_changed.emit()
		"sens_plus":
			look_sens = minf(0.012, look_sens + 0.0005)
			settings_changed.emit()
		"vol_minus":
			volume = maxf(0.0, snappedf(volume - 0.1, 0.1))
			settings_changed.emit()
		"vol_plus":
			volume = minf(1.0, snappedf(volume + 0.1, 0.1))
			settings_changed.emit()
		"reset":
			reset_requested.emit()
		"close":
			panel_open = false
		_:
			if id.begins_with("tool"):
				tool_selected.emit(int(id.substr(4)))
			elif id.begins_with("q"):
				quality = int(id.substr(1))
				quality_selected.emit(quality)
			elif id.begins_with("m"):
				map_selected.emit(int(id.substr(1)))


func _is_down(id: String) -> bool:
	for k in _fingers:
		var f: Dictionary = _fingers[k]
		if f["role"] == "btn" and f["id"] == id:
			return true
	return false


# ---------------------------------------------------------------------------
# 绘制
# ---------------------------------------------------------------------------

func _text(txt: String, c: Vector2, size_px: float, color: Color = Color.WHITE) -> void:
	if font == null:
		return
	var fs := int(size_px)
	var w := 600.0 * _u
	draw_string(font, Vector2(c.x - w * 0.5, c.y + float(fs) * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, color)


func _ring(c: Vector2, r: float, a: float) -> void:
	draw_circle(c, r, Color(1.0, 1.0, 1.0, a * 0.35))
	draw_arc(c, r, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, a + 0.15), 3.0 * _u)


func _btn(rect: Rect2, txt: String, active: bool) -> void:
	var fill := Color(0.25, 0.55, 0.95, 0.9) if active else Color(0.12, 0.12, 0.15, 0.9)
	draw_rect(rect, fill)
	draw_rect(rect, Color(1.0, 1.0, 1.0, 0.6), false, 2.0 * _u)
	_text(txt, rect.get_center(), 26.0 * _u)


func _draw() -> void:
	if font == null:
		return
	var u := _u

	# 摇杆
	var r := JOY_RADIUS * u
	if _joy_active:
		_ring(_joy_origin, r, 0.3)
		draw_circle(_joy_pos, 46.0 * u, Color(1.0, 1.0, 1.0, 0.4))
	else:
		_ring(Vector2(190.0 * u, _vs.y - 180.0 * u), r, 0.12)
		_text("移动", Vector2(190.0 * u, _vs.y - 180.0 * u), 24.0 * u, Color(1.0, 1.0, 1.0, 0.5))

	# 开火
	var fc := _fire_center()
	var fire_down := _is_down("fire")
	draw_circle(fc, _fire_radius(), Color(1.0, 0.3, 0.25, 0.62 if fire_down else 0.34))
	draw_arc(fc, _fire_radius(), 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.7), 3.0 * u)
	_text("开火", fc, 32.0 * u)

	# 跳跃
	var jc := _jump_center()
	var jump_down := _is_down("jump")
	draw_circle(jc, _jump_radius(), Color(0.35, 0.7, 1.0, 0.6 if jump_down else 0.32))
	draw_arc(jc, _jump_radius(), 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.7), 3.0 * u)
	_text("跳跃", jc, 26.0 * u)

	# 引爆按钮(场上有遥控炸药时才显示)
	if detonate_visible:
		var dc := _det_center()
		var det_down := _is_down("det")
		draw_circle(dc, 52.0 * u, Color(1.0, 0.6, 0.1, 0.7 if det_down else 0.4))
		draw_arc(dc, 52.0 * u, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.8), 3.0 * u)
		_text("引爆", dc, 26.0 * u)

	# 武器栏
	for i in range(TOOL_COUNT):
		var rc := _tool_rect(i)
		var selected := i == tool_index
		draw_rect(rc, Color(0.25, 0.55, 0.95, 0.88) if selected else Color(0.0, 0.0, 0.0, 0.5))
		draw_rect(rc, Color(1.0, 1.0, 1.0, 0.9 if selected else 0.4), false, 2.0 * u)
		var label := str(tool_shorts[i]) if i < tool_shorts.size() else str(i + 1)
		_text(label, rc.get_center(), 27.0 * u)
	if tool_index < tool_names.size():
		var name_pos := Vector2(_vs.x * 0.5 - 300.0 * u, 104.0 * u)
		var shown := str(tool_names[tool_index])
		draw_string_outline(font, name_pos, shown, HORIZONTAL_ALIGNMENT_CENTER, 600.0 * u, int(26.0 * u), 6, Color.BLACK)
		draw_string(font, name_pos, shown, HORIZONTAL_ALIGNMENT_CENTER, 600.0 * u, int(26.0 * u), Color.WHITE)

	# 菜单按钮
	var gc := _gear_center()
	draw_circle(gc, 36.0 * u, Color(0.0, 0.0, 0.0, 0.5))
	draw_arc(gc, 36.0 * u, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.7), 2.0 * u)
	_text("菜单", gc, 20.0 * u)

	# 设置面板
	if panel_open:
		draw_rect(Rect2(Vector2.ZERO, _vs), Color(0.0, 0.0, 0.0, 0.55))
		var p := _panel_rect()
		draw_rect(p, Color(0.08, 0.09, 0.12, 0.96))
		draw_rect(p, Color(1.0, 1.0, 1.0, 0.5), false, 2.0 * u)
		_text("设置", Vector2(p.get_center().x, p.position.y + 36.0 * u), 34.0 * u)
		_btn(_ai_rect(), "敌人AI:开" if ai_enabled else "敌人AI:关", ai_enabled)
		_text("画质", Vector2(p.get_center().x, p.position.y + 86.0 * u), 22.0 * u, Color(0.8, 0.8, 0.8))
		var qn := ["低", "中", "高"]
		for i in range(3):
			_btn(_q_rect(i), qn[i], i == quality)
		_text("视角灵敏度", Vector2(p.position.x + 225.0 * u, p.position.y + 180.0 * u), 22.0 * u, Color(0.8, 0.8, 0.8))
		_btn(_sens_minus_rect(), "-", false)
		_btn(_sens_plus_rect(), "+", false)
		_text("x%.1f" % (look_sens / 0.0045), Vector2(p.position.x + 225.0 * u, p.position.y + 226.0 * u), 30.0 * u)
		_text("音量", Vector2(p.position.x + 635.0 * u, p.position.y + 180.0 * u), 22.0 * u, Color(0.8, 0.8, 0.8))
		_btn(_vol_minus_rect(), "-", false)
		_btn(_vol_plus_rect(), "+", false)
		_text("%d%%" % int(round(volume * 100.0)), Vector2(p.position.x + 635.0 * u, p.position.y + 226.0 * u), 30.0 * u)
		_text("选择地图(会重新载入)", Vector2(p.get_center().x, p.position.y + 274.0 * u), 22.0 * u, Color(0.8, 0.8, 0.8))
		for i in range(MAP_NAMES.size()):
			_btn(_m_rect(i), MAP_NAMES[i], i == map_id)
		_btn(_reset_rect(), "重置当前地图", false)
		_btn(_close_rect(), "关闭", false)
		_text("提示:摇杆推到最边缘会自动冲刺", Vector2(p.get_center().x, p.position.y + 500.0 * u), 18.0 * u, Color(0.7, 0.7, 0.7))
