extends SceneTree
## A deliberately direct player for balance experiments. Mines toward objectives,
## auto-targets when threatened, salvages finds and buys heals instantly. No
## free upgrades, teleports, extra damage or invincibility. Menu time excluded.
const STEP := 1.0 / 30.0
var game
var explore := false

func _initialize() -> void:
	_simulate.call_deferred()

func _simulate() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	var save := "user://pilot-%d.dat" % OS.get_process_id()
	game.save_path = save
	root.add_child(game)
	game.profile.sound = false
	var numbers := []
	for arg in OS.get_cmdline_user_args():
		if arg == "--explore":
			explore = true
		elif arg.is_valid_int():
			numbers.append(arg.to_int())
	for number in numbers if numbers else [92, 6553, 78621]:
		_drive(number)
	game.free()
	DirAccess.remove_absolute(save)
	quit()

func _report(result: String, found: int) -> void:
	print("Seed %d   %s   %s   floor %d   %d foes   %d caches   %d HP" % [
		game.run_seed,game.elapsed(game.age),result,game.depth+1,game.kills,found,game.hp])

func _drive(number: int) -> void:
	game.start_run(number)
	var prev := Vector2.ZERO
	var stuck := 0
	var last_bell := -1
	var engagement := 0
	var deadline := 75.0
	var caches := 0
	for frame in 30 * 60 * 40:
		if game.screen == "ending":
			_report(game.outcome,caches)
			return
		if game.screen == "cache":
			caches += 1
			game.action("salvage")
		if game.screen == "blessing":
			for id in [1,4,5,0,2,3]:
				if id in game.choices:
					game.action("gift",id)
					break
		if game.hp < game.max_hp - 20 and game.gold >= game.shop_cost:
			game.action("buy")
		if game.witch.burning > 0:
			game.action("pour")
		if last_bell != game.ritual:
			last_bell = game.ritual
			deadline = game.age + 75
		if game.age > deadline:
			_report("navigation timeout",caches)
			return
		var p: Vector2 = game.witch.pos
		if frame % 45 == 0:
			stuck = stuck + 1 if prev.distance_to(p) < 6 and game.ritual < 0 else 0
			prev = p
		var to: Vector2 = game.goal() - p
		# An explorer makes a detour to one chest ahead of each bell.
		if explore and game.ritual < 0 and game.rung.size() < 3:
			var index: int = [0,2,5][game.rung.size()]
			if index not in game.opened and deadline - game.age > 45:
				to = game.terrain.caches[index] - p
		var walk := Vector2(signf(to.x) if absf(to.x) > 6 else 0.0, 0)
		if to.y < -12 and game.witch.lift > 0.03 and not (game.witch.grounded and game.witch.lift < 0.9):
			walk.y = -1
		var auto: bool = (game.ritual >= 0 and to.length() < 90) or (game.guardian and not game.fight.boss_dead)
		if not auto:
			for mob in game.fight.mobs:
				if mob.sees and mob.pos.distance_to(p) < 158:
					auto = engagement < 80
					engagement += 1
					break
			if engagement > 145:
				engagement = 0
		if auto:
			walk = Vector2.ZERO
		if game.fight.active != int(not auto):
			game.action("swap")
		var aim := to.normalized()
		if absf(to.x) > 50:
			aim = Vector2(signf(to.x),clampf(to.y*0.01,-0.45,0.45)).normalized()
		if stuck > 0 and not auto and absf(to.x) > 30:
			walk.y = -1
			aim = Vector2(signf(to.x),-0.15 if stuck%2 == 0 else 0.6).normalized()
		if not auto and absf(to.x) < 20:
			aim = Vector2(0,signf(to.y))
		game.controls.axes[0] = walk
		game.controls.sticks[1] = 1
		game.controls.axes[1] = Vector2.ZERO if auto else aim
		game._advance(STEP)
	_report("time limit",caches)
