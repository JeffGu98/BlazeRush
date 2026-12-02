extends CharacterBody2D
class_name Enemy

enum Kind { CHASER, SHOOTER, BRUISER, DASHER, SPLITTER, MINI, BOMBER, BOSS, BOSS_TWIN, BOSS_ARBITER }

signal killed(enemy: Enemy, points: int)
signal boss_hp_changed(enemy: Enemy, hp: int, max_hp: int)
signal split_requested(pos: Vector2, count: int)
signal blast_armed(pos: Vector2, radius: float, duration: float)
signal boss_enraged(enemy: Enemy)

const BULLET_SCENE: PackedScene = preload("res://scenes/bullet.tscn")

var kind: Kind = Kind.CHASER
var hp: int = 2
var max_hp: int = 2
var speed: float = 160.0
var points: int = 100
var alive: bool = true
var enraged: bool = false
var is_elite: bool = false
var wave_num: int = 1
var bullet_speed_mult: float = 1.0
var arena_rect: Rect2 = Rect2()
var player: Node2D

var _flash: float = 0.0
var _knock: Vector2 = Vector2.ZERO
var _shoot_cd: float = 1.0
var _pulse: float = 0.0
var _spawn_t: float = 0.0
var _telegraph: float = 0.0
var _telegraph_dir: Vector2 = Vector2.RIGHT
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _boss_phase_cd: float = 1.25
var _boss_pattern: int = 0
var _spiral_shots_left: int = 0
var _spiral_cd: float = 0.0
var _spiral_angle: float = 0.0
var _contact_radius: float = 26.0
var _radius: float = 14.0
var _core_col: Color = Color(0.95, 0.25, 0.3)

@onready var body: Polygon2D = $Body
@onready var ring: Polygon2D = $Ring
@onready var col_shape: CollisionShape2D = $CollisionShape2D


static func is_boss_kind(k: int) -> bool:
	return k == Kind.BOSS or k == Kind.BOSS_TWIN or k == Kind.BOSS_ARBITER


