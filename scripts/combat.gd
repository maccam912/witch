extends Node2D
## Owns a run's two weaving wands, local creatures, shots and their visual effects.
## All positions and velocities are in the terrain's native pixel space.

signal hurt(amount: int, source: String)
signal kill(pos: Vector2, value: int)
signal sound(cue: String)

const Sprites = preload("res://scripts/sprites.gd")
const RUNES = {
	"bolt": {"name": "Thorn", "cost": 5, "color": Color("c5ed84"), "mod": false,
		"desc": "A swift dart that pierces one foe.", "speed": 280, "damage": 14},
	"dig": {"name": "Burrow", "cost": 0, "color": Color("f6c36f"), "mod": false,
		"desc": "Carves a tunnel at short range. Free to cast.", "speed": 255, "damage": 7},
	"fire": {"name": "Cinder", "cost": 10, "color": Color("ff874e"), "mod": false,
		"desc": "Sets foes, oil and timber alight.", "speed": 205, "damage": 19},
	"frost": {"name": "Rime", "cost": 9, "color": Color("9debff"), "mod": false,
		"desc": "Slows foes and turns water to ice.", "speed": 243, "damage": 17},
	"water": {"name": "Rain", "cost": 6, "color": Color("55baff"), "mod": false,
		"desc": "Douses flames and soaks foes for lightning.", "speed": 196, "damage": 13},
	"spark": {"name": "Storm", "cost": 15, "color": Color("ffe797"), "mod": false,
		"desc": "Arcs between foes. Stronger when wet.", "speed": 350, "damage": 22},
	"acid": {"name": "Vitriol", "cost": 12, "color": Color("adff50"), "mod": false,
		"desc": "Spills acid that eats through stone.", "speed": 175, "damage": 24},
	"bomb": {"name": "Sunseed", "cost": 20, "color": Color("ff6250"), "mod": false,
		"desc": "A heavy, arcing bomb. Stay clear of the blast!", "speed": 172, "damage": 48},
	"moon": {"name": "Phantom", "cost": 13, "color": Color("cfacff"), "mod": false,
		"desc": "Slips through walls and every foe in its path.", "speed": 183, "damage": 17},
	"fork": {"name": "Trident", "cost": 9, "color": Color("86f4c2"), "mod": true,
		"desc": "Split the next cast into three lighter shots."},
	"seek": {"name": "Dowsing", "cost": 5, "color": Color("ffafec"), "mod": true,
		"desc": "Bend the next shot toward nearby foes."},
	"bounce": {"name": "Skip", "cost": 4, "color": Color("95bdff"), "mod": true,
		"desc": "Bounce the next shot off stone twice."},
	"burst": {"name": "Flare", "cost": 10, "color": Color("ff915b"), "mod": true,
		"desc": "Add a blast on impact. Watch your distance!"},
	"echo": {"name": "Echo", "cost": 10, "color": Color("c094fa"), "mod": true,
		"desc": "Repeat the next shot after a short beat."},
	"heavy": {"name": "Titan", "cost": 11, "color": Color("ffc272"), "mod": true,
		"desc": "Double the next shot's power but slow it down."},
}
const SPELLS = ["bolt", "dig", "fire", "frost", "water", "spark", "acid", "bomb", "moon"]
const MODS = ["fork", "seek", "bounce", "burst", "echo", "heavy"]
const WOODS = ["Alder", "Yew", "Hemlock", "Rowan", "Aspen", "Holly", "Juniper", "Elm"]
const TITLES = ["Crook", "Spindle", "Bough", "Twig", "Scepter", "Quill"]
const KEEPERS = {1: "ram", 3: "orchid", 5: "raven", 6: "boss"}
const HP = {"moth": 22, "toad": 38, "briar": 31, "wisp": 24, "owl": 47,
	"ram": 840, "orchid": 1140, "raven": 1380, "boss": 1800}
const RADIUS = {"moth": 6, "toad": 7, "briar": 7, "wisp": 7, "owl": 8,
	"ram": 16, "orchid": 17, "raven": 16, "boss": 19}
const SOURCES = {"moth": "Silk moth", "toad": "Acid toad", "briar": "Briar",
	"wisp": "Storm wisp", "owl": "Frost owl", "boss": "Moon Queen",
	"ram": "The Salt Ram", "orchid": "Lady Belladonna", "raven": "Gloamwing"}
const ARRIVAL_WARNING := 0.75
const SPECIES = [
	["moth", "moth", "toad", "briar", "wisp"],
	["moth", "toad", "wisp", "wisp", "owl"],
	["moth", "wisp", "briar", "briar", "toad"],
	["toad", "toad", "briar", "moth", "wisp", "owl"],
	["owl", "moth", "toad", "wisp", "wisp"],
	["moth", "owl", "briar", "wisp", "toad", "owl"],
	["owl", "wisp", "moth", "briar", "owl", "toad"],
]

var wands: Array = []
var active := 0
var power := 1.0
var efficiency := 1.0
var aim_dir := Vector2.RIGHT
var boss_dead := false
var mobs: Array = []
var shots: Array = []

