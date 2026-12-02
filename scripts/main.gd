extends Node2D

enum State { TITLE, PLAYING, UPGRADE_CHOICE, WAVE_CLEAR, PAUSED, GAMEOVER }

const WAVE_BREAK := 0.90
const PAD_HEIGHT := 252.0
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")

var state: State = State.TITLE
var score: int = 0
var combo: int = 0
var max_combo: int = 0
var kills: int = 0
var graze_count: int = 0
var _vampire_counter: int = 0
var combo_timer: float = 0.0
var wave: int = 0
var arena: Rect2

var upgrades := UpgradeSystem.new()
var vfx: VfxLayer
var update_checker: UpdateChecker

var _wave_timer: float = 0.0
var _spawn_queue: Array[int] = []
var _pending_portals: Array[Dictionary] = []
var _burn_zones: Array[Dictionary] = []
var _pending_blasts: Array[Dictionary] = []
var _boss_hp_map: Dictionary = {}
var _spawn_cd: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _border_pulse: float = 0.0
var _hitstop_token: int = 0
var _move: Vector2 = Vector2.ZERO
var _fire: bool = false
var _special: bool = false
var _state_before_pause: State = State.PLAYING
var _current_choices: Array[Dictionary] = []
var _rerolls_left: int = 0
var _in_chain_lightning: bool = false
var _banner_tween: Tween
var _safe_top: float = 0.0
var _safe_bottom: float = 0.0

# Redesigned UI nodes
var _hud_bar: Panel
var _hp_meter: UiTheme.HpMeter
var _hp_text: Label
var _hud_score: Label
var _hud_wave: Label
var _combo_pill: Panel
var _combo_text: Label
var _combo_bar: ProgressBar
var _overdrive_pill: Panel
var _overdrive_text: Label
var _boss_box: Panel
var _boss_bar: ProgressBar
var _boss_label: Label
var _boss_hp_label: Label
var _banner_ribbon: Panel
var _banner_text: Label

var _title_top_bar: Control
var _title_hero: VBoxContainer
var _title_stat_vals: Array[Label] = []
var _title_toggles: Array[Button] = []
var _ship_buttons: Array[Button] = []
var _ship_previews: Array[UiTheme.ShipPreview] = []
var _ship_trait_panel: Panel
var _ship_trait_label: Label
var _diff_buttons: Array[Button] = []
var _diff_desc_label: Label
var _version_pill: Panel

var _upgrade_panel: Control
var _upgrade_stack: VBoxContainer
var _upgrade_eyebrow: Label
var _upgrade_heading: Label
var _upgrade_cards_box: VBoxContainer
var _upgrade_reroll_btn: Button
var _upgrade_build_label: Label

var _pause_card: Panel
var _pause_meta: Label
var _pause_toggles: Array[Button] = []
var _pause_build_label: Label

var _over_card: Panel
var _over_badge_pill: Panel
var _over_badge: Label
var _over_ship_sub: Label
var _over_stat_vals: Array[Label] = []
var _over_stat_subs: Array[Label] = []
var _over_build_label: Label
var _over_title_btn: Button

@onready var world: Node2D = $World
@onready var camera: Camera2D = $Camera
@onready var player: Player = $World/Player
@onready var arena_poly: Polygon2D = $World/Arena
@onready var arena_border: Line2D = $World/ArenaBorder
@onready var pad: VirtualPad = $UI/VirtualPad
@onready var hud: CanvasLayer = $UI
@onready var hud_root: Control = $UI/HUD
@onready var hp_bar: ProgressBar = $UI/HUD/HpBar
@onready var hp_tag: Label = $UI/HUD/HpTag
@onready var special_bar: ProgressBar = $UI/HUD/SpecialBar
@onready var sp_tag: Label = $UI/HUD/SpTag
@onready var score_label: Label = $UI/HUD/ScoreLabel
@onready var wave_label: Label = $UI/HUD/WaveLabel
@onready var combo_label: Label = $UI/HUD/ComboLabel
@onready var title_panel: Control = $UI/Title
@onready var over_panel: Control = $UI/GameOver
@onready var pause_panel: Control = $UI/Pause
@onready var banner: Label = $UI/Banner
@onready var flash: ColorRect = $UI/Flash
@onready var over_score: Label = $UI/GameOver/ScoreText
@onready var title_best: Label = $UI/Title/BestLabel
@onready var btn_start: Button = $UI/Title/StartBtn
@onready var btn_retry: Button = $UI/GameOver/RetryBtn
@onready var btn_pause: Button = $UI/HUD/PauseBtn
@onready var btn_resume: Button = $UI/Pause/ResumeBtn
@onready var btn_quit: Button = $UI/Pause/QuitBtn
@onready var particles: Node2D = $World/Particles


func _ready() -> void:
	add_to_group("game")
	upgrades.reset(SaveData.selected_ship)

	vfx = VfxLayer.new()
	vfx.name = "VfxLayer"
	vfx.z_index = 2
	world.add_child(vfx)
	world.move_child(vfx, arena_poly.get_index() + 2)

	_apply_global_ui_theme()
	_build_hud_ui()
	_build_banner_ribbon()
	_build_title_ui()
	_build_upgrade_overlay()
	_build_pause_ui()
	_build_gameover_ui()
	_layout_for_viewport()
	get_viewport().size_changed.connect(_layout_for_viewport)

	player.arena_rect = arena
	player.auto_fire_enabled = true
	player.reset_state(arena.get_center(), upgrades)
	player.died.connect(_on_player_died)
	player.hurt.connect(_on_player_hurt)
	player.shield_blocked.connect(_on_player_shield_blocked)
	player.special_changed.connect(_on_special_changed)
	player.overdrive_changed.connect(_on_overdrive_changed)
	pad.controls_changed.connect(_on_controls)

	btn_start.pressed.connect(_start_game)
	btn_retry.pressed.connect(_start_game)
	btn_pause.pressed.connect(_toggle_pause)
	btn_resume.pressed.connect(_toggle_pause)
	btn_quit.pressed.connect(_to_title)

	_bind_system_back()

	flash.modulate.a = 0.0
	banner.visible = false
	_banner_ribbon.visible = false
	_show_title()

	if DisplayServer.get_name() != "headless":
		update_checker = UpdateChecker.new()
		update_checker.name = "UpdateChecker"
		add_child(update_checker)
		update_checker.start(title_panel)
	set_process(true)


func _apply_global_ui_theme() -> void:
	var theme := UiTheme.make_theme()
	for root_ctrl in [hud_root, title_panel, pause_panel, over_panel, pad]:
		if root_ctrl != null:
			root_ctrl.theme = theme


# ---------------------------------------------------------------------------
# UI Construction
# ---------------------------------------------------------------------------

func _build_hud_ui() -> void:
	# Hide legacy plain bars; keep nodes intact for compatibility.
	for old in [hp_bar, hp_tag, special_bar, sp_tag, score_label, wave_label, combo_label]:
		old.visible = false

	_hud_bar = Panel.new()
	_hud_bar.name = "HudBar"
	_hud_bar.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.075, 0.07, 0.135, 0.90),
		Color(1.0, 0.52, 0.22, 0.28),
		16, 1, 8
	))
	hud_root.add_child(_hud_bar)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_hud_bar.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)

	# Left: HP label + segmented glowing HP cells
	var hp_col := VBoxContainer.new()
	hp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col.size_flags_stretch_ratio = 1.15
	hp_col.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_col.add_theme_constant_override("separation", 4)
	hbox.add_child(hp_col)

	_hp_text = Label.new()
	_hp_text.text = "生命 5/5"
	UiTheme.style_label(_hp_text, 14, UiTheme.TEXT_SECONDARY, true)
	hp_col.add_child(_hp_text)

	_hp_meter = UiTheme.HpMeter.new()
	_hp_meter.custom_minimum_size = Vector2(140, 22)
	_hp_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col.add_child(_hp_meter)

	# Center: Big score + Wave pill
	var mid_col := VBoxContainer.new()
	mid_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_col.size_flags_stretch_ratio = 1.1
	mid_col.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_col.add_theme_constant_override("separation", 0)
	hbox.add_child(mid_col)

	_hud_score = Label.new()
	_hud_score.text = "0"
	_hud_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_hud_score, 28, UiTheme.TEXT_PRIMARY, true, true)
	mid_col.add_child(_hud_score)

	_hud_wave = Label.new()
	_hud_wave.text = "第 1 波"
	_hud_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_hud_wave, 14, UiTheme.ACCENT_CYAN, true)
	mid_col.add_child(_hud_wave)

	# Right: Pause button reparented cleanly inside the top glass HUD bar!
	var right_wrap := HBoxContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_stretch_ratio = 0.65
	right_wrap.alignment = BoxContainer.ALIGNMENT_END
	hbox.add_child(right_wrap)

	btn_pause.reparent(right_wrap, false)
	btn_pause.text = "II"
	btn_pause.custom_minimum_size = Vector2(52, 48)
	btn_pause.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_pause.add_theme_font_size_override("font_size", 20)
	UiTheme.style_secondary_button(btn_pause, UiTheme.BG_CARD_ALT, Color(1.0, 0.56, 0.24, 0.42), 12)

	# Combo glass capsule
	_combo_pill = Panel.new()
	_combo_pill.visible = false
	_combo_pill.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.14, 0.09, 0.06, 0.88),
		Color(1.0, 0.78, 0.26, 0.68),
		14, 1, 6
	))
	hud_root.add_child(_combo_pill)

	var cm := MarginContainer.new()
	cm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cm.add_theme_constant_override("margin_left", 14)
	cm.add_theme_constant_override("margin_right", 14)
	cm.add_theme_constant_override("margin_top", 5)
	cm.add_theme_constant_override("margin_bottom", 6)
	_combo_pill.add_child(cm)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	cm.add_child(cv)

	_combo_text = Label.new()
	_combo_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_combo_text, 16, UiTheme.ACCENT_GOLD, true)
	cv.add_child(_combo_text)

	_combo_bar = ProgressBar.new()
	_combo_bar.custom_minimum_size = Vector2(0, 5)
	_combo_bar.max_value = 100.0
	_combo_bar.show_percentage = false
	var cbg := StyleBoxFlat.new()
	cbg.bg_color = Color(0.20, 0.14, 0.10, 0.9)
	cbg.set_corner_radius_all(3)
	var cfill := StyleBoxFlat.new()
	cfill.bg_color = UiTheme.ACCENT_GOLD
	cfill.set_corner_radius_all(3)
	_combo_bar.add_theme_stylebox_override("background", cbg)
	_combo_bar.add_theme_stylebox_override("fill", cfill)
	cv.add_child(_combo_bar)

	# Overdrive capsule
	_overdrive_pill = Panel.new()
	_overdrive_pill.visible = false
	_overdrive_pill.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.20, 0.14, 0.04, 0.92),
		Color(1.0, 0.88, 0.30, 0.85),
		14, 2, 8
	))
	hud_root.add_child(_overdrive_pill)

	_overdrive_text = Label.new()
	_overdrive_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overdrive_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overdrive_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_label(_overdrive_text, 16, UiTheme.ACCENT_GOLD, true)
	_overdrive_pill.add_child(_overdrive_text)

	# Boss armored health bar
	_boss_box = Panel.new()
	_boss_box.visible = false
	_boss_box.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.14, 0.05, 0.09, 0.92),
		Color(1.0, 0.32, 0.24, 0.82),
		12, 2, 10
	))
	hud_root.add_child(_boss_box)

	var bm := MarginContainer.new()
	bm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bm.add_theme_constant_override("margin_left", 14)
	bm.add_theme_constant_override("margin_right", 14)
	bm.add_theme_constant_override("margin_top", 6)
	bm.add_theme_constant_override("margin_bottom", 8)
	_boss_box.add_child(bm)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	bm.add_child(bv)

	var bh := HBoxContainer.new()
	bv.add_child(bh)

	_boss_label = Label.new()
	_boss_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_label(_boss_label, 15, Color(1.0, 0.80, 0.45), true)
	bh.add_child(_boss_label)

	_boss_hp_label = Label.new()
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.style_label(_boss_hp_label, 14, UiTheme.TEXT_PRIMARY, true)
	bh.add_child(_boss_hp_label)

	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0, 12)
	_boss_bar.show_percentage = false
	var bb_bg := StyleBoxFlat.new()
	bb_bg.bg_color = Color(0.24, 0.08, 0.12, 0.92)
	bb_bg.set_corner_radius_all(5)
	var bb_fill := StyleBoxFlat.new()
	bb_fill.bg_color = Color(1.0, 0.30, 0.22, 1.0)
	bb_fill.set_corner_radius_all(5)
	_boss_bar.add_theme_stylebox_override("background", bb_bg)
	_boss_bar.add_theme_stylebox_override("fill", bb_fill)
	bv.add_child(_boss_bar)