func setup(
	k: Kind,
	pos: Vector2,
	p: Node2D,
	rect: Rect2,
	wave: int,
	diff_id: String = "overclock",
	elite: bool = false
) -> void:
	kind = k
	global_position = pos
	player = p
	arena_rect = rect
	wave_num = wave
	is_elite = elite and not is_boss_kind(k) and k != Kind.MINI
	alive = true
	enraged = false
	_pulse = randf() * TAU
	_spawn_t = 0.0
	_telegraph = 0.0
	_dash_timer = 0.0
	_spiral_shots_left = 0
	scale = Vector2(0.2, 0.2)

	var diff := Difficulty.get_tier(diff_id)
	var hp_m := float(diff["enemy_hp_mult"])
	var spd_m := float(diff["enemy_speed_mult"])
	var b_hp_m := float(diff["boss_hp_mult"])
	bullet_speed_mult = float(diff["bullet_speed_mult"])

	match kind:
		Kind.CHASER:
			max_hp = int(round((2.0 + float(wave) * 0.55) * hp_m))
			speed = (172.0 + minf(float(wave) * 8.0, 115.0)) * spd_m
			points = 100
			_radius = 14.0
			_contact_radius = 25.0
			_core_col = Color(1.0, 0.28, 0.32)
			body.color = _core_col
			ring.color = Color(1.0, 0.42, 0.45, 0.26)
			_set_dart_poly()
		Kind.SHOOTER:
			max_hp = int(round((3.0 + float(wave) * 0.45) * hp_m))
			speed = (118.0 + minf(float(wave) * 4.0, 72.0)) * spd_m
			points = 160
			_radius = 14.5
			_contact_radius = 25.0
			_core_col = Color(0.72, 0.36, 1.0)
			body.color = _core_col
			ring.color = Color(0.82, 0.48, 1.0, 0.26)
			_set_poly(5, _radius)
			_shoot_cd = randf_range(0.55, 1.05)
		Kind.BRUISER:
			max_hp = int(round((9.0 + float(wave) * 1.35) * hp_m))
			speed = (98.0 + minf(float(wave) * 3.5, 58.0)) * spd_m
			points = 280
			_radius = 21.0
			_contact_radius = 34.0
			_core_col = Color(1.0, 0.72, 0.18)
			body.color = _core_col
			ring.color = Color(1.0, 0.85, 0.32, 0.26)
			_set_poly(6, _radius)
			_set_collision_radius(21.0)
			_shoot_cd = randf_range(2.4, 3.2)
		Kind.DASHER:
			max_hp = int(round((4.0 + float(wave) * 0.55) * hp_m))
			speed = (145.0 + minf(float(wave) * 4.8, 78.0)) * spd_m
			points = 190
			_radius = 15.0
			_contact_radius = 26.0
			_core_col = Color(1.0, 0.22, 0.68)
			body.color = _core_col
			ring.color = Color(1.0, 0.38, 0.78, 0.28)
			_set_diamond_poly(_radius)
			_shoot_cd = randf_range(0.85, 1.35)
		Kind.SPLITTER:
			max_hp = int(round((5.0 + float(wave) * 0.75) * hp_m))
			speed = (112.0 + minf(float(wave) * 3.5, 58.0)) * spd_m
			points = 210
			_radius = 17.0
			_contact_radius = 28.0
			_core_col = Color(0.24, 0.88, 1.0)
			body.color = _core_col
			ring.color = Color(0.42, 0.94, 1.0, 0.26)
			_set_poly(8, _radius)
			_set_collision_radius(17.0)
		Kind.MINI:
			max_hp = maxi(1, int(round((1.5 + float(wave) * 0.2) * hp_m)))
			speed = (205.0 + minf(float(wave) * 5.0, 90.0)) * spd_m
			points = 65
			_radius = 9.5
			_contact_radius = 20.0
			_core_col = Color(0.45, 0.95, 1.0)
			body.color = _core_col
			ring.color = Color(0.55, 0.98, 1.0, 0.28)
			_set_poly(3, _radius)
			_set_collision_radius(10.0)
		Kind.BOMBER:
			max_hp = int(round((4.0 + float(wave) * 0.6) * hp_m))
			speed = (158.0 + minf(float(wave) * 5.5, 92.0)) * spd_m
			points = 220
			_radius = 16.0
			_contact_radius = 28.0
			_core_col = Color(1.0, 0.42, 0.14)
			body.color = _core_col
			ring.color = Color(1.0, 0.24, 0.18, 0.36)
			_set_star_poly(6, 17.0, 11.0)
			_set_collision_radius(16.0)
		Kind.BOSS:
			var tier := maxi(1, int(wave / 5))
			max_hp = int(round((140.0 + float(tier - 1) * 95.0) * b_hp_m))
			speed = (108.0 + float(tier - 1) * 10.0) * spd_m
			points = 1500 + (tier - 1) * 500
			_radius = 34.0
			_contact_radius = 46.0
			_core_col = Color(1.0, 0.34, 0.2)
			body.color = _core_col
			ring.color = Color(1.0, 0.76, 0.24, 0.36)
			_set_star_poly(8, 36.0, 22.0)
			_set_collision_radius(32.0)
			_boss_phase_cd = 1.05
		Kind.BOSS_TWIN:
			var tier2 := maxi(1, int(wave / 5))
			max_hp = int(round((105.0 + float(tier2 - 1) * 65.0) * b_hp_m))
			speed = (138.0 + float(tier2 - 1) * 10.0) * spd_m
			points = 1000 + (tier2 - 1) * 350
			_radius = 27.0
			_contact_radius = 38.0
			_core_col = Color(0.28, 0.86, 1.0)
			body.color = _core_col
			ring.color = Color(1.0, 0.32, 0.78, 0.38)
			_set_diamond_poly(28.0)
			_set_collision_radius(26.0)
			_boss_phase_cd = randf_range(0.85, 1.25)
		Kind.BOSS_ARBITER:
			var tier3 := maxi(1, int(wave / 5))
			max_hp = int(round((215.0 + float(tier3 - 1) * 125.0) * b_hp_m))
			speed = (92.0 + float(tier3 - 1) * 8.0) * spd_m
			points = 2000 + (tier3 - 1) * 600
			_radius = 36.0
			_contact_radius = 48.0
			_core_col = Color(0.76, 0.32, 1.0)
			body.color = _core_col
			ring.color = Color(1.0, 0.82, 0.28, 0.40)
			_set_star_poly(12, 38.0, 26.0)
			_set_collision_radius(34.0)
			_boss_phase_cd = 1.10

	if is_elite:
		max_hp = maxi(max_hp + 2, int(round(float(max_hp) * 1.8)))
		speed *= 1.22
		points = int(round(float(points) * 1.65))
		ring.color = Color(1.0, 0.84, 0.26, 0.48)

	max_hp = maxi(max_hp, 1)
	hp = max_hp
	add_to_group("enemies")
	if is_boss_kind(kind):
		boss_hp_changed.emit(self, hp, max_hp)


