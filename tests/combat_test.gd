extends SceneTree

const Combat = preload("res://scripts/combat.gd")
const HERO := Vector2(160, 140)
const DT := 1.0 / 60.0


class Arena extends Node2D:
	const AIR = 0
	const WATER = 3
	const OIL = 4
	const ACID = 5
	const FIRE = 6
	const LAVA = 7
	const CHARGE = 14
	var spawn := HERO
	var nests: Array = []
	var wall := 500.0
	var liquid := AIR
	var impacts: Array = []

	func solid(p: Vector2) -> bool:
		return p.x > wall or p.y > 148 or p.y < 1

	func material(_p: Vector2) -> int:
		return liquid

	func clear_line(a: Vector2, b: Vector2) -> bool:
		return not solid(a) and not solid(b)

	func blast(p: Vector2, radius: float, element: String) -> void:
		impacts.append(element)
		if element == "dig" and p.x + radius >= wall:
			wall = p.x + radius


var arena := Arena.new()
var game := Combat.new()
var errors := 0
var kills := 0
var damage := 0


func _initialize() -> void:
	game.hurt.connect(func(amount: int, _source: String): damage += amount)
	game.kill.connect(func(_pos: Vector2, value: int): kills += value)
	_wands()
	_trajectories()
	_wet_chain()
	_encounter()
	_keepers()
	_resume()
	if not errors:
		print("combat: wands, impacts, creatures, gate keepers, queen and resume passed")
	game.free()
	arena.free()
	quit(int(errors > 0))


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		errors += 1


func _start(depth := 0) -> void:
	arena.impacts.clear()
	arena.wall = 500.0
	arena.liquid = Arena.AIR
	game.wands.clear()
	game.active = 0
	game.power = 1.0
	game.configure(arena, 1661, depth)
	kills = 0
	damage = 0


func _frames(count: int, aim := Vector2.RIGHT, firing := false) -> void:
	for i in count:
		game.step(DT, HERO, aim, firing)


func _equip(slots: Array) -> void:
	game.wands[0].slots = slots
	game.reset_wand(0)


func _wands() -> void:
	_start()
	_check(game.wands.size() == 2, "two starter wands")
	_equip(["fork", "bolt", "frost", "", "echo"])
	_frames(1, Vector2.RIGHT, true)
	_check(game.shots.size() == 3, "fork precedes bolt")
	_check(game.wands[0].mana == 54.0, "wrapped echo and fork cost charged once")
	_frames(8)
	_check(game.shots.size() == 6, "echo repeats fork")
	_frames(3, Vector2.RIGHT, true)
	_check(game.shots.back().rune == "frost", "second shot advances in order")
	_check(game.wands[0].wait > 0.2, "last slot pays recharge")
	_check(game.wands[0].cursor == 1, "next projectile wraps")
	game.switch_wand(1)
	game.wands[1].mana = 0
	arena.wall = 182
	_frames(25, Vector2.RIGHT, true)
	_check(arena.wall > 200, "can always mine at zero mana")
	_start()
	_equip(["seek", "", ""])
	arena.wall = 182
	_frames(10, Vector2.RIGHT, true)
	_check(arena.wall > 182, "no projectile still permits escape")
	var first := game.make_wand(2)
	_start()
	_check(game.make_wand(2) == first, "seeded wand generation")
	for depth in 7:
		for i in 20:
			var wand := game.make_wand(depth)
			_check(wand.slots.size() <= 5, "phone editor slot cap")
			_check(wand.slots[wand.cursor] in Combat.SPELLS, "can cast generated wand")


func _trajectories() -> void:
	for id in Combat.SPELLS:
		_start()
		_equip([id])
		arena.wall = 191
		_frames(1, Vector2.RIGHT, true)
		_frames(19)
		if id == "moon":
			_check(game.shots.size() == 1 and game.shots[0].pos.x > arena.wall, "phase through walls")
		elif id != "bolt":
			_check(arena.impacts.has("" if id == "bomb" else id), id + " terrain effect")
	_start()
	_equip(["bounce", "bolt"])
	arena.wall = 180
	_frames(8, Vector2.RIGHT, true)
	_check(game.shots[0].vel.x < 0, "reflect at wall")
	_start()
	_equip(["burst", "heavy", "fire"])
	arena.wall = 171
	_frames(10, Vector2.RIGHT, true)
	_check(damage > 0, "blast recoil at point blank")
	_check(arena.impacts == ["", "fire"], "element follows blast")
	_start()
	game._spawn("briar", HERO + Vector2(64, -34))
	_frames(1, Vector2.ZERO, true)
	_check(game.aim_dir.y < -0.3, "one-thumb targeting")
	_frames(75, Vector2.ZERO, true)
	_check(kills == 1 and game.mobs.is_empty(), "kill awarded once")