func _build_banner_ribbon() -> void:
	_banner_ribbon = Panel.new()
	_banner_ribbon.name = "BannerRibbon"
	_banner_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_ribbon.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.14, 0.88)
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.72, 0.26, 0.82)
	_banner_ribbon.add_theme_stylebox_override("panel", style)
	hud.add_child(_banner_ribbon)

	_banner_text = Label.new()
	_banner_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_label(_banner_text, 30, UiTheme.ACCENT_GOLD, true, true)
	_banner_ribbon.add_child(_banner_text)


func _build_title_ui() -> void:
	var dim := title_panel.get_node_or_null("Dim") as ColorRect
	if dim:
		dim.color = UiTheme.BG_DIM
	# Hide legacy flat nodes we replace with structured layout
	for name_str in ["TitleLabel", "Sub", "BestLabel"]:
		var n := title_panel.get_node_or_null(name_str)
		if n:
			n.visible = false

	# Top bar: 3 settings pills on left, VersionLabel pill on right
	_title_top_bar = Control.new()
	_title_top_bar.name = "TitleTopBar"
	title_panel.add_child(_title_top_bar)

	_title_toggles = _create_setting_row(_title_top_bar, Vector2.ZERO)

	var version := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	var ver_str := (version if version.begins_with("v") or version.begins_with("V") else "v%s" % version) if not version.is_empty() else ""
	_version_pill = Panel.new()
	_version_pill.size = Vector2(92, 36)
	_version_pill.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.10, 0.09, 0.18, 0.88),
		Color(0.55, 0.58, 0.78, 0.36),
		12, 1, 0
	))
	_title_top_bar.add_child(_version_pill)

	# Keep exact node path UI/Title/VersionLabel for tests & consistency!
	var ver_lbl := Label.new()
	ver_lbl.name = "VersionLabel"
	ver_lbl.text = ver_str
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ver_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(ver_lbl, 15, UiTheme.TEXT_SECONDARY, true)
	title_panel.add_child(ver_lbl)

	# Centered vertical hero stack (mathematically overlap-free across 16:9 & 20:9!)
	_title_hero = VBoxContainer.new()
	_title_hero.name = "HeroStack"
	_title_hero.add_theme_constant_override("separation", 11)
	title_panel.add_child(_title_hero)

	# 1. Flame Emblem + Title + Subtitle
	var brand_box := VBoxContainer.new()
	brand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_box.add_theme_constant_override("separation", 2)
	_title_hero.add_child(brand_box)

	var emblem_wrap := CenterContainer.new()
	var emblem := UiTheme.FlameEmblem.new()
	emblem.custom_minimum_size = Vector2(62, 62)
	emblem_wrap.add_child(emblem)
	brand_box.add_child(emblem_wrap)

	var title_main := Label.new()
	title_main.text = "烈焰突袭"
	title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(title_main, 50, UiTheme.ACCENT_BLAZE, true, true)
	brand_box.add_child(title_main)

	var title_en := Label.new()
	title_en.text = "BLAZE RUSH  ·  全自动锁敌肉鸽动作"
	title_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(title_en, 14, UiTheme.TEXT_SECONDARY, true)
	brand_box.add_child(title_en)

	# 2. Best Records 3-column glass card
	var stat_card := Panel.new()
	stat_card.custom_minimum_size = Vector2(0, 68)
	stat_card.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		UiTheme.BG_CARD, Color(1.0, 0.56, 0.24, 0.30), 16, 1, 8
	))
	_title_hero.add_child(stat_card)

	var stat_row := HBoxContainer.new()
	stat_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stat_card.add_child(stat_row)
	_title_stat_vals.clear()
	var stat_titles := ["最高分", "最高波次", "最高连击"]
	var stat_cols := [UiTheme.ACCENT_GOLD, UiTheme.ACCENT_CYAN, UiTheme.ACCENT_BLAZE]
	for i in 3:
		if i > 0:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(1, 0)
			sep.color = Color(1, 1, 1, 0.08)
			stat_row.add_child(sep)
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 2)
		stat_row.add_child(cell)
		var cap := Label.new()
		cap.text = stat_titles[i]
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(cap, 13, UiTheme.TEXT_MUTED, false)
		cell.add_child(cap)
		var val := Label.new()
		val.text = "0"
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(val, 24, stat_cols[i], true)
		cell.add_child(val)
		_title_stat_vals.append(val)

	# 3. Ship Hangar Section
	var hangar_lbl := Label.new()
	hangar_lbl.text = "选择出击战机"
	hangar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(hangar_lbl, 14, UiTheme.TEXT_MUTED, true)
	_title_hero.add_child(hangar_lbl)

	var ship_row := HBoxContainer.new()
	ship_row.name = "ShipSelector"
	ship_row.custom_minimum_size = Vector2(0, 134)
	ship_row.add_theme_constant_override("separation", 12)
	_title_hero.add_child(ship_row)

	_ship_buttons.clear()
	_ship_previews.clear()
	for spec in ShipCatalog.SHIPS:
		var sid := str(spec["id"])
		var col: Color = spec["color"]
		var card := Button.new()
		card.name = "ShipBtn_" + sid
		card.focus_mode = Control.FOCUS_NONE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_select_ship.bind(sid))
		ship_row.add_child(card)
		_ship_buttons.append(card)

		var cm := MarginContainer.new()
		cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cm.add_theme_constant_override("margin_left", 8)
		cm.add_theme_constant_override("margin_right", 8)
		cm.add_theme_constant_override("margin_top", 10)
		cm.add_theme_constant_override("margin_bottom", 10)
		card.add_child(cm)

		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		cm.add_child(cv)

		var pwrap := CenterContainer.new()
		pwrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var prev := UiTheme.ShipPreview.new()
		prev.custom_minimum_size = Vector2(58, 58)
		prev.setup(sid, col, false)
		pwrap.add_child(prev)
		cv.add_child(pwrap)
		_ship_previews.append(prev)

		var nm := Label.new()
		nm.text = str(spec["name"])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.style_label(nm, 18, UiTheme.TEXT_PRIMARY, true)
		cv.add_child(nm)

		var rl := Label.new()
		rl.text = str(spec["role"])
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.style_label(rl, 13, col.lightened(0.15), true)
		cv.add_child(rl)

	_ship_trait_panel = Panel.new()
	_ship_trait_panel.custom_minimum_size = Vector2(0, 36)
	_ship_trait_panel.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.08, 0.08, 0.14, 0.85), Color(1, 1, 1, 0.12), 12, 1, 0
	))
	_title_hero.add_child(_ship_trait_panel)

	_ship_trait_label = Label.new()
	_ship_trait_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ship_trait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ship_trait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_label(_ship_trait_label, 14, UiTheme.TEXT_PRIMARY, true)
	_ship_trait_panel.add_child(_ship_trait_label)

	# 3.5 Difficulty 3-pill selector
	var diff_row := HBoxContainer.new()
	diff_row.name = "DifficultySelector"
	diff_row.custom_minimum_size = Vector2(0, 44)
	diff_row.add_theme_constant_override("separation", 10)
	_title_hero.add_child(diff_row)

	_diff_buttons.clear()
	for tier in Difficulty.TIERS:
		var did := str(tier["id"])
		var db := Button.new()
		db.name = "DiffBtn_" + did
		db.focus_mode = Control.FOCUS_NONE
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.text = str(tier["name"])
		db.add_theme_font_override("font", UiTheme.font_bold())
		db.add_theme_font_size_override("font_size", 17)
		db.pressed.connect(_select_difficulty.bind(did))
		diff_row.add_child(db)
		_diff_buttons.append(db)

	_diff_desc_label = Label.new()
	_diff_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_diff_desc_label, 13, UiTheme.TEXT_SECONDARY, true)
	_title_hero.add_child(_diff_desc_label)

	# 4. Primary Start CTA reparented into hero stack
	btn_start.reparent(_title_hero, false)
	btn_start.text = "开始突袭"
	btn_start.custom_minimum_size = Vector2(0, 68)
	btn_start.add_theme_font_size_override("font_size", 26)
	UiTheme.style_primary_button(btn_start, UiTheme.ACCENT_BLAZE, 18)

	# Clean bottom hint
	var hint := title_panel.get_node_or_null("Hint") as Label
	if hint:
		hint.text = "左手滑动移动 · 贴身擦弹充能 · 右下释放必杀\n桌面：WASD 移动 · K / Shift 必杀 · Esc 暂停"
		UiTheme.style_label(hint, 14, UiTheme.TEXT_MUTED, false)