func enrage() -> void:
	if enraged or not alive:
		return
	enraged = true
	speed *= 1.32
	_core_col = Color(1.0, 0.22, 0.38)
	body.color = _core_col
	ring.color = Color(1.0, 0.82, 0.25, 0.55)
	_boss_phase_cd = minf(_boss_phase_cd, 0.55)
	boss_enraged.emit(self)
	queue_redraw()


func _set_collision_radius(r: float) -> void:
	if col_shape != null and col_shape.shape is CircleShape2D:
		var dup := (col_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		dup.radius = r
		col_shape.shape = dup


func _set_poly(sides: int, radius: float = 14.0) -> void:
	var pts := PackedVector2Array()
	var rpts := PackedVector2Array()
	for i in sides:
		var a := -PI * 0.5 + TAU * float(i) / float(sides)
		pts.append(Vector2(cos(a), sin(a)) * radius)
		rpts.append(Vector2(cos(a), sin(a)) * (radius + 6.5))
	body.polygon = pts
	ring.polygon = rpts


func _set_dart_poly() -> void:
	body.polygon = PackedVector2Array([
		Vector2(16, 0), Vector2(-11, 11), Vector2(-6, 0), Vector2(-11, -11)
	])
	ring.polygon = PackedVector2Array([
		Vector2(21, 0), Vector2(-15, 15), Vector2(-8, 0), Vector2(-15, -15)
	])


func _set_diamond_poly(r: float) -> void:
	body.polygon = PackedVector2Array([
		Vector2(r * 1.25, 0), Vector2(0, r * 0.85), Vector2(-r * 1.15, 0), Vector2(0, -r * 0.85)
	])
	var rr := r + 5.5
	ring.polygon = PackedVector2Array([
		Vector2(rr * 1.25, 0), Vector2(0, rr * 0.85), Vector2(-rr * 1.15, 0), Vector2(0, -rr * 0.85)
	])


func _set_star_poly(points_count: int, outer_r: float, inner_r: float) -> void:
	var pts := PackedVector2Array()
	var rpts := PackedVector2Array()
	var total := points_count * 2
	for i in total:
		var a := -PI * 0.5 + TAU * float(i) / float(total)
		var r := outer_r if i % 2 == 0 else inner_r
		pts.append(Vector2(cos(a), sin(a)) * r)
		rpts.append(Vector2(cos(a), sin(a)) * (r + 9.0))
	body.polygon = pts
	ring.polygon = rpts


func _lead_dir(fallback_dir: Vector2, proj_speed: float) -> Vector2:
	if not is_instance_valid(player) or not (player is CharacterBody2D):
		return fallback_dir
	var pvel: Vector2 = (player as CharacterBody2D).velocity
	var dist := global_position.distance_to(player.global_position)
	var lead_t := clampf(dist / maxf(proj_speed, 100.0) * 0.42, 0.0, 0.45)
	var predicted := player.global_position + pvel * lead_t
	var d := predicted - global_position
	return d.normalized() if d.length_squared() > 1.0 else fallback_dir


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _spawn_t < 0.16:
		_spawn_t = minf(0.16, _spawn_t + delta)
		var target_s := 1.18 if is_elite else 1.0
		var s := lerpf(0.2, target_s, _spawn_t / 0.16)
		scale = Vector2(s, s)
	_flash = maxf(0.0, _flash - delta)
	_pulse += delta * (11.0 if (enraged or kind == Kind.BOMBER) else 7.0)
	if _flash > 0.0:
		modulate = Color(3.0, 2.3, 1.6)
	else:
		modulate = Color.WHITE
		ring.scale = Vector2.ONE * (1.0 + (0.16 if enraged else 0.09) * sin(_pulse))

	if not is_instance_valid(player) or player.get("alive") == false:
		velocity = _knock
		_knock = _knock.move_toward(Vector2.ZERO, 1200.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist := to_p.length()
	var dir := to_p.normalized() if dist > 1.0 else Vector2.RIGHT

	match kind:
		Kind.CHASER, Kind.MINI:
			body.rotation = dir.angle()
			ring.rotation = dir.angle()
			velocity = dir * speed + _knock
		Kind.BOMBER:
			body.rotation += delta * 3.8
			ring.rotation -= delta * 3.2
			velocity = dir * speed + _knock
			# Proximity fuse: arm blast and self-destruct if player lets it get close!
			if dist < 72.0:
				_die()
				return
		Kind.SHOOTER:
			ring.rotation += delta * 1.6
			if _telegraph > 0.0:
				_telegraph -= delta
				velocity = _knock * 0.3
				if _telegraph <= 0.0:
					var bspd := 325.0 * bullet_speed_mult
					if wave_num >= 4 or is_elite:
						for off in [-0.18, 0.0, 0.18]:
							_fire_at(_telegraph_dir.rotated(off), bspd)
					elif wave_num >= 2:
						for off in [-0.11, 0.11]:
							_fire_at(_telegraph_dir.rotated(off), bspd)
					else:
						_fire_at(_telegraph_dir, bspd)
			else:
				var desired := dir
				if dist < 175.0:
					desired = -dir
				elif dist > 300.0:
					desired = dir
				else:
					desired = Vector2(-dir.y, dir.x)
				velocity = desired * speed + _knock
				_shoot_cd -= delta
				if _shoot_cd <= 0.0 and dist < 500.0:
					_shoot_cd = randf_range(0.95, 1.45) / maxf(bullet_speed_mult * 0.92, 0.85)
					_telegraph = 0.36
					_telegraph_dir = _lead_dir(dir, 325.0 * bullet_speed_mult) if wave_num >= 2 else dir
		Kind.BRUISER:
			body.rotation += delta * 0.75
			ring.rotation -= delta * 1.0
			velocity = dir * speed + _knock
			if wave_num >= 4 or is_elite:
				_shoot_cd -= delta
				if _shoot_cd <= 0.0 and dist < 380.0:
					_shoot_cd = randf_range(2.2, 2.9)
					var bspd := 250.0 * bullet_speed_mult
					for i in 4:
						var a := body.rotation + i * PI * 0.5
						_fire_at(Vector2(cos(a), sin(a)), bspd)
		Kind.SPLITTER:
			body.rotation -= delta * 1.6
			ring.rotation += delta * 2.2
			velocity = dir * speed + _knock
		Kind.DASHER:
			if _dash_timer > 0.0:
				_dash_timer -= delta
				velocity = _dash_dir * (620.0 * maxf(bullet_speed_mult * 0.95, 1.0))
			elif _telegraph > 0.0:
				_telegraph -= delta
				body.rotation = _telegraph_dir.angle()
				ring.rotation = _telegraph_dir.angle()
				velocity = Vector2.ZERO
				if _telegraph <= 0.0:
					_dash_dir = _telegraph_dir
					_dash_timer = 0.36
			else:
				body.rotation = dir.angle()
				ring.rotation = dir.angle()
				velocity = dir * speed + _knock
				_shoot_cd -= delta
				if _shoot_cd <= 0.0 and dist < 390.0 and dist > 75.0:
					_shoot_cd = randf_range(1.45, 2.0)
					_telegraph = 0.42
					_telegraph_dir = _lead_dir(dir, 600.0)
		Kind.BOSS:
			_process_boss_blaze(delta, dir, dist)
		Kind.BOSS_TWIN:
			_process_boss_twin(delta, dir, dist)
		Kind.BOSS_ARBITER:
			_process_boss_arbiter(delta, dir, dist)

	_knock = _knock.move_toward(Vector2.ZERO, 1250.0 * delta)
	move_and_slide()
	_clamp()

	if dist < _contact_radius:
		if player.has_method("take_damage"):
			var dmg := 2 if (kind == Kind.BRUISER or is_boss_kind(kind)) else 1
			player.take_damage(dmg, global_position)
			if not is_boss_kind(kind):
				_knock = -dir * 160.0
	queue_redraw()


func _process_boss_blaze(delta: float, dir: Vector2, dist: float) -> void:
	body.rotation += delta * (1.4 if enraged else 0.95)
	ring.rotation -= delta * (2.0 if enraged else 1.4)
	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * (560.0 if enraged else 480.0)
		return
	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector2.ZERO
		if _telegraph <= 0.0:
			var bspd := 320.0 * bullet_speed_mult
			match _boss_pattern:
				0:
					var offsets := [-0.36, -0.18, 0.0, 0.18, 0.36] if enraged else [-0.24, 0.0, 0.24]
					for off in offsets:
						_fire_at(_telegraph_dir.rotated(off), bspd)
				1:
					var count := 14 if enraged else 10
					var base := _pulse
					for i in count:
						var a := base + TAU * float(i) / float(count)
						_fire_at(Vector2(cos(a), sin(a)), 265.0 * bullet_speed_mult)
				_:
					_dash_dir = _telegraph_dir
					_dash_timer = 0.44
			_boss_pattern = (_boss_pattern + 1) % 3
			_boss_phase_cd = 0.95 if enraged else 1.35
		return

	var desired := dir if dist > 220.0 else Vector2(-dir.y, dir.x) * 0.75 + dir * 0.25
	velocity = desired.normalized() * speed
	_boss_phase_cd -= delta
	if _boss_phase_cd <= 0.0:
		_telegraph_dir = _lead_dir(dir, 360.0) if _boss_pattern == 0 else dir
		_telegraph = (0.48 if _boss_pattern == 2 else 0.38) if enraged else (0.56 if _boss_pattern == 2 else 0.44)


func _process_boss_twin(delta: float, dir: Vector2, dist: float) -> void:
	if _dash_timer > 0.0:
		_dash_timer -= delta
		body.rotation = _dash_dir.angle()
		ring.rotation = _dash_dir.angle()
		velocity = _dash_dir * (620.0 if enraged else 520.0)
		return
	if _telegraph > 0.0:
		_telegraph -= delta
		body.rotation = _telegraph_dir.angle()
		ring.rotation = _telegraph_dir.angle()
		velocity = Vector2.ZERO
		if _telegraph <= 0.0:
			if _boss_pattern == 0:
				var offsets := [-0.22, -0.07, 0.07, 0.22] if enraged else [-0.14, 0.0, 0.14]
				for off in offsets:
					_fire_at(_telegraph_dir.rotated(off), (365.0 if enraged else 325.0) * bullet_speed_mult)
			else:
				_dash_dir = _telegraph_dir
				_dash_timer = 0.42
			_boss_pattern = (_boss_pattern + 1) % 2
			_boss_phase_cd = 0.85 if enraged else 1.20
		return

	body.rotation = dir.angle()
	ring.rotation = dir.angle()
	var strafe := Vector2(-dir.y, dir.x)
	var desired := (dir * 0.45 + strafe * 0.9) if dist < 240.0 else dir
	velocity = desired.normalized() * speed
	_boss_phase_cd -= delta
	if _boss_phase_cd <= 0.0:
		_telegraph_dir = _lead_dir(dir, 360.0)
		_telegraph = 0.38 if enraged else 0.48


func _process_boss_arbiter(delta: float, dir: Vector2, dist: float) -> void:
	body.rotation += delta * (1.2 if enraged else 0.8)
	ring.rotation -= delta * (1.8 if enraged else 1.3)
	if _spiral_shots_left > 0:
		velocity = Vector2.ZERO
		_spiral_cd -= delta
		if _spiral_cd <= 0.0:
			_spiral_cd = 0.13 if enraged else 0.16
			_spiral_shots_left -= 1
			_spiral_angle += 0.30
			var spokes := 8 if enraged else 6
			for i in spokes:
				var a := _spiral_angle + TAU * float(i) / float(spokes)
				_fire_at(Vector2(cos(a), sin(a)), 260.0 * bullet_speed_mult)
		return

	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector2.ZERO
		if _telegraph <= 0.0:
			match _boss_pattern:
				0:
					_spiral_shots_left = 6 if enraged else 4
					_spiral_cd = 0.0
					_spiral_angle = dir.angle()
				1:
					var base := _telegraph_dir.angle()
					var arms := 6 if enraged else 4
					for k in arms:
						var a := base + k * TAU / float(arms)
						_fire_at(Vector2(cos(a), sin(a)), 355.0 * bullet_speed_mult)
						_fire_at(Vector2(cos(a + 0.07), sin(a + 0.07)), 320.0 * bullet_speed_mult)
				_:
					split_requested.emit(global_position, 3 if enraged else 2)
					var ring_n := 12 if enraged else 8
					for i in ring_n:
						var a := TAU * float(i) / float(ring_n)
						_fire_at(Vector2(cos(a), sin(a)), 250.0 * bullet_speed_mult)
			_boss_pattern = (_boss_pattern + 1) % 3
			_boss_phase_cd = 1.15 if enraged else 1.50
		return

	var desired := dir if dist > 250.0 else Vector2(-dir.y, dir.x)
	velocity = desired.normalized() * speed
	_boss_phase_cd -= delta
	if _boss_phase_cd <= 0.0:
		_telegraph_dir = dir
		_telegraph = 0.44 if enraged else 0.54


func _draw() -> void:
	# Elite golden crown halo
	if is_elite:
		draw_arc(Vector2.ZERO, _radius + 9.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.28, 0.85), 2.4, true)
		var cpts := PackedVector2Array([
			Vector2(-7, -_radius - 10), Vector2(-4, -_radius - 17), Vector2(0, -_radius - 12),
			Vector2(4, -_radius - 17), Vector2(7, -_radius - 10)
		])
		draw_colored_polygon(cpts, Color(1.0, 0.88, 0.32, 0.95))

	# Bomber volatile core pulse
	if kind == Kind.BOMBER:
		var pulse_r := _radius + 6.0 + 4.0 * sin(_pulse * 1.8)
		draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 24, Color(1.0, 0.35, 0.16, 0.65), 2.0, true)

	if _telegraph > 0.0:
		var is_dash := (kind == Kind.DASHER) or (kind == Kind.BOSS and _boss_pattern == 2) or (kind == Kind.BOSS_TWIN and _boss_pattern == 1)
		var warn_col := Color(1.0, 0.22, 0.42, 0.90) if is_dash else Color(0.95, 0.48, 1.0, 0.80)
		if (kind == Kind.BOSS and _boss_pattern == 1) or (kind == Kind.BOSS_ARBITER and _boss_pattern != 1):
			draw_arc(Vector2.ZERO, _radius + 14.0 + sin(_pulse * 4.0) * 4.0, 0.0, TAU, 36, Color(1.0, 0.78, 0.25, 0.92), 3.2, true)
		elif kind == Kind.BOSS_ARBITER and _boss_pattern == 1:
			var base := _telegraph_dir.angle()
			var arms := 6 if enraged else 4
			for k in arms:
				var a := base + k * TAU / float(arms)
				draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * 340.0, Color(1.0, 0.78, 0.28, 0.85), 3.0, true)
		else:
			var beam_len := 260.0 if kind == Kind.SHOOTER else 360.0
			draw_line(Vector2.ZERO, _telegraph_dir * beam_len, warn_col, 3.2 if is_dash else 2.2, true)
			draw_circle(Vector2.ZERO, _radius + 7.0, Color(warn_col.r, warn_col.g, warn_col.b, 0.22))
			if is_dash:
				var font := ThemeDB.fallback_font
				if font != null:
					draw_string(font, Vector2(-5, -_radius - 12.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.35, 0.45))

	if is_boss_kind(kind):
		draw_circle(Vector2.ZERO, 12.0 if kind != Kind.BOSS_TWIN else 9.0, Color(1.0, 0.92, 0.55, 0.92))
		if enraged:
			draw_arc(Vector2.ZERO, _radius + 11.0, 0.0, TAU, 32, Color(1.0, 0.26, 0.32, 0.88), 3.0, true)
	elif kind == Kind.BRUISER or kind == Kind.SPLITTER or kind == Kind.BOMBER:
		draw_circle(Vector2.ZERO, _radius * 0.36, Color(1, 0.92, 0.8, 0.55))

	if not is_boss_kind(kind) and hp < max_hp and (max_hp >= 3 or is_elite):
		var bw := maxf(_radius * 2.0, 30.0)
		var bh := 4.5
		var top_y := -_radius - (22.0 if is_elite else 13.0)
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5, top_y, bw, bh), Color(0.08, 0.06, 0.12, 0.85))
		draw_rect(Rect2(-bw * 0.5, top_y, bw * ratio, bh), Color(1.0, 0.85, 0.28) if is_elite else _core_col.lightened(0.15))


