extends RefCounted

signal hurt(amount: int, source: String)
signal sound(cue: String)

var land
var pos := Vector2.ZERO
var velocity := Vector2.ZERO
var aim := Vector2.RIGHT
var grounded := false
var flying := false
var lift := 1.0
var endurance := 2.3
var exhausted := false
var soaked := 0.0
var oily := 0.0
var burning := 0.0
var hazard_clock := 0.0
var lift_sound := 0.0
var bottle := "water"
var doses := 3
var pour_cd := 0.0

func arrive(terrain) -> void:
	land = terrain
	pos = terrain.spawn
	grounded = false
	flying = false
	lift = 1.0
	velocity = Vector2.ZERO
	exhausted = false
	hazard_clock = 0.0
	lift_sound = 0.0
	oily = 0.0
	soaked = 0.0
	burning = 0.0
	doses = 3
	bottle = "water"
	pour_cd = 0.0

func pack_state() -> Dictionary:
	return {"pos":pos, "velocity":velocity, "aim":aim, "lift":lift, "soaked":soaked,
		"oily":oily, "burning":burning, "bottle":bottle, "doses":doses, "endurance":endurance, "exhausted":exhausted}

func restore_state(data: Dictionary) -> void:
	for key in data:
		set(key, data[key])

func free_at(p: Vector2) -> bool:
	for x in [-4, 0, 4]:
		for y in [-7, -3, 1, 4, 7]:
			if land.solid(p + Vector2(x, y)):
				return false
	return true

func _walk(step: Vector2) -> void:
	if free_at(pos + step):
		pos += step
		return
	if step.x != 0:
		if grounded:
			for h in range(1, 5):
				if free_at(pos + step + Vector2.UP * h):
					pos += step + Vector2.UP * h
					return
		velocity.x = 0
	else:
		velocity.y = 0

func pour() -> bool:
	if doses <= 0 or pour_cd > 0.0:
		return false
	doses -= 1
	pour_cd = 0.65
	var target := pos
	if bottle != "water" or burning <= 0.0:
		for i in range(1, 51):
			if land.solid(pos + aim * i):
				break
			target = pos + aim * i
	land.blast(target, 12.0, bottle)
	if bottle == "water":
		burning = 0.0
		oily = 0.0
		soaked = 4.0
	sound.emit("ice")
	return true

func step(dt: float, move: Vector2) -> void:
	lift_sound -= dt
	pour_cd -= dt
	grounded = not free_at(pos + Vector2.DOWN)
	var middle: int = land.material(pos)
	var wet: bool = middle in [land.WATER, land.OIL, land.ACID, land.CHARGE]
	_environment(dt, middle)
	if grounded or wet:
		lift = minf(1.0, lift + dt * 0.85)
	elif move.y > -0.22 and velocity.y > 0:
		lift = minf(1.0, lift + dt * 0.08)
	# When lift runs out, let the meter recover enough for a useful jump.
	if lift <= 0.0:
		exhausted = true
	elif lift >= 0.32 or wet:
		exhausted = false
	flying = move.y < -0.22 and lift > 0.0 and not exhausted
	if flying:
		if lift_sound <= 0:
			sound.emit("fly")
			lift_sound = 0.72
		lift = maxf(0.0, lift - dt / endurance)
		if lift == 0.0:
			exhausted = true
		velocity.y = move_toward(velocity.y, -85 * clampf(-move.y * 1.55, 0.42, 1.0), 610 * dt)
	else:
		velocity.y = move_toward(velocity.y, (50 if wet else 128) + maxf(0, move.y) * 50, 330 * dt)
	var traction := 175.0 if oily > 0 or land.material(pos + Vector2(0,8)) == land.ICE else 620.0
	velocity.x = move_toward(velocity.x, move.x * (60 if wet else 87), traction * dt)
	var motion := velocity * dt
	var parts := maxi(1, ceili(maxf(absf(motion.x), absf(motion.y))))
	for i in parts:
		if motion.x != 0.0:
			_walk(Vector2(motion.x / parts, 0))
		if motion.y != 0.0:
			_walk(Vector2(0, motion.y / parts))

func _environment(dt: float, middle: int) -> void:
	hazard_clock -= dt
	oily = maxf(0, oily - dt)
	soaked = maxf(0, soaked - dt)
	burning = maxf(0, burning - dt)
	var contacts := [middle, land.material(pos + Vector2(0, 7)), land.material(pos - Vector2(0, 6))]
	if land.WATER in contacts:
		soaked = 4
		burning = 0
		oily = 0
		if doses == 0 or bottle == "water":
			bottle = "water"
			doses = 3
	elif land.OIL in contacts:
		oily = 8
		soaked = 0
	elif land.ACID in contacts and doses == 0:
		bottle = "acid"
		doses = 3
	if land.FIRE in contacts or land.LAVA in contacts:
		if soaked <= 0.0:
			burning = 5 if oily > 0.0 else 2.5
		soaked = maxf(0, soaked - dt * 4)
	if hazard_clock > 0:
		return
	hazard_clock = 0.72
	if land.LAVA in contacts:
		hurt.emit(12, "Molten stone")
	elif land.CHARGE in contacts:
		hurt.emit(8, "Charged water")
	elif land.ACID in contacts:
		hurt.emit(6, "Acid")
	elif burning > 0:
		hurt.emit(4, "Fire")
	else:
		hazard_clock = 0