var _terrain
var _depth := 0
var _rng := RandomNumberGenerator.new()
var _loot := RandomNumberGenerator.new()
var _fx := RandomNumberGenerator.new()
var _hero := Vector2.ZERO
var _time := 0.0
var _serial := 0
var _nearby: Array = []
var _echoes: Array = []
var _arrivals: Array = []
var _strikes: Array = []
var _particles: Array = []
var _rings: Array = []
var _arcs: Array = []


func configure(terrain: Node2D, run_seed: int, depth: int) -> void:
	_terrain = terrain
	_depth = depth
	_rng.seed = hash([run_seed, depth, "denizens"])
	_loot.seed = hash([run_seed, depth, "hazel"])
	_hero = terrain.spawn
	aim_dir = Vector2.RIGHT
	_time = 0.0
	_serial = 0
	boss_dead = false
	for list in [mobs, shots, _nearby, _echoes, _arrivals, _strikes, _particles, _rings, _arcs]:
		list.clear()
	if wands.is_empty():
		wands = [
			_wand("Willow", ["bolt", "bolt", ""], 0.17, 0.18, 78, 23.0),
			_wand("Molewood", ["dig", "dig", ""], 0.14, 0.08, 65, 19.0),
		]
	for pos in terrain.nests:
		_spawn(_species(), pos)
	queue_redraw()


func _wand(title: String, slots: Array, delay: float, recharge: float, capacity: int, regen: float) -> Dictionary:
	return {"name": title, "slots": slots, "delay": delay, "recharge": recharge,
		"max_mana": capacity, "regen": regen, "mana": float(capacity),
		"cursor": _next_spell(slots, 0), "wait": 0.0}


func make_wand(tier: int) -> Dictionary:
	var level := clampi(tier, 0, 6)
	var title := "%s %s" % [WOODS[_loot.randi_range(0, WOODS.size() - 1)],
		TITLES[_loot.randi_range(0, TITLES.size() - 1)]]
	var count := clampi(_loot.randi_range(3, 4) + floori(level / 3.0), 3, 5)
	var slots := [_random_mod(), _random_spell()]
	while slots.size() < count:
		slots.append("" if _loot.randf() < 0.24 else roll_rune())
	var speed := _loot.randf_range(0.0, 1.0)
	var delay := snappedf(0.215 - speed * 0.095 - 0.005 * level, 0.01)
	var recharge := snappedf(_loot.randf_range(0.13, 0.42) - 0.01 * level, 0.01)
	var capacity := _loot.randi_range(70, 105) + 5 * level
	var regen := roundf(32.0 - speed * 9.0 + 3.8 * level + _loot.randf_range(-3.0, 4.0))
	return _wand(title, slots, delay, recharge, capacity, regen)


func _random_mod() -> String:
	return MODS[_loot.randi_range(0, MODS.size() - 1)]


func _random_spell() -> String:
	return SPELLS[_loot.randi_range(0, SPELLS.size() - 1)]


func roll_rune() -> String:
	return _random_mod() if _loot.randf() < 0.40 else _random_spell()


func switch_wand(index: int) -> void:
	if index >= 0 and index < wands.size():
		active = index


func reset_wand(index: int) -> void:
	var wand: Dictionary = wands[index]
	wand.cursor = _next_spell(wand.slots, 0)


func _next_spell(slots: Array, start: int) -> int:
	for offset in slots.size():
		var index := (start + offset) % slots.size()
		if slots[index] in SPELLS:
			return index
	return 0


func _modifiers(slots: Array, index: int) -> Array:
	var mods: Array = []
	# Collect preceding modifiers back to the previous projectile, wrapping around.
	if slots[index] in SPELLS:
		for offset in range(1, slots.size()):
			var id: String = slots[posmod(index - offset, slots.size())]
			if id in SPELLS:
				break
			if id in MODS:
				mods.append(id)
	return mods


func _cast() -> void:
	var wand: Dictionary = wands[active]
	if wand.wait > 0:
		return
	var slots: Array = wand.slots
	var index := _next_spell(slots, wand.cursor)
	var rune: String = slots[index] if slots[index] in SPELLS else "dig"
	var mods := _modifiers(slots, index)
	var cost: int = RUNES[rune].cost
	for id in mods:
		cost += RUNES[id].cost
	if wand.mana < cost:
		if "dig" not in slots:
			return
		# An empty reserve must never strand the witch underground.
		rune = "dig"
		cost = 0
		mods.clear()
	else:
		wand.cursor = _next_spell(slots, index + 1)
	wand.mana -= cost
	wand.wait = wand.delay + (wand.recharge if wand.cursor <= index else 0.0)
	_volley(rune, mods, aim_dir)
	for repeat in mods.count("echo"):
		_echoes.append({"timer": 0.13 * (repeat + 1), "rune": rune, "mods": mods, "aim": aim_dir})