func _clamp() -> void:
	if arena_rect.size == Vector2.ZERO:
		return
	var pad := _radius + 4.0
	global_position.x = clampf(global_position.x, arena_rect.position.x + pad, arena_rect.end.x - pad)
	global_position.y = clampf(global_position.y, arena_rect.position.y + pad, arena_rect.end.y - pad)


func _fire_at(dir: Vector2, spd: float = 305.0) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var b: Bullet = BULLET_SCENE.instantiate()
	b.setup(global_position + dir * (_radius + 6.0), dir, false, 1, spd, 0, 0, false, arena_rect)
	parent.call_deferred("add_child", b)


func take_hit(damage: int, from_pos: Vector2, knock_force: float = 85.0, is_crit: bool = false) -> void:
	if not alive:
		return
	hp -= damage
	_flash = 0.09
	var away := (global_position - from_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	var resist := 0.0 if (is_boss_kind(kind) or _dash_timer > 0.0) else (0.20 if (kind == Kind.BRUISER or is_elite) else 0.72)
	_knock = away * knock_force * resist
	_play_sfx("hit", randf_range(1.08, 1.25) if is_crit else randf_range(0.85, 1.12), -3.5 if is_crit else -5.5)
	if is_boss_kind(kind):
		boss_hp_changed.emit(self, maxi(hp, 0), max_hp)
		# Phase 2 Enrage at <= 50% HP!
		if not enraged and hp > 0 and hp * 2 <= max_hp:
			enrage()
	var died := hp <= 0
	get_tree().call_group("game", "enemy_impact", global_position, away, died, kind == Kind.BRUISER or is_boss_kind(kind) or is_elite, damage, is_crit)
	if died:
		_die()


func _die() -> void:
	if not alive:
		return
	alive = false
	_play_sfx("die", 0.72 if is_boss_kind(kind) else randf_range(0.9, 1.18), -1.0 if is_boss_kind(kind) else -3.0)
	if kind == Kind.SPLITTER:
		split_requested.emit(global_position, 2)
	elif kind == Kind.BOMBER:
		blast_armed.emit(global_position, 96.0, 0.55)
	if is_elite:
		var bspd := 265.0 * bullet_speed_mult
		for i in 4:
			var a := PI * 0.25 + i * PI * 0.5
			_fire_at(Vector2(cos(a), sin(a)), bspd)
	killed.emit(self, points)
	queue_free()


func _play_sfx(key: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("play"):
		sfx.play(key, pitch, volume_db)