func _build_upgrade_overlay() -> void:
	_upgrade_panel = Control.new()
	_upgrade_panel.name = "UpgradeOverlay"
	_upgrade_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_upgrade_panel.visible = false
	_upgrade_panel.theme = UiTheme.make_theme()
	_upgrade_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(_upgrade_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.02, 0.06, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_upgrade_panel.add_child(dim)

	_upgrade_stack = VBoxContainer.new()
	_upgrade_stack.add_theme_constant_override("separation", 14)
	_upgrade_panel.add_child(_upgrade_stack)

	_upgrade_eyebrow = Label.new()
	_upgrade_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_upgrade_eyebrow, 16, UiTheme.ACCENT_CYAN, true)
	_upgrade_stack.add_child(_upgrade_eyebrow)

	_upgrade_heading = Label.new()
	_upgrade_heading.text = "选择一项强化"
	_upgrade_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_upgrade_heading, 34, UiTheme.ACCENT_GOLD, true, true)
	_upgrade_stack.add_child(_upgrade_heading)

	_upgrade_cards_box = VBoxContainer.new()
	_upgrade_cards_box.add_theme_constant_override("separation", 14)
	_upgrade_stack.add_child(_upgrade_cards_box)

	var reroll_wrap := CenterContainer.new()
	_upgrade_reroll_btn = Button.new()
	_upgrade_reroll_btn.name = "RerollBtn"
	_upgrade_reroll_btn.custom_minimum_size = Vector2(240, 52)
	_upgrade_reroll_btn.add_theme_font_size_override("font_size", 18)
	_upgrade_reroll_btn.pressed.connect(_on_reroll_upgrades)
	reroll_wrap.add_child(_upgrade_reroll_btn)
	_upgrade_stack.add_child(reroll_wrap)

	var build_card := Panel.new()
	build_card.custom_minimum_size = Vector2(0, 62)
	build_card.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.08, 0.075, 0.14, 0.88), Color(1, 1, 1, 0.10), 12, 1, 0
	))
	_upgrade_stack.add_child(build_card)

	var bm := MarginContainer.new()
	bm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bm.add_theme_constant_override("margin_left", 14)
	bm.add_theme_constant_override("margin_right", 14)
	bm.add_theme_constant_override("margin_top", 8)
	bm.add_theme_constant_override("margin_bottom", 8)
	build_card.add_child(bm)

	_upgrade_build_label = Label.new()
	_upgrade_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_upgrade_build_label, 15, UiTheme.TEXT_SECONDARY, false)
	bm.add_child(_upgrade_build_label)


func _build_pause_ui() -> void:
	var dim := pause_panel.get_node_or_null("Dim") as ColorRect
	if dim:
		dim.color = UiTheme.BG_DIM
	var old_title := pause_panel.get_node_or_null("TitleLabel")
	if old_title:
		old_title.visible = false

	_pause_card = Panel.new()
	_pause_card.name = "PauseCard"
	_pause_card.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		UiTheme.BG_CARD, Color(1.0, 0.56, 0.24, 0.42), 22, 2, 18
	))
	pause_panel.add_child(_pause_card)

	var pm := MarginContainer.new()
	pm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pm.add_theme_constant_override("margin_left", 28)
	pm.add_theme_constant_override("margin_right", 28)
	pm.add_theme_constant_override("margin_top", 28)
	pm.add_theme_constant_override("margin_bottom", 28)
	_pause_card.add_child(pm)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	pm.add_child(col)

	var heading := Label.new()
	heading.text = "已暂停"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(heading, 34, UiTheme.TEXT_PRIMARY, true, true)
	col.add_child(heading)

	_pause_meta = Label.new()
	_pause_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_pause_meta, 16, UiTheme.ACCENT_CYAN, true)
	col.add_child(_pause_meta)

	var toggle_wrap := CenterContainer.new()
	_pause_toggles = _create_setting_row(toggle_wrap, Vector2.ZERO)
	col.add_child(toggle_wrap)

	var build_box := Panel.new()
	build_box.custom_minimum_size = Vector2(0, 74)
	build_box.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.06, 0.055, 0.11, 0.9), Color(1, 1, 1, 0.09), 12, 1, 0
	))
	col.add_child(build_box)

	var bbm := MarginContainer.new()
	bbm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bbm.add_theme_constant_override("margin_left", 14)
	bbm.add_theme_constant_override("margin_right", 14)
	bbm.add_theme_constant_override("margin_top", 8)
	bbm.add_theme_constant_override("margin_bottom", 8)
	build_box.add_child(bbm)

	_pause_build_label = Label.new()
	_pause_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause_build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_pause_build_label, 15, UiTheme.TEXT_SECONDARY, false)
	bbm.add_child(_pause_build_label)

	btn_resume.reparent(col, false)
	btn_resume.text = "继续战斗"
	btn_resume.custom_minimum_size = Vector2(0, 62)
	btn_resume.add_theme_font_size_override("font_size", 24)
	UiTheme.style_primary_button(btn_resume, UiTheme.ACCENT_BLAZE, 16)

	btn_quit.reparent(col, false)
	btn_quit.text = "返回标题"
	btn_quit.custom_minimum_size = Vector2(0, 54)
	btn_quit.add_theme_font_size_override("font_size", 20)
	UiTheme.style_secondary_button(btn_quit, UiTheme.BG_CARD_ALT, Color(0.62, 0.66, 0.85, 0.35), 14)


func _build_gameover_ui() -> void:
	var dim := over_panel.get_node_or_null("Dim") as ColorRect
	if dim:
		dim.color = Color(0.035, 0.015, 0.035, 0.86)
	for n_name in ["TitleLabel", "ScoreText"]:
		var n := over_panel.get_node_or_null(n_name)
		if n:
			n.visible = false

	_over_card = Panel.new()
	_over_card.name = "GameOverCard"
	_over_card.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		UiTheme.BG_CARD, Color(1.0, 0.32, 0.36, 0.55), 22, 2, 20
	))
	over_panel.add_child(_over_card)

	var om := MarginContainer.new()
	om.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	om.add_theme_constant_override("margin_left", 26)
	om.add_theme_constant_override("margin_right", 26)
	om.add_theme_constant_override("margin_top", 26)
	om.add_theme_constant_override("margin_bottom", 26)
	_over_card.add_child(om)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	om.add_child(col)

	var badge_wrap := CenterContainer.new()
	_over_badge_pill = Panel.new()
	_over_badge_pill.custom_minimum_size = Vector2(220, 34)
	_over_badge_pill.visible = false
	_over_badge_pill.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.24, 0.17, 0.04, 0.95), UiTheme.ACCENT_GOLD, 14, 1, 0
	))
	_over_badge = Label.new()
	_over_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_over_badge.text = "★ 刷新个人纪录 ★"
	UiTheme.style_label(_over_badge, 16, UiTheme.ACCENT_GOLD, true)
	_over_badge_pill.add_child(_over_badge)
	badge_wrap.add_child(_over_badge_pill)
	col.add_child(badge_wrap)

	var heading := Label.new()
	heading.text = "行动终结"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(heading, 38, UiTheme.ACCENT_RED, true, true)
	col.add_child(heading)

	_over_ship_sub = Label.new()
	_over_ship_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_label(_over_ship_sub, 15, UiTheme.TEXT_SECONDARY, true)
	col.add_child(_over_ship_sub)

	# 2x2 Battle Report Stat Grid
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)

	_over_stat_vals.clear()
	_over_stat_subs.clear()
	var g_titles := ["本局得分", "到达波次", "击杀总数", "最高连击"]
	var g_colors := [UiTheme.ACCENT_GOLD, UiTheme.ACCENT_CYAN, UiTheme.ACCENT_GREEN, UiTheme.ACCENT_BLAZE]
	for i in 4:
		var tile := Panel.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0, 88)
		tile.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
			Color(0.065, 0.06, 0.12, 0.92), Color(1, 1, 1, 0.10), 14, 1, 0
		))
		grid.add_child(tile)

		var tv := VBoxContainer.new()
		tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 2)
		tile.add_child(tv)

		var cap := Label.new()
		cap.text = g_titles[i]
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(cap, 13, UiTheme.TEXT_MUTED, false)
		tv.add_child(cap)

		var val := Label.new()
		val.text = "0"
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(val, 26, g_colors[i], true)
		tv.add_child(val)
		_over_stat_vals.append(val)

		var sub := Label.new()
		sub.text = ""
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_label(sub, 12, UiTheme.TEXT_SECONDARY, false)
		tv.add_child(sub)
		_over_stat_subs.append(sub)

	var build_box := Panel.new()
	build_box.custom_minimum_size = Vector2(0, 68)
	build_box.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(0.06, 0.055, 0.11, 0.9), Color(1, 1, 1, 0.09), 12, 1, 0
	))
	col.add_child(build_box)

	var obm := MarginContainer.new()
	obm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	obm.add_theme_constant_override("margin_left", 14)
	obm.add_theme_constant_override("margin_right", 14)
	obm.add_theme_constant_override("margin_top", 8)
	obm.add_theme_constant_override("margin_bottom", 8)
	build_box.add_child(obm)

	_over_build_label = Label.new()
	_over_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_over_build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_label(_over_build_label, 14, UiTheme.TEXT_SECONDARY, false)
	obm.add_child(_over_build_label)

	btn_retry.reparent(col, false)
	btn_retry.text = "再来一局"
	btn_retry.custom_minimum_size = Vector2(0, 64)
	btn_retry.add_theme_font_size_override("font_size", 24)
	UiTheme.style_primary_button(btn_retry, UiTheme.ACCENT_BLAZE, 16)

	_over_title_btn = Button.new()
	_over_title_btn.text = "返回标题"
	_over_title_btn.custom_minimum_size = Vector2(0, 54)
	_over_title_btn.add_theme_font_size_override("font_size", 20)
	UiTheme.style_secondary_button(_over_title_btn, UiTheme.BG_CARD_ALT, Color(0.62, 0.66, 0.85, 0.35), 14)
	_over_title_btn.pressed.connect(_to_title)
	col.add_child(_over_title_btn)

	_refresh_ship_buttons()
	_refresh_difficulty_buttons()
	_refresh_setting_buttons()


