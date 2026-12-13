extends SceneTree
## Integration checks use their own save and the same input dispatch as Android.

const GAME := preload("res://scenes/main.tscn")
const STEP := 1.0 / 60.0
var file := "user://test-%d.dat" % OS.get_process_id()
var g
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _launch() -> void:
	g = GAME.instantiate()
	g.save_path = file
	root.add_child(g)
	g.set_process(false)

func _check(pass_test: bool, label: String) -> void:
	if not pass_test:
		errors += 1
		push_error(label)

func _touch(index: int, at: Vector2, pressed := true) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.index = index
	e.pressed = pressed
	g._input(e)

func _drag(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = at
	e.index = index
	g._input(e)

func _run() -> void:
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	_launch()
	g.start_run(1941)
	_check(g.fight.wands.size() == 2 and g.screen == "run", "two starter wands")
	_touch(3, Vector2(125,400))
	_drag(3,Vector2(175,345))
	_touch(5,Vector2(820,401))
	for n in 22:
		g._advance(STEP)
	_check(g.witch.pos.y < g.terrain.spawn.y - 12 and g.witch.pos.x > g.terrain.spawn.x + 9, "left thumb flies diagonally")
	_check(g.fight.wands[0].mana < 78, "right thumb casts independently")
	_drag(5,Vector2(820,481))
	_touch(3,Vector2.ZERO,false)
	_check(g.controls.firing() and g.controls.aim(Vector2.ZERO) == Vector2.DOWN, "manual aim survives release of other thumb")
	g.action("pause")
	_check(not g.controls.firing() and g.controls.movement() == Vector2.ZERO, "no stuck input on pause")
	g.action("run")
	g.action("craft")
	var mod: String = g.bag[0]
	g.action("slot",10)
	g.action("slot",0)
	_check(g.slot_at(0) == mod and g.bag[0] == "bolt", "move satchel modifier onto wand")
	g.action("slot",20)
	g.action("slot",2)
	_check(g.slot_at(2) == "dig", "can always recover Burrow")
	g.action("back")
	g.action("swap")
	g.witch.arrive(g.terrain)
	g.invulnerable = 999
	_touch(6,Vector2(875,310))
	_drag(6,Vector2(875,405))
	for n in 70:
		g._advance(STEP)
	_touch(6,Vector2.ZERO,false)
	var dug: Vector2 = g.terrain.spawn + Vector2.DOWN * 10
	_check(not g.terrain.solid(dug) and g.witch.pos.y > dug.y, "dig through platform with right stick")
	g.witch.burning = 2.0
	g.action("pour")
	_check(g.witch.burning == 0 and g.witch.doses == 2,"flask extinguishes flames")
	g.gold = 30
	g.hp = 55
	g.action("map")
	g.action("buy")
	g.action("shop")
	var purchased: String = g.stock[0]
	g.action("purchase",0)
	_check(g.hp == 80 and g.gold == 2 and g.bag.has(purchased) and g.stock[0] == "", "spend run gold")
	g.action("run")
	g.witch.pos = g.terrain.caches[1]
	g._objectives(STEP)
	_check(g.screen == "cache", "find a cache")
	var found: Dictionary = g.offer.duplicate(true)
	g.free()
	_launch()
	g.resume_run()
	_check(g.screen == "cache" and g.offer == found, "cache cannot be rerolled on restart")
	_check(not g.terrain.solid(dug) and g.slot_at(0) == mod and g.fight.active == 1, "edits and tunnel survive a restart")
	g.action("replace",0)
	_check(g.fight.wands[0] == found.wand, "take the offered wand")
	g.witch.pos = g.terrain.bells[0]
	g._objectives(STEP)
	for i in 200:
		g._objectives(STEP)
	var progress: float = g.progress
	g.witch.pos = g.terrain.spawn
	g._objectives(0.5)
	_check(g.progress == progress, "leaving the bell pauses it")
	g.action("home")
	g.action("begin")
	_check(is_equal_approx(g.progress, progress) and g.wave == 1, "resume active ritual")
	g.witch.pos = g.terrain.bells[0]
	g.progress = g.BELL_TIME - 0.01
	g._objectives(STEP)
	_check(g.rung == [0] and g.shards == 1, "award one star per bell")
	_campaign()
	g.free()
	_launch()
	_check(g.saved.is_empty() and g.profile.wins == 1 and g.profile.stars >= 30, "bank victory once on disk")
	var bank: int = g.profile.stars
	g.action("rank",0)
	g.start_run(992)
	_check(g.max_hp == 108 and g.profile.stars == bank - 2, "mastery improves the next run")
	g.shards = 3
	g.invulnerable = 0
	g.hurt(150, "Test")
	g._advance(STEP)
	_check(g.profile.stars == bank + 1 and g.saved.is_empty() and g.screen == "ending", "death preserves new stars and clears checkpoint")
	g.free()
	DirAccess.remove_absolute(file)
	if not errors:
		print("game: touch, weaving, mining, rewards, campaign, checkpoint and mastery passed")
	quit(int(errors > 0))

func _campaign() -> void:
	for depth in 7:
		_check(g.depth == depth, "stratum %d" % depth)
		g.witch.pos = g.terrain.exit_pos
		g._objectives(STEP)
		_check(g.screen == "run" and not g.guardian, "gate locked until all bells")
		for i in 3:
			if i in g.rung:
				continue
			g.witch.pos = g.terrain.bells[i]
			g._objectives(STEP)
			g.progress = g.BELL_TIME - 0.01
			g._objectives(STEP)
		g.witch.pos = g.terrain.exit_pos
		g._objectives(STEP)
		if depth in g.KEEPERS:
			_check(g.guardian and g.fight.boss_hp() > 0, "gate guarded on %s" % depth)
			# The combat suite exercises damage and attack patterns separately.
			g.fight.boss_dead = true
			g._objectives(STEP)
		if depth < 6:
			_check(g.screen == "blessing" and g.choices.size() == 3, "choose a gift")
			g.action("gift",g.choices[0])
	_check(g.screen == "ending" and g.outcome == "victory", "Moon Queen victory")