func _volley(rune: String, mods: Array, direction: Vector2) -> void:
	var forks := mods.count("fork")
	var weight := mods.count("heavy")
	var speed: float = RUNES[rune].speed * pow(0.77, weight)
	var damage: float = RUNES[rune].damage * power * (1.0 + weight) / (1.0 + forks * 0.66)
	for i in range(-forks, forks + 1):
		var vel := direction.rotated(i * 0.185) * speed
		var shot := _new_shot(_hero, vel, rune, damage)
		shot.bounces = mods.count("bounce") * 2
		shot.seek = mods.count("seek")
		shot.burst = mods.count("burst")
		shot.weight = weight
	sound.emit("cast")
	_sparks(_hero + direction * 10.0, RUNES[rune].color, 3, 32.0)


func _new_shot(pos: Vector2, vel: Vector2, rune: String, damage: float, foe := "") -> Dictionary:
	var reach := 70.0 if rune == "dig" else 300.0
	var shot := {"pos": pos, "vel": vel, "rune": rune, "damage": damage,
		"foe": foe, "life": reach / vel.length(), "seen": {}, "bounces": 0,
		"seek": 0, "burst": 0, "weight": 0}
	shots.append(shot)
	return shot


func _species() -> String:
	var pool: Array = SPECIES[_depth]
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _spawn(kind: String, pos: Vector2) -> void:
	_serial += 1
	var keeper := kind in KEEPERS.values()
	var hp: float = HP[kind] * (1.0 if keeper else 1.0 + _depth * 0.13)
	mobs.append({"id": _serial, "kind": kind, "pos": pos, "vel": Vector2.ZERO,
		"keeper": keeper,
		"hp": hp, "max_hp": hp, "radius": RADIUS[kind], "facing": 1.0,
		"phase": 0, "clock": _rng.randf_range(0.0, TAU), "burn": 0.0, "wet": 0.0,
		"slow": 0.0, "hazard": 0.15, "flash": 0.0, "contact": 0.0,
		"sight": 0.0, "sees": false, "attack": _rng.randf_range(0.85, 1.8),
		"locked": Vector2.ZERO, "dash": 0.0})


func summon_boss(pos: Vector2) -> void:
	if boss_dead or boss_hp() > 0.0:
		return
	# Leave room at the gate for a fair opening volley on a small screen.
	var side := 1 if pos.x >= _hero.x else -1
	var perch := pos + Vector2(98 * side, -64)
	if not _fits(perch, 20):
		perch = pos - Vector2(0, 55)
		_terrain.blast(perch, 24.0, "dig")
	_spawn(KEEPERS.get(_depth, "boss"), perch)
	sound.emit("boss")


func boss_name() -> String:
	return SOURCES[KEEPERS[_depth]] if KEEPERS.has(_depth) else ""


func boss_hp() -> float:
	for mob in mobs:
		if mob.keeper:
			return maxf(0.0, mob.hp / mob.max_hp)
	return 0.0


func summon_wave(center: Vector2, wave: int) -> void:
	# Spread the arrivals through each verse of the bell. Sometimes the final
	# pair comes together, but each appears with the same visible warning.
	var beats := [0.0, _rng.randf_range(2.6, 3.8)]
	if wave >= 2:
		beats = [0.0, 2.4, 4.4 if _rng.randf() < 0.6 else 2.9]
	for beat in beats:
		_arrivals.append({"center": center, "delay": beat + ARRIVAL_WARNING, "pos": Vector2.ZERO})


func _arrival_site(center: Vector2) -> Vector2:
	var found := Vector2.ZERO
	for attempt in 36:
		var angle := _rng.randf_range(-PI, PI)
		var pos := center + Vector2.from_angle(angle) * _rng.randf_range(78, 148)
		if not _fits(pos, 8):
			continue
		found = pos
		if _terrain.clear_line(center, pos):
			break
	return found


func _tick_arrivals(delta: float) -> void:
	for i in range(_arrivals.size() - 1, -1, -1):
		var event: Dictionary = _arrivals[i]
		event.delay -= delta
		if event.delay > ARRIVAL_WARNING:
			continue
		if event.pos == Vector2.ZERO:
			var close := _hero.distance_to(event.center) < 118
			event.pos = _arrival_site(_hero if close else event.center)
			if event.pos == Vector2.ZERO:
				_arrivals.remove_at(i)
				continue
		if event.delay > 0:
			continue
		_arrivals.remove_at(i)
		# The player can mine, fly or freeze water after the warning appears.
		if _hero.distance_to(event.pos) < 24 or not _fits(event.pos, 8):
			continue
		var kind := _species()
		if kind in ["briar", "toad"]:
			kind = "moth" if _depth < 2 or _rng.randf() < 0.6 else "wisp"
		_spawn(kind, event.pos)
		_ring(event.pos, 17.0, Color("ffba94"))