# ---------------------------------------------------------------------------
# Responsive Expand Layout (16:9, 20:9, tablets)
# ---------------------------------------------------------------------------

func _compute_safe_insets(vp: Vector2) -> void:
	_safe_top = 0.0
	_safe_bottom = 0.0
	if not OS.has_feature("mobile"):
		return
	var win_sz := Vector2(DisplayServer.window_get_size())
	if win_sz.y <= 1.0:
		return
	var safe := DisplayServer.get_display_safe_area()
	var scale_y := vp.y / win_sz.y
	_safe_top = clampf(float(safe.position.y) * scale_y, 0.0, 72.0)
	var bottom_px := maxf(0.0, win_sz.y - float(safe.end.y))
	_safe_bottom = clampf(bottom_px * scale_y, 0.0, 56.0)


func _layout_for_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(720, 1280)
	_compute_safe_insets(vp)
	var st := _safe_top
	var cx := vp.x * 0.5
	var cy := vp.y * 0.5

	# Full-screen arena filling tall 20:9 screens cleanly
	var arena_w := minf(vp.x - 40.0, 760.0)
	var left := (vp.x - arena_w) * 0.5
	var top := st + 104.0
	var bottom := maxf(top + 420.0, vp.y - PAD_HEIGHT - _safe_bottom - 10.0)
	arena = Rect2(left, top, arena_w, bottom - top)

	var pts := PackedVector2Array([
		arena.position,
		Vector2(arena.end.x, arena.position.y),
		arena.end,
		Vector2(arena.position.x, arena.end.y),
	])
	arena_poly.polygon = pts
	arena_poly.color = Color(0.055, 0.052, 0.102, 1.0)
	arena_border.points = PackedVector2Array(pts + PackedVector2Array([pts[0]]))
	arena_border.width = 3.0
	arena_border.default_color = Color(1.0, 0.48, 0.2, 0.85)
	_build_grid()
	camera.position = vp * 0.5

	if vfx != null:
		vfx.setup(arena)
	if player != null:
		player.arena_rect = arena
		if state == State.TITLE:
			player.global_position = arena.get_center()
		else:
			player._clamp_to_arena()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.arena_rect = arena

	# VirtualPad above bottom gesture bar
	pad.offset_top = -(PAD_HEIGHT + _safe_bottom)
	pad.offset_bottom = -_safe_bottom

	# Top HUD bar
	var hud_w := minf(vp.x - 28.0, 760.0)
	_hud_bar.position = Vector2((vp.x - hud_w) * 0.5, st + 10.0)
	_hud_bar.size = Vector2(hud_w, 82.0)

	# Boss bar & floating pills cleanly stacked at top of arena
	var boss_w := minf(arena_w - 24.0, 520.0)
	_boss_box.position = Vector2(cx - boss_w * 0.5, top + 10.0)
	_boss_box.size = Vector2(boss_w, 54.0)

	_combo_pill.size = Vector2(210.0, 44.0)
	_combo_pill.position = Vector2(cx - 105.0, top + 10.0)

	_overdrive_pill.size = Vector2(216.0, 34.0)
	_overdrive_pill.position = Vector2(cx - 108.0, top + 62.0)

	# Ribbon banner centered over arena
	_banner_ribbon.position = Vector2(left, arena.get_center().y - 36.0)
	_banner_ribbon.size = Vector2(arena_w, 72.0)

	# Title top bar & hero stack
	var bar_w := vp.x - 36.0
	_title_top_bar.position = Vector2(18.0, st + 16.0)
	_title_top_bar.size = Vector2(bar_w, 40.0)
	_version_pill.position = Vector2(bar_w - 92.0, 2.0)
	var ver_lbl := title_panel.get_node_or_null("VersionLabel") as Control
	if ver_lbl != null:
		ver_lbl.position = Vector2(18.0 + bar_w - 92.0, st + 18.0)
		ver_lbl.size = Vector2(92.0, 36.0)

	var hero_w := minf(vp.x - 44.0, 620.0)
	var hero_h := 660.0
	var hero_top := clampf((vp.y - _safe_bottom - 108.0 - (st + 64.0) - hero_h) * 0.5 + st + 64.0, st + 66.0, 260.0)
	_title_hero.position = Vector2(cx - hero_w * 0.5, hero_top)
	_title_hero.size = Vector2(hero_w, hero_h)

	var hint := title_panel.get_node_or_null("Hint") as Control
	if hint != null:
		hint.position = Vector2(cx - hero_w * 0.5, vp.y - _safe_bottom - 102.0)
		hint.size = Vector2(hero_w, 72.0)

	# Upgrade overlay
	var up_w := minf(vp.x - 44.0, 620.0)
	_upgrade_stack.position = Vector2(cx - up_w * 0.5, st + 64.0)
	_upgrade_stack.size = Vector2(up_w, vp.y - st - _safe_bottom - 90.0)

	# Pause modal card
	var pw := minf(vp.x - 56.0, 500.0)
	var ph := 456.0
	_pause_card.position = Vector2(cx - pw * 0.5, cy - ph * 0.5)
	_pause_card.size = Vector2(pw, ph)

	# GameOver report card
	var ow := minf(vp.x - 48.0, 560.0)
	var oh := 612.0
	_over_card.position = Vector2(cx - ow * 0.5, cy - oh * 0.5)
	_over_card.size = Vector2(ow, oh)

	_reposition_hud_pills()


func _reposition_hud_pills() -> void:
	if _combo_pill == null or _overdrive_pill == null:
		return
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(720, 1280)
	var cx := vp.x * 0.5
	var next_y := arena.position.y + 10.0
	if _boss_box.visible:
		next_y += 62.0
	if _combo_pill.visible:
		_combo_pill.position = Vector2(cx - _combo_pill.size.x * 0.5, next_y)
		next_y += 52.0
	if _overdrive_pill.visible:
		_overdrive_pill.position = Vector2(cx - _overdrive_pill.size.x * 0.5, next_y)


func _build_grid() -> void:
	var old := world.get_node_or_null("Grid")
	if old:
		old.queue_free()
	var grid := Node2D.new()
	grid.name = "Grid"
	world.add_child(grid)
	world.move_child(grid, arena_poly.get_index() + 1)
	var col := Color(1.0, 0.55, 0.28, 0.05)
	var step := 54.0
	var x := arena.position.x
	while x <= arena.end.x + 0.5:
		var ln := Line2D.new()
		ln.width = 1.0
		ln.default_color = col
		ln.antialiased = true
		ln.points = PackedVector2Array([Vector2(x, arena.position.y), Vector2(x, arena.end.y)])
		grid.add_child(ln)
		x += step
	var y := arena.position.y
	while y <= arena.end.y + 0.5:
		var ln2 := Line2D.new()
		ln2.width = 1.0
		ln2.default_color = col
		ln2.antialiased = true
		ln2.points = PackedVector2Array([Vector2(arena.position.x, y), Vector2(arena.end.x, y)])
		grid.add_child(ln2)
		y += step


# ---------------------------------------------------------------------------
# Settings & Ship Selector
# ---------------------------------------------------------------------------

func _select_ship(ship_id: String) -> void:
	SaveData.set_selected_ship(ship_id)
	upgrades.reset(ship_id)
	if player != null:
		player.apply_ship_visual(ship_id)
	Sfx.play("click", 1.08)
	_refresh_ship_buttons()


func _select_difficulty(diff_id: String) -> void:
	SaveData.set_difficulty(diff_id)
	Sfx.play("click", 1.12)
	_refresh_difficulty_buttons()


func _refresh_difficulty_buttons() -> void:
	var cur := SaveData.difficulty
	var cur_tier := Difficulty.get_tier(cur)
	if _diff_desc_label != null:
		_diff_desc_label.text = "%s模式：%s" % [str(cur_tier["name"]), str(cur_tier["desc"])]
		_diff_desc_label.add_theme_color_override("font_color", (cur_tier["color"] as Color).lightened(0.18))
	for i in mini(_diff_buttons.size(), Difficulty.TIERS.size()):
		var b: Button = _diff_buttons[i]
		var t: Dictionary = Difficulty.TIERS[i]
		var selected := str(t["id"]) == cur
		var col: Color = t["color"]
		b.add_theme_color_override("font_color", Color(0.08, 0.04, 0.02) if selected else UiTheme.TEXT_SECONDARY)
		if selected:
			UiTheme.style_primary_button(b, col, 12)
		else:
			UiTheme.style_secondary_button(b, Color(0.095, 0.088, 0.165, 0.88), Color(0.42, 0.44, 0.58, 0.30), 12)


func _refresh_ship_buttons() -> void:
	var cur := SaveData.selected_ship
	var spec := ShipCatalog.get_ship(cur)
	if _ship_trait_label != null:
		_ship_trait_label.text = "%s  ·  %s" % [str(spec["name"]), str(spec["trait"])]
		_ship_trait_label.add_theme_color_override("font_color", (spec["color"] as Color).lightened(0.22))
	if _ship_trait_panel != null:
		var sc: Color = spec["color"]
		_ship_trait_panel.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
			Color(sc.r * 0.14, sc.g * 0.12, sc.b * 0.16, 0.88),
			Color(sc.r, sc.g, sc.b, 0.45),
			12, 1, 0
		))
	for i in mini(_ship_buttons.size(), ShipCatalog.SHIPS.size()):
		var b: Button = _ship_buttons[i]
		var s: Dictionary = ShipCatalog.SHIPS[i]
		var selected := str(s["id"]) == cur
		var col: Color = s["color"]
		if i < _ship_previews.size():
			_ship_previews[i].setup(str(s["id"]), col, selected)
		for st in ["normal", "hover", "pressed"]:
			var bg := Color(col.r * 0.20, col.g * 0.18, col.b * 0.24, 0.96) if selected else Color(0.095, 0.088, 0.165, 0.90)
			if st == "hover":
				bg = bg.lightened(0.07)
			var box := UiTheme.make_glass_box(
				bg,
				col if selected else Color(0.42, 0.44, 0.58, 0.28),
				16,
				2 if selected else 1,
				12 if selected else 4
			)
			b.add_theme_stylebox_override(st, box)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _create_setting_row(parent: Control, pos: Vector2) -> Array[Button]:
	var row := HBoxContainer.new()
	row.position = pos
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var btns: Array[Button] = []
	for cb in [_toggle_bgm, _toggle_sfx, _toggle_haptics]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UiTheme.font_bold())
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(cb)
		row.add_child(b)
		btns.append(b)
	return btns


