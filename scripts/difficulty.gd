extends RefCounted
class_name Difficulty

const TIERS: Array[Dictionary] = [
	{
		"id": "standard",
		"name": "标准",
		"desc": "紧凑热身 · 1.0× 得分",
		"color": Color(0.32, 0.88, 1.0),
		"spawn_count_mult": 1.0,
		"burst_bonus": 0,
		"spawn_rate_mult": 1.0,
		"enemy_hp_mult": 1.0,
		"enemy_speed_mult": 1.0,
		"bullet_speed_mult": 1.0,
		"boss_hp_mult": 1.0,
		"elite_chance": 0.10,
		"heal_drop_mult": 1.0,
		"score_mult": 1.0,
	},
	{
		"id": "overclock",
		"name": "狂热",
		"desc": "心流推荐 · 密集弹幕 · 1.3× 得分",
		"color": Color(1.0, 0.56, 0.20),
		"spawn_count_mult": 1.32,
		"burst_bonus": 1,
		"spawn_rate_mult": 1.28,
		"enemy_hp_mult": 1.25,
		"enemy_speed_mult": 1.15,
		"bullet_speed_mult": 1.16,
		"boss_hp_mult": 1.30,
		"elite_chance": 0.18,
		"heal_drop_mult": 0.78,
		"score_mult": 1.3,
	},
	{
		"id": "inferno",
		"name": "炼狱",
		"desc": "极限走位 · 高压弹幕 · 1.7× 得分",
		"color": Color(1.0, 0.24, 0.36),
		"spawn_count_mult": 1.65,
		"burst_bonus": 2,
		"spawn_rate_mult": 1.55,
		"enemy_hp_mult": 1.55,
		"enemy_speed_mult": 1.28,
		"bullet_speed_mult": 1.32,
		"boss_hp_mult": 1.65,
		"elite_chance": 0.28,
		"heal_drop_mult": 0.55,
		"score_mult": 1.7,
	},
]


static func get_tier(id: String) -> Dictionary:
	for t in TIERS:
		if str(t["id"]) == id:
			return t
	return TIERS[1]