func step(delta: float, hero_pos: Vector2, aim: Vector2, firing: bool) -> void:
	_time += delta
	_hero = hero_pos
	_tick_arrivals(delta)
	_tick_strikes(delta)
	for wand in wands:
		wand.wait = maxf(0.0, wand.wait - delta)
		wand.mana = minf(wand.max_mana, wand.mana + delta * wand.regen * efficiency)
	_nearby.clear()
	for mob in mobs:
		if mob.pos.distance_squared_to(_hero) < 345.0 ** 2 or mob.keeper:
			_nearby.append(mob)
			_tick_mob(mob, delta)
	if firing:
		aim_dir = _assist(aim)
		_cast()
	elif not aim.is_zero_approx():
		aim_dir = aim.normalized()
	for echo in _echoes:
		echo.timer -= delta
		if echo.timer <= 0:
			_volley(echo.rune, echo.mods, echo.aim)
	_echoes = _echoes.filter(func(e): return e.timer > 0)
	for i in range(shots.size() - 1, -1, -1):
		if not _advance(shots[i], delta):
			shots.remove_at(i)
	for i in range(mobs.size() - 1, -1, -1):
		if mobs[i].hp <= 0:
			mobs.remove_at(i)
	_tick_fx(delta)
	queue_redraw()


func _assist(aim: Vector2) -> Vector2:
	var auto := aim.is_zero_approx()
	var desired := aim.normalized()
	var best := INF
	var result := aim_dir if auto else desired
	var wand: Dictionary = wands[active]
	var rune: String = wand.slots[wand.cursor]
	if rune not in SPELLS:
		rune = "dig"
	if not auto and rune == "dig":
		return desired
	for mob in _nearby:
		if mob.hp <= 0 or not mob.sees:
			continue
		var offset: Vector2 = mob.pos - _hero
		var distance := offset.length()
		var alignment := desired.dot(offset.normalized())
		if not auto and alignment < 0.985:
			continue
		var score := distance if auto else distance + (1.0 - alignment) * 6500
		if score < best:
			var weight := _modifiers(wand.slots, wand.cursor).count("heavy")
			var speed: float = RUNES[rune].speed * pow(0.77, weight)
			var flight := distance / speed
			var lead: Vector2 = mob.vel * minf(flight, 0.33)
			var target := offset + lead.limit_length(14.0)
			# Aim the low ballistic arc. Give manual directions fine control.
			if auto and rune in ["water", "acid", "bomb"]:
				var drop := flight * flight * (80.0 if rune == "bomb" else 37.0)
				target.y -= minf(distance * 0.65, drop)
			result = target.normalized()
			best = score
	return result if not result.is_zero_approx() else Vector2.RIGHT


func _fits(pos: Vector2, radius: float) -> bool:
	return not (_terrain.solid(pos) or _terrain.solid(pos + Vector2(0, radius))
		or _terrain.solid(pos - Vector2(0, radius)) or _terrain.solid(pos + Vector2(radius, 0))
		or _terrain.solid(pos - Vector2(radius, 0)))


func _tick_mob(mob: Dictionary, delta: float) -> void:
	var kind: String = mob.kind
	var boss: bool = mob.keeper
	var to_hero: Vector2 = _hero - mob.pos
	var dist := to_hero.length()
	var direction := to_hero.normalized() if dist > 0.01 else Vector2.DOWN
	mob.facing = 1.0 if direction.x >= 0 else -1.0
	mob.flash = maxf(0.0, mob.flash - delta)
	mob.contact -= delta
	mob.hazard -= delta
	mob.burn -= delta
	mob.slow -= delta
	mob.wet -= delta
	if mob.hazard <= 0:
		mob.hazard = 0.20
		if not boss:
			_environment(mob)
		if mob.hp <= 0:
			return
	mob.sight -= delta
	if mob.sight <= 0:
		mob.sight = 0.13
		mob.sees = dist < 225 and _terrain.clear_line(mob.pos, _hero)
	if mob.contact <= 0 and dist < mob.radius + 5:
		hurt.emit((8 + _depth if boss else 6 + _depth), SOURCES[kind])
		mob.contact = 0.95
	var dt := delta * (0.45 if mob.slow > 0 else 1.0)
	mob.clock += dt
	mob.dash -= dt
	if mob.sees or mob.locked != Vector2.ZERO:
		mob.attack -= dt
		if mob.attack < _windup(mob) and mob.locked == Vector2.ZERO:
			mob.locked = direction
		if mob.attack <= 0:
			_attack(mob, dist)
			mob.locked = Vector2.ZERO
	var vel: Vector2 = mob.vel
	if kind in ["toad", "briar"]:
		vel.y = minf(vel.y + 225 * dt, 122)
		vel.x = move_toward(vel.x, 0.0, 55 * dt)
	elif kind == "moth":
		if mob.dash <= 0:
			var drift := Vector2(sin(mob.clock * 2.0), cos(mob.clock * 3.0))
			var target: Vector2 = drift * 19 + (direction * 39.0 if mob.sees else Vector2.ZERO)
			vel = vel.move_toward(target, 145 * dt)
	elif kind == "ram" and mob.dash > 0:
		_sparks(mob.pos - vel.normalized() * 12.0, RUNES.frost.color, 1, 52.0)
	elif boss and kind != "boss" and mob.sees:
		# Each keeper has a different preferred part of the arena.
		var perch := _hero + Vector2(-mob.facing * 90, -44)
		if kind == "orchid":
			perch = _hero + Vector2(68 * sin(mob.clock * 0.75), -85)
		elif kind == "raven":
			perch = _hero + Vector2(115 * cos(mob.clock * 1.18), -68 - 16 * sin(mob.clock * 3))
		vel = (perch - mob.pos).limit_length(98 if kind == "raven" else 64)
		if kind in ["ram", "orchid"] and mob.locked != Vector2.ZERO:
			vel = Vector2.ZERO
	else:
		# Orbit within casting distance. Keepers can dig after a fleeing player.
		var target := Vector2(0, sin(mob.clock * 2) * 15)
		if mob.sees or boss:
			target += direction * clampf((dist - 95.0) * 1.1, -40, 45)
			target += direction.orthogonal() * sin(mob.clock * 1.4) * 36
		if boss and not mob.sees:
			target = direction * 80
		vel = vel.move_toward(target, 140 * dt)
	mob.vel = vel
	for move in [Vector2(vel.x, 0) * dt, Vector2(0, vel.y) * dt]:
		var next: Vector2 = mob.pos + move
		if _fits(next, mob.radius):
			mob.pos = next
		elif kind == "ram" and mob.dash > 0:
			mob.dash = 0.0
			mob.vel = Vector2.ZERO
			_ring(mob.pos, 25.0, RUNES.frost.color)
			_sparks(mob.pos, RUNES.frost.color, 14, 84)
			sound.emit("ice")
			break
		elif boss and not mob.sees:
			_terrain.blast(next + direction * 7, 26.0, "dig")
			mob.pos = next
		elif move.x != 0:
			mob.vel.x = -vel.x * 0.55
		else:
			mob.vel.y = 0.0


