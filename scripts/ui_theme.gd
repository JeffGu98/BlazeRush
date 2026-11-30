extends RefCounted
class_name UiTheme

## Centralized Cyber-Forge Neon UI design tokens, typography, and stylers.

const BG_DEEP := Color(0.045, 0.04, 0.085, 0.94)
const BG_CARD := Color(0.095, 0.088, 0.165, 0.94)
const BG_CARD_ALT := Color(0.13, 0.115, 0.215, 0.95)
const BG_DIM := Color(0.025, 0.02, 0.055, 0.80)

const ACCENT_BLAZE := Color(1.0, 0.48, 0.18, 1.0)
const ACCENT_GOLD := Color(1.0, 0.84, 0.32, 1.0)
const ACCENT_CYAN := Color(0.30, 0.88, 1.0, 1.0)
const ACCENT_RED := Color(1.0, 0.28, 0.36, 1.0)
const ACCENT_GREEN := Color(0.28, 0.95, 0.56, 1.0)

const TEXT_PRIMARY := Color(0.96, 0.95, 0.98, 1.0)
const TEXT_SECONDARY := Color(0.72, 0.74, 0.86, 1.0)
const TEXT_MUTED := Color(0.52, 0.54, 0.66, 1.0)

static var _font_regular: Font = null
static var _font_bold: Font = null


static func font_regular() -> Font:
	if _font_regular == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"PingFang SC", "Noto Sans CJK SC", "HarmonyOS Sans SC", "MiSans", "Noto Sans SC", "Roboto", "Helvetica Neue"
		])
		f.font_weight = 400
		_font_regular = f
	return _font_regular


static func font_bold() -> Font:
	if _font_bold == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"PingFang SC", "Noto Sans CJK SC", "HarmonyOS Sans SC", "MiSans", "Noto Sans SC", "Roboto", "Helvetica Neue"
		])
		f.font_weight = 700
		_font_bold = f
	return _font_bold


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_regular()
	t.default_font_size = 18
	return t


static func make_glass_box(
	bg: Color = BG_CARD,
	border: Color = Color(1.0, 0.52, 0.22, 0.34),
	radius: int = 16,
	border_w: int = 1,
	shadow: int = 10
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	box.set_border_width_all(border_w)
	box.border_color = border
	if shadow > 0:
		box.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0, 4)
	return box


static func style_primary_button(btn: Button, accent: Color = ACCENT_BLAZE, radius: int = 18) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_color_override("font_color", Color(0.08, 0.04, 0.02, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.08, 0.04, 0.02, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.04, 0.02, 1.0))
	for st in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		var c := accent.lightened(0.10) if st == "hover" else (accent.darkened(0.12) if st == "pressed" else accent)
		box.bg_color = c
		box.set_corner_radius_all(radius)
		box.set_border_width_all(2)
		box.border_color = accent.lightened(0.36)
		box.shadow_color = Color(accent.r, accent.g, accent.b, 0.35)
		box.shadow_size = 14 if st != "pressed" else 6
		box.shadow_offset = Vector2(0, 4 if st != "pressed" else 2)
		btn.add_theme_stylebox_override(st, box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func style_secondary_button(
	btn: Button,
	bg: Color = BG_CARD_ALT,
	border: Color = Color(0.62, 0.66, 0.85, 0.38),
	radius: int = 14
) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", TEXT_SECONDARY)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		var c := bg.lightened(0.08) if st == "hover" else (bg.darkened(0.12) if st == "pressed" else (bg.darkened(0.25) if st == "disabled" else bg))
		box.bg_color = c
		box.set_corner_radius_all(radius)
		box.set_border_width_all(1)
		box.border_color = border.lightened(0.2) if st == "hover" else (Color(border.r, border.g, border.b, 0.2) if st == "disabled" else border)
		btn.add_theme_stylebox_override(st, box)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func style_label(lbl: Label, size: int, color: Color = TEXT_PRIMARY, bold: bool = false, shadow: bool = false) -> void:
	lbl.add_theme_font_override("font", font_bold() if bold else font_regular())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	if shadow:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 2)


static func upgrade_glyph(id: String) -> String:
	match id:
		"multishot": return "✦"
		"fire_rate": return "»"
		"damage": return "◆"
		"pierce": return "➤"
		"ricochet": return "⚡"
		"crit": return "★"
		"speed": return "▲"
		"charge": return "◎"
		"nova_plus": return "☀"
		"shield": return "◈"
		"vitality": return "♥"
		"vampire": return "❖"
		_: return "＋"