func _toggle_bgm() -> void:
	SaveData.set_bgm_muted(not SaveData.bgm_muted)
	Bgm.refresh_mute()
	Sfx.play("click")
	_refresh_setting_buttons()


func _toggle_sfx() -> void:
	SaveData.set_sfx_muted(not SaveData.sfx_muted)
	if not SaveData.sfx_muted:
		Sfx.play("click")
	_refresh_setting_buttons()


func _toggle_haptics() -> void:
	SaveData.set_haptics_enabled(not SaveData.haptics_enabled)
	Sfx.play("click")
	if SaveData.haptics_enabled:
		Haptics.pickup()
	_refresh_setting_buttons()


func _refresh_setting_buttons() -> void:
	var labels := [
		"音乐 关" if SaveData.bgm_muted else "音乐 开",
		"音效 关" if SaveData.sfx_muted else "音效 开",
		"震动 开" if SaveData.haptics_enabled else "震动 关",
	]
	var active := [not SaveData.bgm_muted, not SaveData.sfx_muted, SaveData.haptics_enabled]
	for group in [_title_toggles, _pause_toggles]:
		for i in mini(group.size(), labels.size()):
			var b: Button = group[i]
			b.text = labels[i]
			var on: bool = active[i]
			b.add_theme_color_override("font_color", UiTheme.TEXT_PRIMARY if on else UiTheme.TEXT_MUTED)
			UiTheme.style_secondary_button(
				b,
				Color(0.18, 0.14, 0.26, 0.92) if on else Color(0.09, 0.085, 0.14, 0.85),
				Color(1.0, 0.52, 0.22, 0.55) if on else Color(0.35, 0.36, 0.48, 0.28),
				12
			)


# ---------------------------------------------------------------------------
# Game Lifecycle
# ---------------------------------------------------------------------------

func _show_title() -> void:
	state = State.TITLE
	_clear_hitstop()
	_trauma = 0.0
	camera.offset = Vector2.ZERO
	get_tree().paused = false
	Bgm.to_title()
	title_panel.visible = true
	over_panel.visible = false
	pause_panel.visible = false
	_upgrade_panel.visible = false
	_boss_box.visible = false
	_combo_pill.visible = false
	_overdrive_pill.visible = false
	_banner_ribbon.visible = false
	btn_pause.visible = false
	pad.visible = false
	hud_root.visible = false

	if _title_stat_vals.size() >= 3:
		_title_stat_vals[0].text = str(SaveData.best_score)
		_title_stat_vals[1].text = "%d 波" % SaveData.best_wave
		_title_stat_vals[2].text = "x%d" % SaveData.best_combo
	title_best.text = "最高分 %d · 最高波次 %d · 最高连击 x%d" % [SaveData.best_score, SaveData.best_wave, SaveData.best_combo]

	_clear_world_entities()
	upgrades.reset(SaveData.selected_ship)
	player.auto_fire_enabled = true
	player.reset_state(arena.get_center(), upgrades)
	player.visible = true
	_refresh_ship_buttons()
	_refresh_difficulty_buttons()
	_refresh_setting_buttons()


func _to_title() -> void:
	Sfx.play("click")
	get_tree().paused = false
	_show_title()


func _start_game() -> void:
	Sfx.play("click")
	get_tree().paused = false
	title_panel.visible = false
	over_panel.visible = false
	pause_panel.visible = false
	_upgrade_panel.visible = false
	_boss_box.visible = false
	_combo_pill.visible = false
	_overdrive_pill.visible = false
	btn_pause.visible = true
	pad.visible = true
	hud_root.visible = true

	upgrades.reset(SaveData.selected_ship)
	score = 0
	combo = 0
	max_combo = 0
	kills = 0
	graze_count = 0
	_vampire_counter = 0
	combo_timer = 0.0
	wave = 0
	_trauma = 0.0
	_border_pulse = 0.0
	_clear_hitstop()
	_clear_world_entities()
	player.auto_fire_enabled = true
	player.reset_state(arena.get_center(), upgrades)
	_update_hud()
	state = State.PLAYING
	Bgm.to_play()
	_begin_wave()


func _clear_world_entities() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		n.queue_free()
	for p in get_tree().get_nodes_in_group("pickups"):
		p.queue_free()
	for c in world.get_children():
		if c is Bullet:
			c.queue_free()
	_spawn_queue.clear()
	_pending_portals.clear()
	_burn_zones.clear()
	_pending_blasts.clear()
	_boss_hp_map.clear()
	if vfx != null:
		vfx.clear_combat()


func _begin_wave() -> void:
	wave += 1
	player.refresh_wave_shield()
	var is_boss := WaveDirector.is_boss_wave(wave)
	_show_banner(WaveDirector.boss_title(wave) if is_boss else "第 %d 波" % wave)
	Sfx.play("wave", 0.85 if is_boss else 1.0, -2.5 if is_boss else -4.0)
	if is_boss:
		Bgm.to_boss()
		add_trauma(0.45)
	else:
		Bgm.to_play()
	_spawn_queue = WaveDirector.build_queue(wave, SaveData.difficulty)
	_spawn_cd = 0.12
	_boss_hp_map.clear()
	_boss_box.visible = false
	_reposition_hud_pills()
	state = State.PLAYING
	_update_hud()


# ---------------------------------------------------------------------------
# Roguelite Upgrade Draft UI
# ---------------------------------------------------------------------------

func _open_upgrade_choice() -> void:
	state = State.UPGRADE_CHOICE
	_clear_hitstop()
	get_tree().paused = true
	_rerolls_left = 1
	var boss_cleared := WaveDirector.is_boss_wave(wave)
	_upgrade_eyebrow.text = "领主击败奖励 · 保底史诗强化" if boss_cleared else "第 %d 波净化完成" % wave
	_populate_upgrade_cards(upgrades.roll_choices(3, boss_cleared))
	_upgrade_panel.visible = true
	Sfx.play("ready", 1.05, -3.0)


func _populate_upgrade_cards(choices: Array[Dictionary]) -> void:
	_current_choices = choices
	for child in _upgrade_cards_box.get_children():
		child.queue_free()
	for item in _current_choices:
		_upgrade_cards_box.add_child(_make_upgrade_card(item))
	_refresh_reroll_and_build()


func _on_reroll_upgrades() -> void:
	if state != State.UPGRADE_CHOICE or _rerolls_left <= 0:
		return
	_rerolls_left -= 1
	Sfx.play("click", 1.2)
	Haptics.pickup()
	var prev_ids: Array[String] = []
	for item in _current_choices:
		prev_ids.append(str(item["id"]))
	var boss_cleared := WaveDirector.is_boss_wave(wave)
	_populate_upgrade_cards(upgrades.roll_choices(3, boss_cleared, prev_ids))


func _refresh_reroll_and_build() -> void:
	if _upgrade_reroll_btn != null:
		_upgrade_reroll_btn.disabled = _rerolls_left <= 0
		_upgrade_reroll_btn.text = "刷新强化  (%d/1)" % _rerolls_left
		UiTheme.style_secondary_button(
			_upgrade_reroll_btn,
			Color(0.18, 0.14, 0.28, 0.94) if _rerolls_left > 0 else Color(0.09, 0.09, 0.14, 0.72),
			Color(1.0, 0.76, 0.28, 0.70) if _rerolls_left > 0 else Color(0.32, 0.34, 0.42, 0.25),
			14
		)
		_upgrade_reroll_btn.add_theme_color_override(
			"font_color",
			UiTheme.ACCENT_GOLD if _rerolls_left > 0 else UiTheme.TEXT_MUTED
		)
	if _upgrade_build_label != null:
		var tags := upgrades.summary_tags()
		var ship_name := str(upgrades.ship.get("name", "烈焰先锋"))
		_upgrade_build_label.text = ("战机：%s   |   已选：%s" % [ship_name, " · ".join(tags)]) if not tags.is_empty() else ("战机：%s   |   尚无强化" % ship_name)