func _environment(mob: Dictionary) -> void:
	var tile: int = _terrain.material(mob.pos + Vector2(0, mob.radius - 1))
	if tile == _terrain.WATER or tile == _terrain.CHARGE:
		mob.wet = 3.0
		mob.burn = 0.0
	if tile == _terrain.FIRE or tile == _terrain.LAVA:
		mob.burn = 2.0
	if tile == _terrain.CHARGE:
		_damage(mob, 8, "spark")
	elif tile == _terrain.LAVA:
		_damage(mob, 15, "fire")
	elif tile == _terrain.ACID and mob.kind != "toad":
		_damage(mob, 6, "acid")
	elif mob.burn > 0:
		_damage(mob, 2, "")


func _windup(mob: Dictionary) -> float:
	return 0.80 if mob.kind == "ram" and mob.phase % 2 == 0 else 0.43


func _mark_columns(kind: String, enraged: bool) -> void:
	# Fix the gaps in advance. The player can sidestep between lightning
	# columns or fly over the short brambles before the warning expires.
	var storm := kind == "raven"
	var lanes := 2 if enraged else 1
	for offset in range(-lanes, lanes + 1):
		var base := _hero + Vector2(offset * (46 if storm else 35), 0)
		if _terrain.solid(base):
			continue
		var distance := 0
		while distance < 120 and not _terrain.solid(base + Vector2.DOWN):
			base.y += 1
			distance += 1
		var top := base
		for i in (230 if storm else 45):
			if _terrain.solid(top + Vector2.UP):
				break
			top.y -= 1
		_strikes.append({"kind": kind, "base": base, "top": top, "delay": 0.90})


func _tick_strikes(delta: float) -> void:
	for i in range(_strikes.size() - 1, -1, -1):
		var mark: Dictionary = _strikes[i]
		var previous: float = mark.delay
		mark.delay -= delta
		if previous > 0 and mark.delay <= 0:
			var storm: bool = mark.kind == "raven"
			if absf(_hero.x - mark.base.x) <= 10 and _hero.y + 7 >= mark.top.y and _hero.y - 7 <= mark.base.y:
				hurt.emit(12 if storm else 9, SOURCES[mark.kind])
			if storm:
				_terrain.blast(mark.base, 12, "spark")
				_arcs.append({"from": mark.top, "to": mark.base, "life": 0.18})
			_sparks(mark.base, Color("e1baff" if storm else "b6ef6d"), 9, 89)
			if i == 0:
				sound.emit("zap" if storm else "hit")
		if mark.delay < -0.20:
			_strikes.remove_at(i)


