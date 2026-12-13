extends SceneTree

const Land := preload("res://scripts/terrain.gd")
const GRID := 336 # sample the 1344px world every four cells
var land := Land.new()
var errors := 0


func _initialize() -> void:
	for depth in 7:
		_layout(15642 if depth == 5 else 903 + depth, depth)
	_reactions()
	_resume()
	if not errors:
		print("terrain: seven traversable strata, elemental reactions and mid-flow resume passed")
	land.free()
	quit(int(errors > 0))


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		errors += 1


func _layout(run_seed: int, depth: int) -> void:
	land.generate(run_seed, depth)
	_check(land.nests.size() >= 33, "not enough enemy spaces")
	_check(land.bells.size() == 3 and land.caches.size() == 8, "landmark count")
	var goals := [land.spawn, land.exit_pos] + land.bells + land.caches
	for p in goals:
		_check(land.solid(p + Vector2(0, 8)), "no landing at %s" % p)
	for p in goals + land.nests:
		for x in range(-4, 5):
			_check(land.clear_line(p + Vector2(x, -7), p + Vector2(x, 7)), "blocked at %s" % p)
	# Flood an actor-sized envelope from the entrance. Digging is allowed
	# in the side vault, but every required destination must have an open path.
	var cells := land._cells
	var reachable := PackedByteArray()
	reachable.resize(GRID * GRID)
	var start := int(land.spawn.x / 4) + int(land.spawn.y / 4) * GRID
	var todo := PackedInt32Array([start])
	reachable[start] = 1
	var cursor := 0
	const NEIGHBORS := [-1, 1, GRID, -GRID]
	const PROBES := [-7 * Land.W - 4, -7 * Land.W + 4, -4, 0, 4, 7 * Land.W - 4, 7 * Land.W + 4]
	while cursor < todo.size():
		var q := todo[cursor]
		cursor += 1
		for d in NEIGHBORS:
			var i: int = q + d
			if reachable[i] != 0:
				continue
			reachable[i] = 2
			@warning_ignore("integer_division")
			var pos := 4 * (i % GRID + (i / GRID) * Land.W)
			if pos < Land.W * 8 or pos >= Land.W * (Land.H - 8):
				continue
			var free_space := true
			for offset in PROBES:
				if Land.SOLIDS & (1 << cells[pos + offset]):
					free_space = false
					break
			if free_space:
				reachable[i] = 1
				todo.append(i)
	for p in [land.exit_pos] + land.bells:
		var index := int(p.x / 4) + int(p.y / 4) * GRID
		_check(reachable[index] == 1, "unreachable %s on %d at seed %d" % [p, depth, run_seed])


func _reactions() -> void:
	land.generate(1941, 0)
	var point := land.spawn + Vector2(0, -21)
	var i := int(point.y) * Land.W + int(point.x)
	land._put(i, Land.WATER)
	land.blast(point, 2, "spark")
	_check(land.material(point) == Land.CHARGE, "water should conduct")
	land.blast(point, 2, "frost")
	_check(land.material(point) == Land.ICE and land.solid(point), "ice should support actors")
	land.blast(point, 2, "fire")
	_check(land.material(point) == Land.WATER, "ice melts")
	land.blast(point, 2, "fire")
	_check(land.material(point) == Land.STEAM, "water boils")
	land._put(i, Land.LAVA)
	land.blast(point, 2, "water")
	_check(land.material(point) == Land.ROCK, "lava crusts over")
	land._put(i, Land.OIL)
	land.blast(point, 2, "spark")
	_check(land.material(point) == Land.FIRE, "oil ignites")
	land.blast(point, 2, "water")
	_check(land.material(point) == Land.WATER, "water extinguishes fire")
	land.blast(land.spawn + Vector2(0, 9), 10, "dig")
	_check(land.clear_line(land.spawn, land.spawn + Vector2(0, 14)), "dig through masonry")
	land.blast(Vector2(0, 172), 20)
	_check(land.solid(Vector2(1, 172)) and land.solid(Vector2(-1, 172)), "border remains sealed")
	land.generate(1941, 0)
	land._put(i, Land.SAND)
	land._put(i + 2, Land.WATER)
	land.step(Land.STEP, land.spawn)
	_check(land._cells[i + 3 * Land.W] == Land.SAND, "falling sand")
	_check(land._cells[i + 3 * Land.W + 2] == Land.WATER, "falling water")
	land.blast(land.spawn, 8, "acid")
	for n in 30:
		land.step(Land.STEP, land.spawn)
	_check(not land.solid(land.spawn + Vector2(0, 8)), "acid erodes the platform")


func _resume() -> void:
	land.generate(1941, 1)
	var original := land._cells.duplicate()
	var goals := land.bells.duplicate()
	land.blast(land.spawn + Vector2(0, -33), 10, "water")
	land.blast(land.spawn + Vector2(-16, -10), 6, "fire")
	land.step(0.04, land.spawn)
	var snapshot: Dictionary = bytes_to_var(var_to_bytes(land.pack_state()))
	for n in 50:
		land.step(1.0 / 60.0, land.spawn)
	var expected := land.pack_state()
	land.generate(1942, 1)
	_check(land.bells != goals, "seed should vary objectives")
	land.generate(1941, 1)
	_check(land.bells == goals and land._cells == original, "seed should regenerate geometry")
	land.restore_state(snapshot)
	for n in 50:
		land.step(1.0 / 60.0, land.spawn)
	_check(land.pack_state() == expected, "different simulation after restoring active cells")
