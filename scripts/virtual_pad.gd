extends Control
class_name VirtualPad

## Minimal ergonomic two-zone control deck:
## Left half: floating neon circular joystick (snaps to thumb landing spot).
## Right side: large glowing circular Special (必杀) button with 360° radial charge arc.
## Shooting is always-on auto-fire whenever an enemy is locked!

signal controls_changed(move: Vector2, fire: bool, special: bool)

var move_vec: Vector2 = Vector2.ZERO
var fire_held: bool = false
var _special_queue: bool = false

var _joy_touch: int = -1
var _special_touch: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _rest_joy_pos: Vector2 = Vector2(124, 134)
var _active_joy_pos: Vector2 = Vector2(124, 134)
var _joy_knob: Vector2 = Vector2.ZERO
var _max_radius: float = 78.0
var _kb_special_prev: bool = false
var _special_ready: bool = false
var _special_ratio: float = 0.0
var _time: float = 0.0

@onready var joy_base: Control = $JoyBase
@onready var joy_knob: Control = $JoyBase/Knob
@onready var btn_fire: Control = $BtnFire
@onready var btn_special: Control = $BtnSpecial
@onready var fire_label: Label = $BtnFire/Label
@onready var special_label: Label = $BtnSpecial/Label
@onready var special_fill: ColorRect = $BtnSpecial/Fill


func _ready() -> void:
	_joy_center = joy_base.size * 0.5
	joy_knob.position = _joy_center - joy_knob.size * 0.5
	# Manual fire button removed: always-on auto-fire keeps the deck super clean.
	btn_fire.visible = false
	for c in [joy_base, joy_knob, btn_fire, btn_special, fire_label, special_label, special_fill]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_circular_styles()
	resized.connect(_layout_controls)
	_layout_controls()


func _apply_circular_styles() -> void:
	var empty := StyleBoxEmpty.new()
	for p in [joy_base, joy_knob, btn_fire, btn_special]:
		if p is Panel:
			(p as Panel).add_theme_stylebox_override("panel", empty)
			p.modulate = Color.WHITE
	special_fill.visible = false
	btn_special.size = Vector2(148, 148)
	special_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	special_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_label(special_label, 24, UiTheme.TEXT_PRIMARY, true, true)
	_refresh_special_visual()


func _layout_controls() -> void:
	var w := size.x if size.x > 100.0 else 720.0
	var h := size.y if size.y > 100.0 else 252.0
	var cy := h * 0.50
	joy_base.position = Vector2(44.0, cy - joy_base.size.y * 0.5)
	_rest_joy_pos = joy_base.position + _joy_center
	if _joy_touch < 0:
		_active_joy_pos = _rest_joy_pos
	btn_special.size = Vector2(148.0, 148.0)
	btn_special.position = Vector2(w - 196.0, cy - btn_special.size.y * 0.5)
	queue_redraw()


func set_special_charge(ratio: float, ready: bool) -> void:
	_special_ratio = clampf(ratio, 0.0, 1.0)
	special_fill.anchor_top = 1.0 - _special_ratio
	_special_ready = ready
	_refresh_special_visual()
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _joy_touch < 0:
		_active_joy_pos = _active_joy_pos.lerp(_rest_joy_pos, minf(1.0, delta * 14.0))
	var k := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	)
	if k.length() > 0.01 and _joy_touch < 0:
		move_vec = k.limit_length(1.0)
		_set_knob(move_vec * _max_radius)
	elif _joy_touch < 0 and move_vec.length() > 0.0:
		move_vec = Vector2.ZERO
		_set_knob(Vector2.ZERO)

	# Auto-fire handles combat; Space/J still work on desktop for manual override.
	var fire := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J)
	var special_key := Input.is_key_pressed(KEY_K) or Input.is_key_pressed(KEY_SHIFT)
	var special := _special_queue
	if special_key and not _kb_special_prev:
		special = true
	_kb_special_prev = special_key
	_special_queue = false
	_refresh_special_visual()
	controls_changed.emit(move_vec, fire, special)
	queue_redraw()


