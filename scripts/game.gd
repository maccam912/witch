extends Node2D

const REGIONS := ["Mossworks", "Salt Archive", "Cinder Mill", "The Bloom", "Sunken Choir", "Gloaming", "Moon’s Cradle"]
const MASTERY := [
	["Hearth", "+8 starting health"],
	["Feather", "+0.22 s of flight"],
	["Thistle", "+6% spell damage"],
	["Spring", "+8% mana recovery"],
]
const GIFTS := [
	["Briar heart", "+22 max health"],
	["Gilded quill", "+25% spell power"],
	["Moonwell", "+35% mana recovery"],
	["Silk wings", "+0.75 s of flight"],
	["Foxglove", "Heal 1 per 3 kills"],
	["Silver mantle", "Take 12% less damage"],
]
const BELL_TIME := 26.0
const KEEPERS := [1, 3, 5, 6]
const CHIMES := ["Dawn", "Cinder", "Rain"]
const CLUES := ["Catch the green lights to heal", "Dodge the red circles", "Blue circles bring water"]
const REACH := 118.0
const RUN_FIELDS := ["run_seed", "depth", "age", "kills", "hp", "max_hp", "shards", "gold", "bag", "boons",
	"opened", "rung", "ritual", "progress", "wave", "offer", "choices", "guardian", "seen", "shop_cost",
	"chimes", "omen", "next_omen", "stock"]

var save_path := "user://witch1.dat"
var terrain = preload("res://scripts/terrain.gd").new()
var fight = preload("res://scripts/combat.gd").new()
var witch = preload("res://scripts/traveller.gd").new()
var controls = preload("res://scripts/controls.gd").new()
var sound = preload("res://scripts/sound.gd").new()
var sky = preload("res://scripts/illustration.gd").new()
var field = preload("res://scripts/field.gd").new()
var hud = preload("res://scripts/hud.gd").new()
var world := Node2D.new()
var rng := RandomNumberGenerator.new()

var profile := {"stars":0, "runs":0, "wins":0, "best":0, "ranks":[0,0,0,0], "sound":true, "hints":true}
var saved := {}
var screen := "title"
var previous := "title"
var live := false
var size := Vector2(960,540)
var center := Vector2.ZERO
var clock := 0.0
var fade := 0.0
var page_time := 0.0
var save_clock := 0.0
var run_seed := 0
var depth := 0
var age := 0.0
var kills := 0
var hp := 100
var max_hp := 100
var shards := 0
var gold := 0
var shop_cost := 12
var stock := []
var chimes := []
var omen := {}
var next_omen := 0.0
var bag := []
var boons := []
var opened := []
var rung := []
var ritual := -1
var progress := 0.0
var wave := 0
var guardian := false
var seen := {}
var offer := {}
var choices := []
var invulnerable := 0.0
var damage_flash := 0.0
var message := ""
var message_time := 0.0
var outcome := ""
var selected := -1
var particles := []
var repair_notice := ""

func _ready() -> void:
	_read_book()
	add_child(sound)
	add_child(sky)
	sky.scale = Vector2(2,2)
	add_child(world)
	world.scale = Vector2(2,2)
	world.add_child(terrain)
	world.add_child(fight)
	world.add_child(field)
	field.game = self
	hud.game = self
	add_child(hud)
	witch.hurt.connect(hurt)
	witch.sound.connect(sound.play)
	fight.hurt.connect(hurt)
	fight.kill.connect(_on_kill)
	fight.sound.connect(sound.play)
	_page("title")

func _read_book() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return
	var data = file.get_var(false)
	if data is Dictionary and data.has("profile") and data.has("saved"):
		profile.merge(data.profile, true)
		saved = data.saved
		if not saved.is_empty() and not saved.has_all(RUN_FIELDS):
			repair_notice = "This checkpoint is incomplete."
			saved = {}
	else:
		repair_notice = "Could not read save."

func _write_book() -> void:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file != null:
		file.store_var({"profile":profile, "saved":saved})
		file.flush()
		var ok := file.get_error() == OK
		file.close()
		if ok and DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK:
			repair_notice = ""
			return
	repair_notice = "Could not write save."