func _attack(mob: Dictionary, distance: float) -> void:
	var dir: Vector2 = mob.locked
	var damage := 6.0 + _depth * 0.9
	var kind: String = mob.kind
	mob.attack = _rng.randf_range(2.0, 3.0)
	match kind:
		"moth":
			mob.vel = dir * 134
			mob.dash = 0.48
		"toad":
			# Lob with a little compensation for the glob's gravity.
			var lob := (dir + Vector2.UP * minf(0.48, distance * 0.0024)).normalized()
			_new_shot(mob.pos, lob * 121, "acid", damage, kind)
			mob.vel = Vector2(dir.x * 57, -75)
		"briar":
			for i in range(-1, 2):
				_new_shot(mob.pos, dir.rotated(i * 0.26) * 86, "fire", damage, kind)
		"wisp":
			_new_shot(mob.pos, dir * 142, "spark", damage, kind)
		"owl":
			for i in range(-1, 2):
				_new_shot(mob.pos, dir.rotated(i * 0.18) * 107, "frost", damage, kind)
		"ram":
			if mob.phase % 2 == 0:
				mob.vel = dir * 220
				mob.dash = 0.72
			else:
				for i in range(-1, 2):
					var splinter := _new_shot(mob.pos, dir.rotated(i * 0.36) * 91, "frost", 5, kind)
					splinter.bounces = 1
			mob.phase += 1
			mob.attack = 2.15 if mob.hp > mob.max_hp * 0.5 else 1.85
		"orchid":
			var enraged: bool = mob.hp < mob.max_hp * 0.5
			if mob.phase % 2 == 0:
				_mark_columns(kind, enraged)
			else:
				var pollen := (dir + Vector2.UP * minf(distance * 0.002, 0.3)).normalized()
				for i in range(-1, 2):
					_new_shot(mob.pos, pollen.rotated(i * 0.53) * 105, "acid", 7, kind)
			mob.phase += 1
			mob.attack = 2.0 if enraged else 2.4
		"raven":
			var enraged: bool = mob.hp < mob.max_hp * 0.5
			if mob.phase % 2 == 0:
				# Water from the feathers turns hazardous in the next storm.
				for i in range(-2, 3):
					_new_shot(mob.pos, dir.rotated(i * 0.32) * 109, "water", 7, kind)
			else:
				_mark_columns(kind, enraged)
			mob.phase += 1
			mob.attack = 1.6 if enraged else 2.05
		"boss":
			var phase := clampi(floori(3.0 * (1.0 - mob.hp / mob.max_hp)), 0, 2)
			if phase > mob.phase:
				mob.phase = phase
				sound.emit("boss")
				for side in [-1, 1]:
					_spawn("moth", mob.pos + Vector2(10 * side, 0))
			if phase > 0 and _rng.randf() < 0.44:
				for i in 12:
					_new_shot(mob.pos, dir.rotated(TAU * i / 12.0) * 80, "fire", 12, kind)
			else:
				for i in range(-2, 3):
					_new_shot(mob.pos, dir.rotated(i * 0.25) * (100 + 8 * phase), "frost", 11, kind)
			mob.attack = 1.85 - phase * 0.33
	sound.emit("enemy")


func _damage(mob: Dictionary, amount: float, element: String) -> void:
	if mob.hp <= 0:
		return
	if element == "spark" and mob.wet > 0:
		amount *= 1.75
	if element == "water":
		mob.wet = 4.0
		mob.burn = 0.0
	if element == "fire":
		mob.burn = 1.8
	if element == "frost":
		mob.slow = 0.48 if mob.keeper else 2.2
		mob.burn = 0.0
	mob.hp -= amount
	mob.flash = 0.08
	if mob.hp > 0:
		if amount > 3:
			sound.emit("hit")
		return
	var boss: bool = mob.keeper
	if boss:
		boss_dead = true
		_strikes.clear()
		_ring(mob.pos, 55.0, Color("ffdb87"))
	_sparks(mob.pos, Color("ffcc87"), 40 if boss else 12, 100)
	sound.emit("blast" if boss else "hit")
	kill.emit(mob.pos, 10 if boss else (2 if mob.kind == "owl" else 1))


func _advance(shot: Dictionary, delta: float) -> bool:
	var rune: String = shot.rune
	var enemy: bool = shot.foe != ""
	var vel: Vector2 = shot.vel
	if shot.seek > 0:
		var nearest := _nearest(shot.pos, shot.seen, 115.0)
		if not nearest.is_empty():
			var target: Vector2 = shot.pos.direction_to(nearest.pos) * vel.length()
			vel = vel.move_toward(target, vel.length() * 6.5 * shot.seek * delta)
	if rune in ["bomb", "water", "acid"]:
		vel.y += (160 if rune == "bomb" else 74) * delta
	shot.vel = vel
	shot.life -= delta
	var steps := maxi(1, ceili(vel.length() * delta))
	var stride := vel * delta / steps
	for i in steps:
		var pos: Vector2 = shot.pos + stride
		# Burrow senses the tunnel edges as well as its centerline so a
		# single pixel at a shoulder cannot block the witch in a drilled shaft.
		var wall: bool = rune != "moon" and _terrain.solid(pos)
		if rune == "dig" and not wall:
			var edge := stride.orthogonal().normalized() * 6.0
			wall = _terrain.solid(pos + edge) or _terrain.solid(pos - edge)
		if wall:
			if shot.bounces > 0:
				shot.bounces -= 1
				if _terrain.solid(shot.pos + Vector2(stride.x, 0)):
					shot.vel.x *= -1
				else:
					shot.vel.y *= -1
				_sparks(shot.pos, RUNES[rune].color, 4, 48)
				return true
			_impact(shot)
			return false
		shot.pos = pos
		if enemy:
			if absf(pos.x - _hero.x) < 6 and absf(pos.y - _hero.y) < 9:
				hurt.emit(roundi(shot.damage), SOURCES[shot.foe])
				_impact(shot)
				return false
		else:
			for mob in _nearby:
				if mob.hp <= 0 or shot.seen.has(mob.id):
					continue
				if pos.distance_squared_to(mob.pos) > (mob.radius + 2.0 + shot.weight) ** 2:
					continue
				shot.seen[mob.id] = true
				_damage(mob, shot.damage, rune)
				_sparks(pos, RUNES[rune].color, 6, 46)
				if rune == "moon" or (rune == "bolt" and shot.seen.size() == 1):
					continue
				_impact(shot)
				return false
		if rune in ["spark", "fire", "frost"] and _terrain.material(pos) in [_terrain.WATER, _terrain.OIL]:
			_impact(shot)
			return false
	if shot.life <= 0:
		if rune in ["water", "acid", "bomb"] or shot.burst > 0:
			_impact(shot)
		return false
	return true


