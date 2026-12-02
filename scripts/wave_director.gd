extends RefCounted
class_name WaveDirector

## Builds high-tempo squad-burst wave compositions with 3 rotating Boss archetypes,
## Bomber hazard enemies, and difficulty scaling tuned for Flow state.

static func is_boss_wave(wave: int) -> bool:
	return wave > 0 and wave % 5 == 0


static func boss_archetype(wave: int) -> int:
	var idx := (maxi(1, int(wave / 5)) - 1) % 3
	match idx:
		0:
			return Enemy.Kind.BOSS
		1:
			return Enemy.Kind.BOSS_TWIN
		_:
			return Enemy.Kind.BOSS_ARBITER


static func boss_title(wave: int) -> String:
	var tier := maxi(1, int(wave / 5))
	match boss_archetype(wave):
		Enemy.Kind.BOSS_TWIN:
			return "裂空双子 · Lv.%d" % tier
		Enemy.Kind.BOSS_ARBITER:
			return "星穹裁决者 · Lv.%d" % tier
		_:
			return "烈焰领主 · Lv.%d" % tier


static func build_queue(wave: int, diff_id: String = "overclock") -> Array[int]:
	var diff := Difficulty.get_tier(diff_id)
	var mult := float(diff["spawn_count_mult"])
	var q: Array[int] = []
	if is_boss_wave(wave):
		var bkind := boss_archetype(wave)
		if bkind == Enemy.Kind.BOSS_TWIN:
			q.append(Enemy.Kind.BOSS_TWIN)
			q.append(Enemy.Kind.BOSS_TWIN)
		else:
			q.append(bkind)
		var escorts := int(round((4.0 + float(mini(wave / 5, 4)) * 2.0) * mult))
		for i in escorts:
			match i % 4:
				0: q.append(Enemy.Kind.CHASER)
				1: q.append(Enemy.Kind.SHOOTER)
				2: q.append(Enemy.Kind.DASHER)
				_: q.append(Enemy.Kind.BOMBER)
		return q

	var chasers := int(round((5.0 + float(wave) * 1.45) * mult))
	var shooters := int(round((2.0 + float(wave) * 0.75) * mult))
	var dashers := 0 if wave < 2 else int(round((1.5 + float(wave - 1) * 0.65) * mult))
	var bombers := 0 if wave < 3 else int(round((1.2 + float(wave - 2) * 0.55) * mult))
	var bruisers := 0 if wave < 3 else int(round((1.0 + float(wave - 2) * 0.45) * mult))
	var splitters := 0 if wave < 4 else int(round((1.2 + float(wave - 3) * 0.50) * mult))

	for _i in maxi(chasers, 1):
		q.append(Enemy.Kind.CHASER)
	for _i in maxi(shooters, 1):
		q.append(Enemy.Kind.SHOOTER)
	for _i in dashers:
		q.append(Enemy.Kind.DASHER)
	for _i in bombers:
		q.append(Enemy.Kind.BOMBER)
	for _i in bruisers:
		q.append(Enemy.Kind.BRUISER)
	for _i in splitters:
		q.append(Enemy.Kind.SPLITTER)
	q.shuffle()
	return q


static func burst_size(wave: int, diff_id: String = "overclock") -> int:
	if is_boss_wave(wave):
		return 2
	var diff := Difficulty.get_tier(diff_id)
	var base := 2 + int(wave / 3) + int(diff["burst_bonus"])
	return clampi(base, 2, 6)


static func spawn_interval(wave: int, diff_id: String = "overclock") -> float:
	var diff := Difficulty.get_tier(diff_id)
	var rate := float(diff["spawn_rate_mult"])
	if is_boss_wave(wave):
		return maxf(1.0, 2.2 / rate)
	var base := maxf(0.55, 1.38 - float(wave) * 0.055)
	return maxf(0.42, base / rate)


static func roll_elite(wave: int, kind: int, diff_id: String = "overclock") -> bool:
	if wave < 2 or Enemy.is_boss_kind(kind) or kind == Enemy.Kind.MINI:
		return false
	var diff := Difficulty.get_tier(diff_id)
	var chance := minf(0.48, float(diff["elite_chance"]) + float(wave - 2) * 0.015)
	return randf() < chance