func _wet_chain() -> void:
	_start()
	_equip(["spark"])
	for offset in [32, 73, 115]:
		game._spawn("briar", HERO + Vector2(offset, 0))
		game.mobs.back().wet = 1.0
	_frames(10, Vector2.RIGHT, true)
	_check(kills == 2 and game.mobs[0].hp < 10, "wet chain hits three distinct targets")
	_start()
	arena.liquid = Arena.LAVA
	game._spawn("owl", HERO + Vector2(60, -30))
	_frames(60)
	_check(kills == 2, "environmental deaths")


func _encounter() -> void:
	_start(6)
	game.summon_wave(HERO, 2)
	_frames(15)
	_check(game.mobs.is_empty() and game._arrivals.size() == 3, "telegraph before the first spawn")
	_check(game._arrivals[0].pos.distance_to(HERO) >= 75, "spawn outside contact")
	_frames(33)
	_check(game.mobs.size() == 1, "reinforcements staggered")
	_frames(300)
	_check(game.mobs.size() == 3 and game._arrivals.is_empty(), "all reinforcements arrived")
	_frames(80)
	_check(not game.shots.is_empty() or damage > 0, "creatures can attack")
	_start(6)
	game.summon_boss(HERO + Vector2(160, 0))
	game.summon_boss(HERO + Vector2(160, 0))
	_check(game.boss_name() == "Moon Queen", "final keeper name")
	_check(game.mobs.size() == 1 and game.boss_hp() == 1.0, "unique boss")
	game.power = 2.0
	_frames(60 * 25, Vector2.ZERO, true)
	_check(game.boss_dead and game.boss_hp() == 0, "boss can be defeated")
	_check(kills >= 10, "boss drops reward")


func _keepers() -> void:
	for depth in [1, 3, 5]:
		_start(depth)
		var kind: String = {1: "ram", 3: "orchid", 5: "raven"}[depth]
		game.summon_boss(HERO)
		var keeper: Dictionary = game.mobs[0]
		_check(keeper.kind == kind and game.boss_name() == Combat.SOURCES[kind], "gate keeper identity")
		var dash := false
		var warning := false
		for i in 6 * 60:
			game.step(DT, HERO, Vector2.ZERO, false)
			dash = dash or keeper.dash > 0
			if not game._strikes.is_empty() and game._strikes[0].delay > 0:
				warning = true
		if kind == "ram":
			_check(dash and arena.impacts.has("frost"), "ram rush and ice splinters")
		elif kind == "orchid":
			_check(warning and arena.impacts.has("acid"), "brambles and pollen")
		else:
			_check(warning and arena.impacts.has("water") and arena.impacts.has("spark"), "charged feathers")
		_check(damage > 0, "keeper attacks reach a stationary target")
		_frames(35 * 60, Vector2.ZERO, true)
		_check(game.boss_dead and game.boss_hp() == 0 and game._strikes.is_empty(), "clear gate")
		game.summon_boss(HERO)
		_check(game.mobs.is_empty(), "cannot summon a defeated keeper again")
	_start(5)
	game.summon_boss(HERO)
	for i in 300:
		game.step(DT, HERO, Vector2.ZERO, false)
		if not game._strikes.is_empty():
			break
	var saved := game.pack_state()
	_frames(60)
	var expected := game.pack_state()
	_start(5)
	game.restore_state(saved)
	_frames(60)
	_check(game.pack_state() == expected and arena.impacts.has("spark"), "resume during a storm warning")


func _resume() -> void:
	_start(3)
	game.summon_wave(HERO, 1)
	_equip(["echo", "seek", "fire"])
	_frames(1, Vector2.ZERO, true)
	var saved: Dictionary = bytes_to_var(var_to_bytes(game.pack_state()))
	_frames(360, Vector2.ZERO, true)
	var expected := game.pack_state()
	var next := game.make_wand(2)
	_start(3)
	game.restore_state(saved)
	_frames(360, Vector2.ZERO, true)
	_check(game.pack_state() == expected, "same future from mid-shot save")
	_check(game.make_wand(2) == next, "future loot stays deterministic")