func _nearest(pos: Vector2, seen: Dictionary, reach: float) -> Dictionary:
	var best := {}
	for mob in _nearby:
		if mob.hp <= 0 or seen.has(mob.id):
			continue
		var distance := pos.distance_to(mob.pos)
		if distance < reach:
			best = mob
			reach = distance
	return best


func _impact(shot: Dictionary) -> void:
	var pos: Vector2 = shot.pos
	var rune: String = shot.rune
	var color: Color = RUNES[rune].color
	var enemy: bool = shot.foe != ""
	var radius := 0.0
	match rune:
		"dig": radius = 13
		"fire": radius = 8
		"water", "acid": radius = 5
		"frost": radius = 11
		"spark": radius = 15
	if shot.foe in ["raven", "orchid"]:
		radius = 3.0
	radius *= (1 + shot.weight * 0.22)
	if rune == "bomb" or shot.burst > 0:
		var reach: float = (24 if rune == "bomb" else 14) + 4 * (shot.burst + shot.weight)
		_terrain.blast(pos, reach, "")
		_ring(pos, reach, Color("ff9a57"))
		_sparks(pos, Color("ffd675"), 16, 123)
		for mob in _nearby:
			if mob.hp <= 0 or (shot.seen.has(mob.id) and shot.burst == 0):
				continue
			var distance := pos.distance_to(mob.pos)
			if distance < reach + mob.radius:
				var amount: float = shot.damage if rune == "bomb" else 21 * power * shot.burst
				_damage(mob, amount * clampf(1.3 - distance / reach, 0.3, 1.0), "")
		if pos.distance_to(_hero) <= reach:
			hurt.emit(11 if rune == "bomb" else 7, "Your own blast")
		sound.emit("blast")
	if radius > 0:
		_terrain.blast(pos, radius, rune)
		if rune == "spark" and not enemy:
			_chain(shot)
		if rune in ["dig", "water", "frost", "spark"]:
			_ring(pos, radius, color)
		if rune == "frost":
			sound.emit("ice")
		elif rune == "spark":
			sound.emit("zap")
	_sparks(pos, color, 6 if not enemy else 3, 70.0)


func _chain(shot: Dictionary) -> void:
	var from: Vector2 = shot.pos
	for link in (3 if shot.seen.is_empty() else 2):
		var target := _nearest(from, shot.seen, 88.0)
		if target.is_empty() or not _terrain.clear_line(from, target.pos):
			break
		shot.seen[target.id] = true
		_damage(target, shot.damage * pow(0.82, link + 1), "spark")
		_arcs.append({"from": from, "to": target.pos, "life": 0.13})
		from = target.pos


func pack_state() -> Dictionary:
	return {"wands": wands, "active": active, "power": power, "efficiency": efficiency,
		"aim": aim_dir, "boss_dead": boss_dead, "mobs": mobs, "shots": shots, "echoes": _echoes,
		"arrivals": _arrivals, "strikes": _strikes, "serial": _serial, "time": _time,
		"rng": _rng.state, "loot": _loot.state}.duplicate(true)


func restore_state(data: Dictionary) -> void:
	var saved := data.duplicate(true)
	wands = saved.wands
	active = saved.active
	power = saved.power
	efficiency = saved.efficiency
	aim_dir = saved.aim
	boss_dead = saved.boss_dead
	mobs = saved.mobs
	shots = saved.shots
	_echoes = saved.echoes
	_arrivals = saved.arrivals
	_strikes = saved.strikes
	_serial = saved.serial
	_time = saved.time
	_rng.state = saved.rng
	_loot.state = saved.loot
	queue_redraw()


func _ring(pos: Vector2, radius: float, color: Color) -> void:
	_rings.append({"pos": pos, "radius": radius, "color": color, "life": 0.21})