class ShipPreview extends Control:
	## Vector fighter silhouette preview drawn inside Title Hangar cards.
	var ship_id: String = "vanguard"
	var ship_color: Color = ACCENT_BLAZE
	var selected: bool = false

	func setup(p_id: String, p_color: Color, p_selected: bool) -> void:
		ship_id = p_id
		ship_color = p_color
		selected = p_selected
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s := 1.08 if selected else 0.92
		draw_circle(c, 24.0 * s, Color(ship_color.r, ship_color.g, ship_color.b, 0.22 if selected else 0.10))
		if selected:
			draw_arc(c, 25.0 * s, 0.0, TAU, 32, Color(ship_color.r, ship_color.g, ship_color.b, 0.55), 1.6, true)
		var pts := _poly_for(ship_id)
		var xformed := PackedVector2Array()
		for p in pts:
			xformed.append(c + p * s)
		draw_colored_polygon(xformed, ship_color if selected else ship_color.darkened(0.22))
		draw_circle(c + Vector2(0, -3.0 * s), 3.6 * s, Color(1.0, 0.96, 0.82, 0.95))

	func _poly_for(id: String) -> PackedVector2Array:
		match id:
			"storm":
				return PackedVector2Array([
					Vector2(0, -14), Vector2(10, -17), Vector2(15, 9),
					Vector2(5, 11), Vector2(0, 5), Vector2(-5, 11),
					Vector2(-15, 9), Vector2(-10, -17)
				])
			"starcore":
				return PackedVector2Array([
					Vector2(0, -20), Vector2(6, -12), Vector2(15, 3),
					Vector2(12, 13), Vector2(0, 8), Vector2(-12, 13),
					Vector2(-15, 3), Vector2(-6, -12)
				])
			_:
				return PackedVector2Array([
					Vector2(0, -17), Vector2(13, 12), Vector2(0, 6), Vector2(-13, 12)
				])


class HpMeter extends Control:
	## Segmented glowing HP cells + cyan shield diamonds.
	var hp: int = 5
	var max_hp: int = 5
	var shield: int = 0

	func set_values(p_hp: int, p_max: int, p_shield: int) -> void:
		hp = clampi(p_hp, 0, maxi(p_max, 1))
		max_hp = maxi(p_max, 1)
		shield = maxi(p_shield, 0)
		queue_redraw()

	func _draw() -> void:
		var gap := 5.0
		var cell_h := 14.0
		var y := (size.y - cell_h) * 0.5
		var avail_w := minf(size.x - float(shield) * 20.0, 210.0)
		var cell_w := clampf((avail_w - gap * float(max_hp - 1)) / float(max_hp), 14.0, 32.0)
		var x := 0.0
		for i in max_hp:
			var r := Rect2(x, y, cell_w, cell_h)
			if i < hp:
				var col := ACCENT_RED if hp <= 2 else Color(1.0, 0.36, 0.34, 0.96)
				draw_rect(r.grow(1.2), Color(col.r, col.g, col.b, 0.25))
				draw_rect(r, col)
				draw_rect(Rect2(x + 2.0, y + 2.0, maxf(2.0, cell_w - 4.0), 3.0), Color(1.0, 0.85, 0.82, 0.48))
			else:
				draw_rect(r, Color(0.16, 0.14, 0.22, 0.85))
				draw_rect(r, Color(0.42, 0.38, 0.52, 0.4), false, 1.0)
			x += cell_w + gap
		x += 4.0
		for _s in shield:
			var sc := Vector2(x + 7.0, size.y * 0.5)
			var pts := PackedVector2Array([
				sc + Vector2(0, -8), sc + Vector2(7, 0), sc + Vector2(0, 8), sc + Vector2(-7, 0)
			])
			draw_circle(sc, 10.0, Color(0.30, 0.88, 1.0, 0.22))
			draw_colored_polygon(pts, ACCENT_CYAN)
			x += 18.0


class FlameEmblem extends Control:
	## Minimal geometric neon flame emblem for the Title hero header.
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var pulse := 1.0 + 0.05 * sin(_t * 3.5)
		draw_circle(c, 34.0 * pulse, Color(1.0, 0.45, 0.15, 0.14))
		draw_arc(c, 30.0, 0.0, TAU, 40, Color(1.0, 0.55, 0.20, 0.42), 1.8, true)
		var outer := PackedVector2Array([
			c + Vector2(0, -24) * pulse,
			c + Vector2(18, 12) * pulse,
			c + Vector2(0, 4) * pulse,
			c + Vector2(-18, 12) * pulse,
		])
		draw_colored_polygon(outer, ACCENT_BLAZE)
		var inner := PackedVector2Array([
			c + Vector2(0, -14) * pulse,
			c + Vector2(9, 7) * pulse,
			c + Vector2(0, 2) * pulse,
			c + Vector2(-9, 7) * pulse,
		])
		draw_colored_polygon(inner, ACCENT_GOLD)