func _draw() -> void:
	# Subtle cyber deck horizon divider
	draw_line(Vector2(28, 4), Vector2(size.x - 28, 4), Color(1.0, 0.52, 0.22, 0.22), 1.5)
	draw_line(Vector2(size.x * 0.35, 4), Vector2(size.x * 0.65, 4), Color(1.0, 0.72, 0.30, 0.45), 2.0)

	# 1. Floating neon circular joystick
	var jc := _active_joy_pos
	var jr := minf(joy_base.size.x, joy_base.size.y) * 0.5
	var joy_active := _joy_touch >= 0 or move_vec.length() > 0.05
	draw_circle(jc, jr + 6.0, Color(1.0, 0.50, 0.18, 0.08 if joy_active else 0.03))
	draw_circle(jc, jr, Color(0.09, 0.085, 0.15, 0.78 if joy_active else 0.56))
	draw_arc(jc, jr, 0.0, TAU, 52, Color(1.0, 0.58, 0.25, 0.78 if joy_active else 0.34), 2.4, true)
	draw_arc(jc, jr * 0.48, 0.0, TAU, 32, Color(1.0, 0.58, 0.25, 0.16), 1.2, true)
	# Subtle 4-way directional ticks
	for k in 4:
		var a := k * PI * 0.5
		var d := Vector2(cos(a), sin(a))
		draw_line(jc + d * (jr - 10.0), jc + d * (jr - 3.0), Color(1.0, 0.72, 0.36, 0.45 if joy_active else 0.22), 2.0)
	var kc := jc + _joy_knob
	draw_circle(kc, 34.0, Color(1.0, 0.52, 0.18, 0.32 if joy_active else 0.14))
	draw_circle(kc, 26.0, Color(1.0, 0.60, 0.24, 0.95 if joy_active else 0.72))
	draw_circle(kc, 10.0, Color(1.0, 0.96, 0.80, 0.88))

	# 2. Large glowing circular Special (必杀) button with 360° charge arc
	var sc := btn_special.position + btn_special.size * 0.5
	var sr := minf(btn_special.size.x, btn_special.size.y) * 0.5
	var pulse := 1.0 + (0.055 * sin(_time * 8.5) if _special_ready else 0.0)
	var pressed_scale := 0.95 if _special_touch >= 0 else 1.0
	var eff_r := sr * pulse * pressed_scale
	if _special_ready:
		draw_circle(sc, eff_r + 14.0, Color(1.0, 0.76, 0.22, 0.22 + 0.10 * sin(_time * 8.5)))
		draw_arc(sc, eff_r + 8.0, _time * 1.8, _time * 1.8 + PI * 0.75, 24, Color(1.0, 0.88, 0.38, 0.7), 2.2, true)
		draw_arc(sc, eff_r + 8.0, _time * 1.8 + PI, _time * 1.8 + PI * 1.75, 24, Color(1.0, 0.88, 0.38, 0.7), 2.2, true)
	draw_circle(sc, eff_r, Color(0.98, 0.64, 0.16, 0.90) if _special_ready else Color(0.11, 0.10, 0.18, 0.86))
	draw_circle(sc, eff_r * 0.82, Color(1.0, 0.78, 0.28, 0.24) if _special_ready else Color(0.16, 0.14, 0.24, 0.55))
	draw_arc(sc, eff_r, 0.0, TAU, 52, Color(1.0, 0.78, 0.28, 0.24), 4.0, true)
	if _special_ratio > 0.005:
		var start_a := -PI * 0.5
		var end_a := start_a + TAU * _special_ratio
		draw_arc(sc, eff_r, start_a, end_a, 52, Color(1.0, 0.90, 0.38, 1.0), 6.0 if _special_ready else 4.5, true)


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var local := _to_local(st.position)
		var used := false
		if st.pressed:
			used = _on_touch_pressed(st.index, local)
		else:
			used = _on_touch_released(st.index)
		if used:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch:
			_update_joy(_to_local(sd.position))
			get_viewport().set_input_as_handled()


func _to_local(viewport_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_pos


func _on_touch_pressed(index: int, local: Vector2) -> bool:
	if index == _joy_touch or index == _special_touch:
		return true
	if _in_control(btn_special, local) and _special_touch < 0:
		_special_touch = index
		_special_queue = true
		return true
	if _in_move_zone(local) and _joy_touch < 0:
		_joy_touch = index
		var max_x := maxf(210.0, size.x * 0.46)
		var max_y := maxf(140.0, size.y - 60.0)
		_active_joy_pos = Vector2(
			clampf(local.x, 76.0, max_x),
			clampf(local.y, 72.0, max_y)
		)
		_update_joy(local)
		return true
	return false


func _on_touch_released(index: int) -> bool:
	var used := false
	if index == _joy_touch:
		_joy_touch = -1
		move_vec = Vector2.ZERO
		_set_knob(Vector2.ZERO)
		used = true
	if index == _special_touch:
		_special_touch = -1
		used = true
	return used


func debug_apply_touch(index: int, pressed: bool, local: Vector2) -> void:
	if pressed:
		_on_touch_pressed(index, local)
	else:
		_on_touch_released(index)


func debug_apply_drag(index: int, local: Vector2) -> void:
	if index == _joy_touch:
		_update_joy(local)


func _refresh_special_visual() -> void:
	if not is_node_ready():
		return
	if _special_ready:
		special_label.text = "烈焰\n释放!"
		special_label.add_theme_font_size_override("font_size", 24)
		special_label.add_theme_color_override("font_color", Color(0.10, 0.05, 0.02, 1.0))
	else:
		var pct := int(round(_special_ratio * 100.0))
		special_label.text = "必杀\n%d%%" % pct
		special_label.add_theme_font_size_override("font_size", 21)
		special_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80, 0.88))


func _set_knob(rel: Vector2) -> void:
	_joy_knob = rel.limit_length(_max_radius)
	joy_knob.position = _joy_center + _joy_knob - joy_knob.size * 0.5


func _in_joy(local: Vector2) -> bool:
	return local.distance_to(_rest_joy_pos) <= _max_radius + 48.0


func _in_move_zone(local: Vector2) -> bool:
	if _in_joy(local):
		return true
	var r := Rect2(Vector2.ZERO, size)
	if not r.has_point(local):
		return false
	return local.x < size.x * 0.56


func _in_control(c: Control, local: Vector2) -> bool:
	return Rect2(c.position, c.size).grow(28.0).has_point(local)


func _update_joy(local: Vector2) -> void:
	var rel := local - _active_joy_pos
	_set_knob(rel)
	move_vec = (_joy_knob / _max_radius).limit_length(1.0)