func _sparks(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for i in mini(count, 175 - _particles.size()):
		var vel := Vector2.from_angle(_fx.randf() * TAU) * _fx.randf_range(0.25, 1.0) * speed
		_particles.append({"pos": pos, "vel": vel, "color": color, "life": _fx.randf_range(0.1, 0.34)})


func _tick_fx(delta: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p.pos += p.vel * delta
		p.vel.y += 121 * delta
		p.life -= delta
		if p.life <= 0:
			_particles.remove_at(i)
	for list in [_arcs, _rings]:
		for i in range(list.size() - 1, -1, -1):
			list[i].life -= delta
			if list[i].life <= 0:
				list.remove_at(i)


func _draw_columns() -> void:
	for mark in _strikes:
		var storm: bool = mark.kind == "raven"
		var color := Color("c78cff" if storm else "a2ed66")
		var base: Vector2 = mark.base.round()
		var top: Vector2 = mark.top.round()
		if mark.delay > 0:
			var buildup: float = 1.0 - mark.delay / 0.9
			draw_line(base, top, Color(color, 0.10 + 0.23 * buildup), 14.0)
			for side in [-1, 1]:
				var edge := Vector2(side * (7 + 6 * (1.0 - buildup)), 0)
				draw_line(base + edge, top + edge, Color(color, 0.54))
			for i in 4:
				var t := fposmod(buildup + 0.25 * i, 1.0)
				var p := base.lerp(top, 1 - t if storm else t)
				draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2, 2)), color)
		elif storm:
			draw_line(base, top, Color(color, 0.64), 12.0)
			draw_line(base, top, Color.WHITE, 2.0)
		else:
			draw_line(base, top, Color("427836"), 7)
			draw_line(base, top, color, 2)
			for i in 5:
				var stem := base.lerp(top, i * 0.18)
				var tip := stem + Vector2(7 if i % 2 else -7, -7)
				draw_line(stem, tip, Color("ff7296"), 3)


func _draw() -> void:
	_draw_columns()
	for arrival in _arrivals:
		if arrival.pos == Vector2.ZERO:
			continue
		var countdown: float = arrival.delay / ARRIVAL_WARNING
		var color := Color("ff896b")
		var radius := 6 + 12 * countdown
		draw_circle(arrival.pos, radius, Color(color, 0.17))
		draw_arc(arrival.pos, radius, 0, TAU, 25, Color(color, 0.65))
		for i in 5:
			var ray := Vector2.from_angle(i * TAU / 5 + 2.6 * countdown)
			var point: Vector2 = arrival.pos + ray * radius
			draw_rect(Rect2(point.round() - Vector2.ONE, Vector2(2, 2)), Color("ffe2ac"))
	for mob in mobs:
		var p: Vector2 = mob.pos.round()
		if p.distance_squared_to(_hero) > 520 ** 2:
			continue
		var r: float = mob.radius
		if mob.locked != Vector2.ZERO:
			var progress := clampf(1.0 - mob.attack / _windup(mob), 0, 1)
			var warning := Color(1.0, 0.37 + progress * 0.26, 0.33, 0.75)
			draw_arc(p, r + 2 + (1.0 - progress) * 7, 0, TAU, 23, warning)
			draw_line(p + mob.locked * r, p + mob.locked * (r + 10 + progress * 16), warning)
			if mob.kind == "ram" and mob.phase % 2 == 0:
				draw_line(p, p + mob.locked * 158, Color(warning, 0.17), 28.0)
				for i in 10:
					var at: Vector2 = p + mob.locked * (14 * i + 14 * progress)
					draw_rect(Rect2(at.round() - Vector2.ONE, Vector2(3, 3)), warning)
		Sprites.enemy(self, mob.kind, p, mob.facing, mob.clock, mob.flash > 0)
		if mob.slow > 0 or mob.wet > 0 or mob.burn > 0:
			var color := Color("ff803e") if mob.burn > 0 else Color("72c3ff")
			if mob.slow > 0:
				color = Color("c0faff")
			draw_arc(p, r + 1, 0, TAU, 18, Color(color, 0.6))
		if mob.hp < mob.max_hp and not mob.keeper:
			var bar := p - Vector2(7, r + 6)
			draw_rect(Rect2(bar, Vector2(14, 2)), Color("411d34"))
			draw_rect(Rect2(bar, Vector2(ceili(14 * mob.hp / mob.max_hp), 1)), Color("ff956e"))
	for shot in shots:
		var p: Vector2 = shot.pos.round()
		var col: Color = RUNES[shot.rune].color
		var hostile: bool = shot.foe != ""
		var rad: float = (2.9 if hostile or shot.rune == "bomb" else 1.7) + shot.weight
		var tail: Vector2 = -shot.vel.normalized()
		draw_circle(p, rad * 3.3, Color(col, 0.11))
		draw_line(p, (p + tail * 9).round(), Color(col, 0.45), 2.0)
		if hostile:
			draw_circle(p, rad + 1.5, Color("a62d4d"))
		draw_circle(p, rad, col)
		draw_rect(Rect2(p - Vector2.ONE, Vector2(2, 2)), Color("fff9cf"))
	for ring in _rings:
		var fade: float = ring.life / 0.21
		draw_arc(ring.pos, ring.radius * (1.0 - 0.77 * fade), 0, TAU, 28, Color(ring.color, fade))
	for arc in _arcs:
		var line: Vector2 = arc.to - arc.from
		var prev: Vector2 = arc.from
		for i in range(1, 9):
			var jitter := 0.0 if i == 8 else sin(i * 2.56 + _time * 48) * 4
			var next: Vector2 = arc.from + line * (i / 8.0) + line.orthogonal().normalized() * jitter
			draw_line(prev, next, Color("fff492"))
			prev = next
	for part in _particles:
		var side := 1.0 if part.life < 0.16 else 2.0
		draw_rect(Rect2(part.pos.round(), Vector2(side, side)), part.color)