func checkpoint() -> void:
	if not live:
		return
	var data := {"terrain":terrain.pack_state(), "fight":fight.pack_state(), "witch":witch.pack_state(),
		"rng":rng.state}
	for key in RUN_FIELDS:
		var value = get(key)
		data[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	saved = data
	save_clock = 0
	_write_book()

func start_run(number: int) -> void:
	run_seed = number
	rng.seed = number
	depth = 0
	age = 0
	kills = 0
	shards = 0
	gold = 0
	shop_cost = 12
	boons = []
	bag = ["", "", "", "", "", "", "", "", "", ""]
	max_hp = 100 + profile.ranks[0] * 8
	hp = max_hp
	witch.endurance = 2.3 + profile.ranks[1] * 0.22
	fight.power = 1.0 + profile.ranks[2] * 0.06
	fight.efficiency = 1.0 + profile.ranks[3] * 0.08
	fight.wands = []
	fight.active = 0
	_arrive()
	bag[0] = ["fork", "seek", "bounce"][rng.randi_range(0, 2)]
	bag[1] = ["fire","frost","water","spark"][rng.randi_range(0,3)]
	checkpoint()

func _arrive() -> void:
	terrain.generate(run_seed, depth)
	fight.configure(terrain, run_seed, depth)
	witch.arrive(terrain)
	seen = {}
	ritual = -1
	progress = 0
	wave = 0
	rung = []
	opened = []
	guardian = false
	chimes = [0, 1, 2]
	for i in range(2, 0, -1):
		var j := rng.randi_range(1 if depth == 0 else 0, i)
		var t: int = chimes[j]
		chimes[j] = chimes[i]
		chimes[i] = t
	omen = {}
	stock = []
	while stock.size() < 3:
		var rune: String = fight.roll_rune()
		if rune not in stock:
			stock.append(rune)
	offer = {}
	choices = []
	particles.clear()
	live = true
	invulnerable = 1.5
	damage_flash = 0
	center = witch.pos
	_page("run")
	fade = 0.55
	say("%d  /  7     %s" % [depth + 1, REGIONS[depth]], 2.0)

func resume_run() -> void:
	if saved.is_empty():
		return
	run_seed = saved.run_seed
	depth = saved.depth
	_arrive()
	for key in RUN_FIELDS:
		set(key, saved[key])
	rng.seed = run_seed
	rng.state = saved.rng
	terrain.restore_state(saved.terrain)
	fight.restore_state(saved.fight)
	witch.restore_state(saved.witch)
	center = witch.pos
	message_time = 0
	if not offer.is_empty():
		_page("cache")
	elif not choices.is_empty():
		_page("blessing")

func _page(next: String) -> void:
	screen = next
	page_time = 0.0
	controls.clear()
	selected = -1
	hud.targets.clear()
	world.visible = live
	sound.scene("wind" if live else "title", profile.sound)
	if screen == "map":
		hud.chart()
	hud.queue_redraw()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		if screen == "run":
			_page("pause")
		if live:
			checkpoint()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and hud.tap(event.position):
			get_viewport().set_input_as_handled()
		elif screen == "run":
			controls.finger(event.index, event.position, event.pressed, size.x)
	elif event is InputEventScreenDrag and screen == "run":
		controls.drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and hud.tap(event.position):
			get_viewport().set_input_as_handled()
		elif screen == "run":
			controls.mouse_cast = event.pressed
			controls.mouse_at = event.position
	elif event is InputEventMouseMotion:
		controls.mouse_at = event.position
	elif event is InputEventKey and not event.echo:
		if not event.pressed:
			controls.keys.erase(event.keycode)
			return
		if event.keycode == KEY_ESCAPE:
			back()
		elif screen == "title" and event.keycode == KEY_ENTER:
			action("begin")
		elif screen == "run":
			controls.keyboard = true
			controls.keys[event.keycode] = true
			match event.keycode:
				KEY_Q, KEY_TAB: action("swap")
				KEY_E: action("craft")
				KEY_M: action("map")
				KEY_R: action("pour")
				KEY_P: action("pause")
		elif (event.keycode == KEY_E and screen == "craft") or (event.keycode == KEY_M and screen == "map"):
			back()

func back() -> void:
	match screen:
		"title": get_tree().quit()
		"run": action("pause")
		"help": _page(previous)
		"shop": _page("map")
		"upgrades", "ending": _page("title")
		"abandon": _page("pause")
		"cache", "blessing": pass
		_: _page("run")

func action(key: String, index := -1) -> void:
	sound.play("ui")
	match key:
		"begin":
			if saved.is_empty():
				start_run(randi() & 0x7fffffff)
			else:
				resume_run()
		"help":
			previous = screen
			_page(key)
		"upgrades", "abandon", "map", "shop", "craft", "run":
			_page(key)
		"pause":
			_page("pause")
			checkpoint()
		"back": back()
		"home":
			checkpoint()
			live = false
			_page("title")
		"end": finish("Retired")
		"sound":
			profile.sound = not profile.sound
			sound.scene("wind" if live else "title", profile.sound)
			_write_book()
		"hints":
			profile.hints = not profile.hints
			_write_book()
		"rank":
			var rank: int = profile.ranks[index]
			if rank < 5 and profile.stars >= cost(rank) and saved.is_empty():
				profile.stars -= cost(rank)
				profile.ranks[index] += 1
				sound.play("find")
				_write_book()
		"swap":
			fight.switch_wand(1 - fight.active)
			say(fight.wands[fight.active].name, 0.9)
		"pour":
			if not witch.pour() and witch.doses == 0:
				say("Touch water or acid to refill")
		"slot": _slot(index)
		"drop":
			if selected >= 10 and selected < 20:
				bag[selected - 10] = ""
				selected = -1
		"replace", "rune", "salvage":
			if offer.is_empty():
				return
			if key == "replace":
				fight.wands[index] = offer.wand
				fight.switch_wand(index)
			elif key == "rune":
				if not bag.has(""):
					return
				bag[bag.find("")] = offer.rune
			else:
				gold += 5
				hp = mini(hp + 12, max_hp)
			offer = {}
			_page("run")
			checkpoint()
		"purchase":
			if gold >= 16 and bag.has("") and stock[index] != "":
				gold -= 16
				bag[bag.find("")] = stock[index]
				stock[index] = ""
				sound.play("find")
				checkpoint()
		"buy":
			if gold >= shop_cost and hp < max_hp:
				gold -= shop_cost
				shop_cost += 3
				hp = mini(hp + 25, max_hp)
				sound.play("find")
		"gift": _bless(index)

func cost(rank: int) -> int:
	return [2, 5, 9, 14, 20, 0][rank]

func _slot(index: int) -> void:
	if selected == -1 or selected == index:
		selected = index if selected != index else -1
		return
	if selected == 20 or index == 20:
		var dest := index if selected == 20 else selected
		if dest < 10 and slot_at(dest) == "":
			_put(dest, "dig")
			sound.play("find")
	else:
		var first := slot_at(selected)
		_put(selected, slot_at(index))
		_put(index, first)
		sound.play("find")
	selected = -1

func slot_at(index: int) -> String:
	if index == 20:
		return "dig"
	if index >= 10:
		return bag[index - 10]
	return fight.wands[int(index >= 5)].slots[index % 5]

func _put(index: int, id: String) -> void:
	if index >= 10:
		bag[index - 10] = id
	else:
		var which := int(index >= 5)
		fight.wands[which].slots[index % 5] = id
		fight.reset_wand(which)

func _bless(id: int) -> void:
	if id not in choices:
		return
	boons.append(id)
	match id:
		0: max_hp += 22
		1: fight.power += 0.25
		2: fight.efficiency += 0.35
		3: witch.endurance += 0.75
	hp = mini(max_hp, hp + 40 + (22 if id == 0 else 0))
	shards += 1
	depth += 1
	sound.play("bell")
	_arrive()
	checkpoint()

func say(text: String, seconds := 1.6) -> void:
	message = text
	message_time = seconds

func hurt(amount: int, source: String) -> void:
	if invulnerable > 0 or not live or hp <= 0:
		return
	var loss := maxi(1, roundi(amount * pow(0.88, boons.count(5))))
	hp = maxi(0, hp - loss)
	outcome = source
	invulnerable = 0.72
	damage_flash = 0.26
	sound.play("hit")
	_float(witch.pos, "−%d" % loss, Color("ff9580"))

func _float(at: Vector2, text: String, color: Color) -> void:
	particles.append({"pos":at,"life":1.0,"text":text,"color":color})

func _on_kill(pos: Vector2, value: int) -> void:
	gold += value
	kills += 1
	if kills % 3 == 0:
		hp = mini(max_hp, hp + boons.count(4))
	if profile.hints and kills == 7:
		say("Tap the map to spend gold on healing or runes.", 3.0)
	if kills % 12 == 0:
		shards += 1
		_float(pos, "+1 star", Color("9cedf0"))
	else:
		_float(pos, "+%d" % value, Color("ffce64"))

func finish(result: String) -> void:
	if not live:
		return
	outcome = result
	saved = {}
	live = false
	if result == "victory":
		profile.wins += 1
		shards += 12
	profile.stars += shards
	profile.runs += 1
	profile.best = maxi(profile.best, depth + 1)
	_write_book()
	_page("ending")
	sound.play("bell" if result == "victory" else "death")
	fade = 0.48

func _process(delta: float) -> void:
	size = get_viewport_rect().size
	clock += delta
	page_time += delta
	fade = maxf(0, fade - delta)
	if screen == "run":
		var dt := minf(delta, 0.05)
		_advance(dt)
	if live:
		var view := size * 0.5
		var target: Vector2 = witch.pos + Vector2(witch.velocity.x * 0.32, witch.velocity.y * 0.14 - 7)
		center = center.lerp(target, 1.0 - exp(-delta * 7.5))
		# Keep the witch clear of the HUD even when mining to the bottom edge.
		var inset := Vector2(0, 54)
		center = center.clamp(view * 0.5 - inset, terrain.world_size - view * 0.5 + inset)
		world.position = (view * 0.5 - center).round() * 2
		sky.paint_world(view, center, depth, age)
		field.queue_redraw()
	else:
		sky.paint_menu(size * 0.5, clock)
	hud.queue_redraw()

func _advance(dt: float) -> void:
	age += dt
	save_clock += dt
	invulnerable = maxf(0, invulnerable - dt)
	damage_flash = maxf(0, damage_flash - dt)
	message_time -= dt
	for i in range(particles.size() - 1, -1, -1):
		particles[i].life -= dt
		if particles[i].life < 0:
			particles.remove_at(i)
	terrain.step(dt, witch.pos)
	var move: Vector2 = controls.movement()
	witch.step(dt, move)
	var direction: Vector2 = controls.aim(world.position + witch.pos * 2.0)
	fight.step(dt, witch.pos, direction, controls.firing())
	if controls.firing():
		witch.aim = fight.aim_dir
	elif absf(move.x) > 0.3:
		witch.aim = Vector2(signf(move.x),0)
		fight.aim_dir = witch.aim
	if hp <= 0:
		finish(outcome)
		return
	seen[Vector2i(witch.pos / 48.0)] = true
	_objectives(dt)
	if save_clock >= 30.0 and live:
		checkpoint()

func _objectives(dt: float) -> void:
	var pos: Vector2 = witch.pos
	for i in terrain.caches.size():
		if i not in opened and pos.distance_to(terrain.caches[i]) <= 17:
			opened.append(i)
			offer = {"wand":fight.make_wand(depth), "rune":fight.roll_rune()}
			sound.play("find")
			_page("cache")
			checkpoint()
			return
	if ritual < 0:
		for i in terrain.bells.size():
			if i not in rung and pos.distance_to(terrain.bells[i]) <= 24:
				ritual = i
				progress = 0
				wave = 0
				sound.play("bell")
				next_omen = 3.0
				say("Stay in the glow. " + CLUES[chimes[ritual]] + ".", 3.0)
				break
	if ritual >= 0:
		if pos.distance_to(terrain.bells[ritual]) <= REACH:
			_chime(dt)
			if wave < 3 and progress >= wave * 9:
				fight.summon_wave(pos, wave)
				wave += 1
			progress += dt
			if progress >= BELL_TIME:
				rung.append(ritual)
				omen = {}
				ritual = -1
				shards += 1
				hp = mini(max_hp, hp + 10)
				sound.play("bell")
				say("Bell awakened    +1 star    +10 health")
				checkpoint()
	elif rung.size() == terrain.bells.size() and pos.distance_to(terrain.exit_pos) < 26:
		if depth in KEEPERS and not fight.boss_dead:
			if not guardian:
				guardian = true
				fight.summon_boss(terrain.exit_pos)
				say(fight.boss_name() + " wakes", 2.0)
				checkpoint()
		elif depth == REGIONS.size() - 1:
			finish("victory")
		else:
			var pool := [0,1,2,3,4,5]
			for i in 3:
				choices.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
			sound.play("find")
			_page("blessing")
			checkpoint()

# The three verses rotate between bells. Every effect is preceded by a
# shrinking ring, and only advances while the witch stays in the clearing.
func _chime(dt: float) -> void:
	var kind: int = chimes[ritual]
	if progress >= next_omen:
		next_omen += 6.5
		var p: Vector2 = witch.pos
		if kind == 0:
			for i in 20:
				var loc: Vector2 = terrain.bells[ritual] + Vector2.from_angle(rng.randf_range(-PI, PI)) * 57
				if witch.free_at(loc) and terrain.clear_line(witch.pos,loc):
					p = loc
					break
		var duration := 4.5 if kind == 0 else 1.55
		omen = {"kind":kind, "pos":p, "time":duration, "total":duration}
	if omen.is_empty():
		return
	omen.time -= dt
	if kind == 0 and witch.pos.distance_to(omen.pos) < 15:
		hp = mini(max_hp, hp + 4)
		witch.lift = 1.0
		sound.play("find")
		_float(omen.pos, "+4 HP", Color("8af8c4"))
		omen = {}
	elif omen.time <= 0:
		if kind == 1:
			terrain.blast(omen.pos, 16.0, "fire")
			sound.play("blast")
		elif kind == 2:
			terrain.blast(omen.pos, 19.0, "water")
			sound.play("ice")
		omen = {}

func goal() -> Vector2:
	if ritual >= 0:
		return terrain.bells[ritual]
	# Route downwards even when two distant bells are almost equidistant.
	# All three still respond if the player finds them in another order.
	for i in terrain.bells.size():
		if i not in rung:
			return terrain.bells[i]
	return terrain.exit_pos

func elapsed(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), floori(seconds) % 60]