func _make_upgrade_card(item: Dictionary) -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var id := str(item["id"])
	var syns := upgrades.would_activate_synergies(id)
	var has_syn := not syns.is_empty()
	btn.custom_minimum_size = Vector2(0, 152 if has_syn else 130)
	var accent: Color = item["color"]
	var rarity := int(item["rarity"])
	var border_col := UiTheme.ACCENT_GOLD if has_syn else UpgradeSystem.rarity_color(rarity)

	for st in ["normal", "hover", "pressed"]:
		var base_bg := Color(0.13, 0.11, 0.21, 0.97) if has_syn else UiTheme.BG_CARD
		var bg := base_bg.lightened(0.08) if st == "hover" else (base_bg.darkened(0.08) if st == "pressed" else base_bg)
		btn.add_theme_stylebox_override(st, UiTheme.make_glass_box(
			bg, border_col if st != "hover" else border_col.lightened(0.2), 18, 2, 10
		))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var pad_box := MarginContainer.new()
	pad_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad_box.add_theme_constant_override("margin_left", 18)
	pad_box.add_theme_constant_override("margin_right", 20)
	pad_box.add_theme_constant_override("margin_top", 14)
	pad_box.add_theme_constant_override("margin_bottom", 14)
	btn.add_child(pad_box)

	var hrow := HBoxContainer.new()
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_theme_constant_override("separation", 16)
	pad_box.add_child(hrow)

	# Left neon icon badge
	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_tile := Panel.new()
	icon_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_tile.custom_minimum_size = Vector2(58, 58)
	icon_tile.add_theme_stylebox_override("panel", UiTheme.make_glass_box(
		Color(accent.r * 0.22, accent.g * 0.20, accent.b * 0.24, 0.95),
		Color(accent.r, accent.g, accent.b, 0.75),
		14, 2, 0
	))
	var glyph := Label.new()
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.text = UiTheme.upgrade_glyph(id)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(glyph, 28, accent.lightened(0.25), true)
	icon_tile.add_child(glyph)
	icon_wrap.add_child(icon_tile)
	hrow.add_child(icon_wrap)

	# Right details column
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 5)
	hrow.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	col.add_child(top_row)

	var rarity_lbl := Label.new()
	rarity_lbl.text = UpgradeSystem.rarity_label(rarity)
	rarity_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(rarity_lbl, 14, UpgradeSystem.rarity_color(rarity), true)
	top_row.add_child(rarity_lbl)

	var title_lbl := Label.new()
	title_lbl.text = str(item["name"])
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(title_lbl, 22, accent.lightened(0.18), true)
	top_row.add_child(title_lbl)

	var next_lv := int(item.get("next_level", 1))
	var max_lv := int(item.get("max_level", 1))
	var lv_lbl := Label.new()
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if max_lv < 10:
		var dots := ""
		for d in max_lv:
			dots += "●" if d < next_lv else "○"
		lv_lbl.text = dots
	else:
		lv_lbl.text = "补给"
	UiTheme.style_label(lv_lbl, 15, UiTheme.ACCENT_GOLD if has_syn else UiTheme.TEXT_SECONDARY, true)
	top_row.add_child(lv_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(item["desc"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_label(desc_lbl, 16, UiTheme.TEXT_PRIMARY, false)
	col.add_child(desc_lbl)

	if has_syn:
		var syn_names: Array[String] = []
		for s in syns:
			syn_names.append("%s（%s）" % [str(s["name"]), str(s["desc"])])
		var syn_lbl := Label.new()
		syn_lbl.text = "⚡ 激活共鸣：" + " / ".join(syn_names)
		syn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.style_label(syn_lbl, 14, UiTheme.ACCENT_GOLD, true)
		col.add_child(syn_lbl)

	btn.pressed.connect(_select_upgrade.bind(id))
	return btn


func _select_upgrade(id: String) -> void:
	if state != State.UPGRADE_CHOICE:
		return
	Sfx.play("click", 1.12)
	Haptics.pickup()
	var new_syns: Array = []
	if id == "bonus_heal":
		player.heal(2)
		player.add_charge(0.5)
	else:
		var applied := upgrades.apply(id)
		new_syns = applied.get("new_synergies", [])
		var heal_now := 0
		if id == "vitality":
			heal_now = 2
		elif id == "shield":
			heal_now = 1
		player.sync_upgrades(heal_now)
	_upgrade_panel.visible = false
	get_tree().paused = false
	_update_hud()
	_begin_wave()
	if not new_syns.is_empty():
		var s: Dictionary = new_syns[0]
		_show_banner("⚡ 共鸣激活 · %s" % str(s["name"]))
		Sfx.play("ready", 1.25, -1.0)
		if vfx != null:
			vfx.spawn_ring(player.global_position, s["color"], 18.0, 120.0, 0.45, 5.0)
			vfx.spawn_text(player.global_position, "⚡ " + str(s["name"]), s["color"], 24)


# ---------------------------------------------------------------------------
# Combat Loop & Mechanics
# ---------------------------------------------------------------------------

func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func request_hitstop(real_sec: float) -> void:
	if real_sec <= 0.0:
		return
	if state != State.PLAYING and state != State.WAVE_CLEAR:
		return
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.12
	await get_tree().create_timer(real_sec, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0


func _clear_hitstop() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if state == State.PAUSED or state == State.TITLE or state == State.UPGRADE_CHOICE:
		return
	var real_delta := delta
	if Engine.time_scale > 0.0001:
		real_delta = delta / Engine.time_scale
	_shake_time += real_delta * 44.0
	_trauma = maxf(0.0, _trauma - real_delta * 2.0)
	if _trauma > 0.01:
		var mag := _trauma * _trauma * 15.0
		camera.offset = Vector2(sin(_shake_time * 1.7), cos(_shake_time * 1.93)) * mag
	else:
		camera.offset = Vector2.ZERO

	_border_pulse = maxf(0.0, _border_pulse - delta * 2.6)
	var border_col := Color(1.0, 0.48, 0.2, 0.85)
	if player.overdrive_timer > 0.0:
		border_col = Color(1.0, 0.82, 0.25, 0.95)
	elif _boss_box.visible:
		border_col = Color(1.0, 0.28, 0.24, 0.92)
	arena_border.default_color = border_col.lightened(_border_pulse * 0.35)

	flash.modulate.a = maxf(0.0, flash.modulate.a - delta * 3.5)

	if vfx != null:
		vfx.lock_target = player.locked_target if (state == State.PLAYING and is_instance_valid(player.locked_target)) else null
		vfx.lock_color = Color(1.0, 0.9, 0.32, 0.95) if player.overdrive_timer > 0.0 else Color(1.0, 0.68, 0.25, 0.88)
		if state == State.PLAYING and player.alive and player.hp <= 2:
			vfx.low_hp_danger = 1.0 if player.hp == 1 else 0.52
		else:
			vfx.low_hp_danger = 0.0

	var mag_r := upgrades.pickup_radius()
	for p in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(p):
			p.update_pickup(delta, player, mag_r, arena)

	_update_burn_zones(delta)
	_update_pending_blasts(delta)

	if state == State.GAMEOVER:
		return

	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		_combo_bar.value = (combo_timer / 2.6) * 100.0
		if combo_timer <= 0.0:
			combo = 0
			_combo_pill.visible = false
			_reposition_hud_pills()

	if state == State.WAVE_CLEAR:
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_open_upgrade_choice()
		return

	if state != State.PLAYING:
		return

	player.set_controls(_move, _fire, _special)
	_special = false

	for i in range(_pending_portals.size() - 1, -1, -1):
		var entry := _pending_portals[i]
		entry["t"] = float(entry["t"]) - delta
		if float(entry["t"]) <= 0.0:
			_pending_portals.remove_at(i)
			_materialize_enemy(int(entry["kind"]), entry["pos"])

	_spawn_cd -= delta
	if _spawn_cd <= 0.0 and not _spawn_queue.is_empty():
		var batch := WaveDirector.burst_size(wave, SaveData.difficulty)
		var base_edge := randi() % 4
		for b_idx in batch:
			if _spawn_queue.is_empty():
				break
			var next_kind: int = _spawn_queue.pop_front()
			_queue_portal_spawn(next_kind, (base_edge + b_idx) % 4)
		_spawn_cd = WaveDirector.spawn_interval(wave, SaveData.difficulty)

	if _spawn_queue.is_empty() and _pending_portals.is_empty() and _pending_blasts.is_empty() and get_tree().get_nodes_in_group("enemies").is_empty():
		state = State.WAVE_CLEAR
		_wave_timer = WAVE_BREAK
		_boss_box.visible = false
		_boss_hp_map.clear()
		_reposition_hud_pills()
		_show_banner("领主击败！" if WaveDirector.is_boss_wave(wave) else "清场！")
		player.add_charge(0.18)
		_border_pulse = 1.0


func _update_burn_zones(delta: float) -> void:
	for i in range(_burn_zones.size() - 1, -1, -1):
		var bz := _burn_zones[i]
		bz["life"] = float(bz["life"]) - delta
		bz["tick"] = float(bz["tick"]) - delta
		if float(bz["tick"]) <= 0.0:
			bz["tick"] = 0.45
			var pos: Vector2 = bz["pos"]
			var rad := float(bz["r"])
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and e.get("alive") != false:
					if pos.distance_to(e.global_position) <= rad:
						e.take_hit(2, pos, 60.0, false)
		if float(bz["life"]) <= 0.0:
			_burn_zones.remove_at(i)


func _update_pending_blasts(delta: float) -> void:
	for i in range(_pending_blasts.size() - 1, -1, -1):
		var hz := _pending_blasts[i]
		hz["t"] = float(hz["t"]) - delta
		if float(hz["t"]) <= 0.0:
			_pending_blasts.remove_at(i)
			var pos: Vector2 = hz["pos"]
			var rad := float(hz["r"])
			add_trauma(0.32)
			Sfx.play("nova", 1.35, -5.0)
			if vfx != null:
				vfx.spawn_ring(pos, Color(1.0, 0.34, 0.16), 12.0, rad * 1.1, 0.25, 4.5)
				vfx.spawn_sparks(pos, Color(1.0, 0.56, 0.18), Vector2.ZERO, 16, 130.0, 290.0)
			if is_instance_valid(player) and player.alive and pos.distance_to(player.global_position) <= rad:
				player.take_damage(1, pos)


func _on_blast_armed(pos: Vector2, radius: float, duration: float) -> void:
	_pending_blasts.append({"pos": pos, "r": radius, "t": duration})
	if vfx != null:
		vfx.spawn_blast_zone(pos, radius, duration)


func _on_boss_enraged(enemy: Enemy) -> void:
	add_trauma(0.50)
	flash.color = Color(1.0, 0.22, 0.32, 1.0)
	flash.modulate.a = 0.28
	_show_banner("⚡ 领主二阶段 · 狂暴！")
	if vfx != null:
		vfx.spawn_ring(enemy.global_position, Color(1.0, 0.25, 0.42), 20.0, 125.0, 0.42, 5.5)
		vfx.spawn_text(enemy.global_position, "狂暴！", Color(1.0, 0.32, 0.45), 24)


func on_bullet_grazed(pos: Vector2) -> void:
	if state != State.PLAYING or not is_instance_valid(player) or not player.alive:
		return
	graze_count += 1
	var smult := float(Difficulty.get_tier(SaveData.difficulty)["score_mult"])
	score += int(round(50.0 * smult))
	player.add_charge(0.045)
	if combo >= 2:
		combo_timer = maxf(combo_timer, 1.8)
	Sfx.play("click", 1.55, -8.5)
	Haptics.pulse(8, 0.22)
	if vfx != null:
		vfx.spawn_graze(pos)
		vfx.spawn_text(pos, "擦弹!", UiTheme.ACCENT_CYAN, 16)
	_update_hud()


func _queue_portal_spawn(kind: int, edge_hint: int = -1) -> void:
	var pos := _pick_spawn_pos(kind, edge_hint)
	var col := Color(1.0, 0.32, 0.3)
	var rad := 24.0
	var dur := 0.38
	match kind:
		Enemy.Kind.SHOOTER:
			col = Color(0.75, 0.4, 1.0)
		Enemy.Kind.BRUISER:
			col = Color(1.0, 0.78, 0.22)
			rad = 30.0
		Enemy.Kind.DASHER:
			col = Color(1.0, 0.25, 0.7)
		Enemy.Kind.SPLITTER:
			col = Color(0.28, 0.9, 1.0)
		Enemy.Kind.BOMBER:
			col = Color(1.0, 0.44, 0.14)
			rad = 26.0
		Enemy.Kind.BOSS, Enemy.Kind.BOSS_TWIN, Enemy.Kind.BOSS_ARBITER:
			col = Color(0.75, 0.35, 1.0) if kind == Enemy.Kind.BOSS_ARBITER else (Color(0.28, 0.88, 1.0) if kind == Enemy.Kind.BOSS_TWIN else Color(1.0, 0.35, 0.18))
			rad = 44.0
			dur = 0.70
	if vfx != null:
		vfx.spawn_portal(pos, col, dur, rad)
	_pending_portals.append({"kind": kind, "pos": pos, "t": dur})


func _pick_spawn_pos(kind: int, edge_hint: int = -1) -> Vector2:
	if kind == Enemy.Kind.BOSS_TWIN:
		var side := -1.0 if (_spawn_queue.has(Enemy.Kind.BOSS_TWIN)) else 1.0
		return Vector2(arena.get_center().x + side * minf(160.0, arena.size.x * 0.26), arena.position.y + 115.0)
	if Enemy.is_boss_kind(kind):
		return Vector2(arena.get_center().x, arena.position.y + 110.0)
	for attempt in 6:
		var edge := edge_hint if (attempt == 0 and edge_hint >= 0) else (randi() % 4)
		var pos := Vector2.ZERO
		match edge:
			0: pos = Vector2(randf_range(arena.position.x + 36, arena.end.x - 36), arena.position.y + 28)
			1: pos = Vector2(randf_range(arena.position.x + 36, arena.end.x - 36), arena.end.y - 28)
			2: pos = Vector2(arena.position.x + 28, randf_range(arena.position.y + 36, arena.end.y - 36))
			_: pos = Vector2(arena.end.x - 28, randf_range(arena.position.y + 36, arena.end.y - 36))
		if pos.distance_to(player.global_position) > 165.0:
			return pos
	return Vector2(arena.position.x + 36, arena.position.y + 36)


func _materialize_enemy(kind: int, pos: Vector2, force_elite: bool = false) -> Enemy:
	var e: Enemy = ENEMY_SCENE.instantiate()
	world.add_child(e)
	var is_elite := force_elite or WaveDirector.roll_elite(wave, kind, SaveData.difficulty)
	e.setup(kind as Enemy.Kind, pos, player, arena, wave, SaveData.difficulty, is_elite)
	e.killed.connect(_on_enemy_killed)
	e.split_requested.connect(_on_enemy_split)
	e.blast_armed.connect(_on_blast_armed)
	if Enemy.is_boss_kind(kind):
		e.boss_hp_changed.connect(_on_boss_hp_changed)
		e.boss_enraged.connect(_on_boss_enraged)
		_boss_hp_map[e.get_instance_id()] = {"hp": e.hp, "max": e.max_hp}
		_refresh_boss_bar()
	_update_hud()
	return e


func _on_enemy_split(pos: Vector2, count: int) -> void:
	call_deferred("_spawn_split_minis", pos, count)


func _spawn_split_minis(pos: Vector2, count: int) -> void:
	if state != State.PLAYING:
		return
	for i in count:
		var offset := Vector2(cos(TAU * float(i) / float(count)), sin(TAU * float(i) / float(count))) * 18.0
		_materialize_enemy(Enemy.Kind.MINI, pos + offset)


func _on_boss_hp_changed(enemy: Enemy, cur: int, total: int) -> void:
	var eid := enemy.get_instance_id()
	if cur <= 0:
		_boss_hp_map.erase(eid)
	else:
		_boss_hp_map[eid] = {"hp": cur, "max": total}
	_refresh_boss_bar()


func _refresh_boss_bar() -> void:
	var sum_hp := 0
	var sum_max := 0
	for k in _boss_hp_map.keys():
		var entry: Dictionary = _boss_hp_map[k]
		sum_hp += int(entry["hp"])
		sum_max += int(entry["max"])
	if sum_hp <= 0 or sum_max <= 0:
		_boss_box.visible = false
		_reposition_hud_pills()
		return
	_boss_box.visible = true
	_boss_bar.max_value = sum_max
	_boss_bar.value = sum_hp
	_boss_label.text = WaveDirector.boss_title(wave)
	_boss_hp_label.text = "%d / %d" % [sum_hp, sum_max]
	_reposition_hud_pills()


func _on_controls(move: Vector2, fire: bool, special: bool) -> void:
	_move = move
	_fire = fire
	if special:
		_special = true


func _on_enemy_killed(enemy: Enemy, points: int) -> void:
	kills += 1
	combo += 1
	max_combo = maxi(max_combo, combo)
	combo_timer = 2.6
	var mult := 1 + mini(combo / 5, 4)
	var smult := float(Difficulty.get_tier(SaveData.difficulty)["score_mult"])
	var gained := int(round(float(points * mult) * smult))
	score += gained

	var is_boss := Enemy.is_boss_kind(enemy.kind)
	if is_boss:
		_boss_hp_map.erase(enemy.get_instance_id())
		_refresh_boss_bar()
		if enemy.kind == Enemy.Kind.BOSS_TWIN:
			for other in get_tree().get_nodes_in_group("enemies"):
				if other != enemy and is_instance_valid(other) and other.get("alive") != false and other.get("kind") == Enemy.Kind.BOSS_TWIN:
					other.enrage()
					_show_banner("裂空双子 · 狂暴！")
					if vfx != null:
						vfx.spawn_ring(other.global_position, Color(1.0, 0.25, 0.42), 20.0, 110.0, 0.4, 5.0)
						vfx.spawn_text(other.global_position, "狂暴！", Color(1.0, 0.32, 0.45), 24)

	var heavy := enemy.kind == Enemy.Kind.BRUISER or is_boss
	var charge_gain := 0.28 if is_boss else (0.15 if heavy else 0.10)
	player.add_charge(charge_gain)

	if upgrades.vampire_enabled():
		_vampire_counter += 1
		if _vampire_counter >= upgrades.vampire_threshold():
			_vampire_counter = 0
			if player.heal(1) and vfx:
				vfx.spawn_text(player.global_position, "+1 虹吸", Color(0.95, 0.42, 0.72), 20)

	if upgrades.has_synergy("thunder_blaze"):
		_trigger_chain_lightning(enemy.global_position, enemy)

	if vfx != null:
		vfx.spawn_death_burst(enemy.global_position, enemy.body.color, heavy)
		vfx.spawn_text(
			enemy.global_position,
			"+%d" % gained,
			Color(1.0, 0.88, 0.35) if mult >= 3 else Color(1.0, 0.96, 0.88),
			24 if heavy else 18
		)

	_maybe_spawn_pickup(enemy)

	add_trauma(0.65 if is_boss else (0.40 if heavy else 0.26))
	request_hitstop(0.08 if is_boss else (0.055 if heavy or combo >= 8 else 0.035))
	Haptics.kill(heavy)
	Sfx.play("combo", 1.0 + mini(combo, 12) * 0.03, -8.0)

	var show_combo := combo >= 2
	var was_visible := _combo_pill.visible
	_combo_pill.visible = show_combo
	if show_combo:
		_combo_text.text = "连击 x%d  ·  ×%d" % [combo, mult] if mult > 1 else "连击 x%d" % combo
	if was_visible != show_combo:
		_reposition_hud_pills()
	_update_hud()


func _trigger_chain_lightning(origin: Vector2, exclude: Node = null) -> void:
	if _in_chain_lightning:
		return
	_in_chain_lightning = true
	var hits := 0
	var dmg := maxi(1, upgrades.bullet_damage())
	for e in get_tree().get_nodes_in_group("enemies"):
		if hits >= 2:
			break
		if e == exclude or not is_instance_valid(e) or e.get("alive") == false:
			continue
		if origin.distance_to(e.global_position) <= 225.0:
			if vfx != null:
				vfx.spawn_arc(origin, e.global_position, Color(0.45, 0.88, 1.0))
			e.take_hit(dmg, origin, 140.0, false)
			hits += 1
	_in_chain_lightning = false


func _maybe_spawn_pickup(enemy: Enemy) -> void:
	var heal_m := float(Difficulty.get_tier(SaveData.difficulty)["heal_drop_mult"])
	if Enemy.is_boss_kind(enemy.kind):
		_spawn_pickup(Pickup.Kind.HEAL, enemy.global_position + Vector2(-24, 0))
		_spawn_pickup(Pickup.Kind.OVERDRIVE, enemy.global_position + Vector2(24, 0))
		for _i in 3:
			_spawn_pickup(Pickup.Kind.ENERGY, enemy.global_position)
		return
	var roll := randf()
	var low_hp := player.hp <= maxi(1, player.max_hp / 2)
	if enemy.is_elite:
		if roll < (0.34 if low_hp else 0.16) * heal_m:
			_spawn_pickup(Pickup.Kind.HEAL, enemy.global_position)
		elif roll < 0.55:
			_spawn_pickup(Pickup.Kind.OVERDRIVE, enemy.global_position)
		else:
			_spawn_pickup(Pickup.Kind.ENERGY, enemy.global_position)
		return
	if enemy.kind == Enemy.Kind.BRUISER:
		if roll < (0.28 if low_hp else 0.14) * heal_m:
			_spawn_pickup(Pickup.Kind.HEAL, enemy.global_position)
		elif roll < 0.42:
			_spawn_pickup(Pickup.Kind.OVERDRIVE, enemy.global_position)
		elif roll < 0.78:
			_spawn_pickup(Pickup.Kind.ENERGY, enemy.global_position)
	elif roll < (0.06 if low_hp else 0.025) * heal_m:
		_spawn_pickup(Pickup.Kind.HEAL, enemy.global_position)
	elif roll < 0.08:
		_spawn_pickup(Pickup.Kind.OVERDRIVE, enemy.global_position)
	elif roll < 0.30:
		_spawn_pickup(Pickup.Kind.ENERGY, enemy.global_position)


func _spawn_pickup(kind: Pickup.Kind, pos: Vector2) -> void:
	var p := Pickup.new()
	world.add_child(p)
	p.setup(kind, pos)
	p.collected.connect(_on_pickup_collected)


func _on_pickup_collected(pickup: Pickup, kind: Pickup.Kind) -> void:
	Haptics.pickup()
	match kind:
		Pickup.Kind.ENERGY:
			player.add_charge(0.14)
			score += 25
			Sfx.play("click", 1.35, -7.0)
			if vfx:
				vfx.spawn_text(pickup.global_position, "+能量", Color(0.4, 0.9, 1.0), 17)
		Pickup.Kind.HEAL:
			Sfx.play("ready", 1.15, -4.0)
			if player.heal(1):
				if vfx:
					vfx.spawn_text(pickup.global_position, "+1 生命", Color(0.32, 0.96, 0.56), 20)
					vfx.spawn_ring(player.global_position, Color(0.32, 0.96, 0.56), 14.0, 52.0, 0.28, 3.0)
			else:
				score += 150
				if vfx:
					vfx.spawn_text(pickup.global_position, "满血 +150", Color(0.32, 0.96, 0.56), 18)
		Pickup.Kind.OVERDRIVE:
			player.activate_overdrive(5.5)
			Sfx.play("wave", 1.25, -3.0)
			add_trauma(0.25)
			if vfx:
				vfx.spawn_text(pickup.global_position, "烈焰过载！", Color(1.0, 0.85, 0.25), 22)
				vfx.spawn_ring(player.global_position, Color(1.0, 0.82, 0.25), 16.0, 74.0, 0.32, 4.0)
	_update_hud()


func enemy_impact(pos: Vector2, dir: Vector2, died: bool, _heavy: bool, dmg: int = 1, is_crit: bool = false) -> void:
	if died:
		return
	add_trauma(0.20 if is_crit else 0.11)
	if is_crit and upgrades.has_synergy("thunder_blaze"):
		_trigger_chain_lightning(pos)
	if vfx != null:
		vfx.spawn_sparks(
			pos,
			Color(1.0, 0.92, 0.35) if is_crit else Color(1.0, 0.72, 0.32),
			dir,
			10 if is_crit else 5,
			120.0,
			260.0 if is_crit else 180.0
		)
		if is_crit:
			vfx.spawn_text(pos, "暴击 %d!" % dmg, Color(1.0, 0.92, 0.32), 20)
	if is_crit:
		Haptics.crit()
	else:
		Haptics.hit()


func spawn_ricochet_arc(a: Vector2, b: Vector2) -> void:
	if vfx != null:
		vfx.spawn_arc(a, b, Color(0.58, 0.84, 1.0))


func spawn_player_thruster(pos: Vector2, dir: Vector2, overdrive: bool, tint: Color = Color(1.0, 0.52, 0.18)) -> void:
	if vfx != null:
		vfx.spawn_thruster(pos, dir, overdrive, tint)


func player_special_nova(center: Vector2) -> void:
	var r_mult := upgrades.nova_radius_mult()
	var dmg_bonus := upgrades.nova_damage_bonus()
	var inner_r := 225.0 * r_mult
	var outer_r := 340.0 * r_mult
	var has_double := upgrades.level_of("nova_plus") > 0

	flash.color = Color(1.0, 0.72, 0.25, 1.0)
	flash.modulate.a = 0.52
	add_trauma(0.85)
	_border_pulse = 1.0
	request_hitstop(0.085)
	Haptics.nova()
	if vfx != null:
		vfx.spawn_nova(center, outer_r, has_double)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d: float = center.distance_to(e.global_position)
		if d < inner_r:
			e.take_hit(5 + dmg_bonus, center, 380.0, true)
		elif d < outer_r:
			e.take_hit(3 + dmg_bonus / 2, center, 250.0, false)
	for c in world.get_children():
		if c is Bullet and not c.from_player:
			c.queue_free()

	if upgrades.has_synergy("aftershock_nova"):
		var burn_r := 155.0 * r_mult
		_burn_zones.append({"pos": center, "r": burn_r, "life": 3.5, "tick": 0.25})
		if vfx != null:
			vfx.spawn_burn_zone(center, burn_r, 3.5)
			vfx.spawn_text(center + Vector2(0, -28), "灼烧余震！", Color(1.0, 0.62, 0.22), 20)


func _on_player_shield_blocked(_shield_left: int, pos: Vector2) -> void:
	add_trauma(0.35)
	flash.color = Color(0.3, 0.88, 1.0, 1.0)
	flash.modulate.a = 0.28
	var has_echo := upgrades.has_synergy("aegis_siphon")
	if vfx != null:
		vfx.spawn_ring(pos, Color(0.32, 0.92, 1.0), 18.0, 190.0 if has_echo else 82.0, 0.34, 5.0 if has_echo else 4.0)
		vfx.spawn_text(pos, "圣盾回响!" if has_echo else "护盾抵挡!", Color(0.45, 0.95, 1.0), 22)
	if has_echo:
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and pos.distance_to(e.global_position) <= 195.0:
				e.take_hit(3, pos, 340.0, false)
		for c in world.get_children():
			if c is Bullet and not c.from_player and pos.distance_to(c.global_position) <= 240.0:
				c.queue_free()
	_update_hud()


func _on_player_hurt(_hp_left: int, _max_hp: int) -> void:
	add_trauma(0.55)
	flash.color = Color(1.0, 0.15, 0.2, 1.0)
	flash.modulate.a = 0.42
	combo = 0
	combo_timer = 0.0
	_combo_pill.visible = false
	_reposition_hud_pills()
	_update_hud()


func _on_player_died() -> void:
	state = State.GAMEOVER
	_clear_hitstop()
	Sfx.play("over")
	Bgm.to_gameover()
	var rec := SaveData.save_run(score, wave, max_combo, kills)
	pad.visible = false
	btn_pause.visible = false
	_boss_box.visible = false
	_combo_pill.visible = false
	_overdrive_pill.visible = false
	over_panel.visible = true

	var new_rec := bool(rec["new_best_score"]) or bool(rec["new_best_wave"])
	_over_badge_pill.visible = new_rec
	var ship_name := str(upgrades.ship.get("name", "烈焰先锋"))
	var diff_name := str(Difficulty.get_tier(SaveData.difficulty)["name"])
	_over_ship_sub.text = "战机：%s   ·   难度：%s   ·   擦弹 %d 次" % [ship_name, diff_name, graze_count]

	if _over_stat_vals.size() >= 4:
		_over_stat_vals[0].text = str(score)
		_over_stat_subs[0].text = "历史最高 %d" % SaveData.best_score
		_over_stat_vals[1].text = "第 %d 波" % wave
		_over_stat_subs[1].text = "历史最高 %d 波" % SaveData.best_wave
		_over_stat_vals[2].text = str(kills)
		_over_stat_subs[2].text = "累计 %d 杀" % SaveData.total_kills
		_over_stat_vals[3].text = "x%d" % max_combo
		_over_stat_subs[3].text = "历史 x%d" % SaveData.best_combo

	var tags := upgrades.summary_tags()
	_over_build_label.text = ("本局流派：" + "  ·  ".join(tags)) if not tags.is_empty() else "本局流派：初始火力"
	add_trauma(0.75)


func _on_special_changed(charge: float, ready: bool) -> void:
	special_bar.value = charge * 100.0
	pad.set_special_charge(charge, ready)


func _on_overdrive_changed(time_left: float) -> void:
	var show := time_left > 0.05
	var was := _overdrive_pill.visible
	_overdrive_pill.visible = show
	if show:
		_overdrive_text.text = "⚡ 烈焰过载  %.1fs" % time_left
	if was != show:
		_reposition_hud_pills()


func _update_hud() -> void:
	_hud_score.text = str(score)
	var remain := _spawn_queue.size() + _pending_portals.size() + get_tree().get_nodes_in_group("enemies").size()
	_hud_wave.text = "第 %d 波 · 剩 %d" % [wave, remain] if remain > 0 else "第 %d 波" % wave
	var sh := (" +%d盾" % player.shield) if player.shield > 0 else ""
	_hp_text.text = "生命 %d/%d%s" % [player.hp, player.max_hp, sh]
	if _hp_meter != null:
		_hp_meter.set_values(player.hp, player.max_hp, player.shield)


func _show_banner(text: String) -> void:
	_banner_text.text = text
	_banner_ribbon.visible = true
	_banner_ribbon.modulate.a = 0.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_ribbon, "modulate:a", 1.0, 0.14)
	_banner_tween.tween_interval(0.80)
	_banner_tween.tween_property(_banner_ribbon, "modulate:a", 0.0, 0.32)
	_banner_tween.tween_callback(func(): _banner_ribbon.visible = false)


func _toggle_pause() -> void:
	if state == State.PLAYING or state == State.WAVE_CLEAR:
		_state_before_pause = state
		state = State.PAUSED
		_clear_hitstop()
		var ship_name := str(upgrades.ship.get("name", "烈焰先锋"))
		var diff_name := str(Difficulty.get_tier(SaveData.difficulty)["name"])
		_pause_meta.text = "第 %d 波  ·  %s  ·  %s  ·  擦弹 %d" % [wave, diff_name, ship_name, graze_count]
		var tags := upgrades.summary_tags()
		_pause_build_label.text = ("当前强化：" + " · ".join(tags)) if not tags.is_empty() else "当前强化：尚未选择强化"
		_refresh_setting_buttons()
		pause_panel.visible = true
		get_tree().paused = true
		Sfx.play("click")
	elif state == State.PAUSED:
		pause_panel.visible = false
		get_tree().paused = false
		state = _state_before_pause
		Sfx.play("click")


func _bind_system_back() -> void:
	var win := get_window()
	if win != null and not win.go_back_requested.is_connected(_on_system_back):
		win.go_back_requested.connect(_on_system_back)
	if not tree_exiting.is_connected(_unbind_system_back):
		tree_exiting.connect(_unbind_system_back)


func _unbind_system_back() -> void:
	var win := get_window()
	if win != null and win.go_back_requested.is_connected(_on_system_back):
		win.go_back_requested.disconnect(_on_system_back)


func _on_system_back() -> void:
	if state == State.PLAYING or state == State.WAVE_CLEAR or state == State.PAUSED:
		_toggle_pause()
	elif state == State.GAMEOVER:
		_to_title()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		_on_system_back()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _banner_tween != null:
		_banner_tween.kill()
		_banner_tween = null
	_clear_hitstop()
	get_tree().paused = false
