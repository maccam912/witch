extends RefCounted

var sticks := [-1, -1]
var anchors := [Vector2.ZERO, Vector2.ZERO]
var axes := [Vector2.ZERO, Vector2.ZERO]
var mouse_cast := false
var mouse_at := Vector2.ZERO
var keys := {}
var keyboard := false

func clear() -> void:
	sticks = [-1, -1]
	axes = [Vector2.ZERO, Vector2.ZERO]
	mouse_cast = false
	keys.clear()

func finger(index: int, point: Vector2, pressed: bool, width: float) -> void:
	if not pressed:
		var side := sticks.find(index)
		if side >= 0:
			sticks[side] = -1
			axes[side] = Vector2.ZERO
		return
	keyboard = false
	var side := int(point.x >= width * 0.5)
	if sticks[side] == -1:
		sticks[side] = index
		anchors[side] = point
		axes[side] = Vector2.ZERO

func drag(index: int, point: Vector2) -> void:
	var side := sticks.find(index)
	if side == -1:
		return
	var offset: Vector2 = point - anchors[side]
	if offset.length() > 65.0:
		anchors[side] = point - offset.limit_length(65)
	axes[side] = offset.limit_length(48) / 48.0

func movement() -> Vector2:
	var raw: Vector2 = axes[0]
	if keyboard:
		raw = Vector2(int(keys.has(KEY_D) or keys.has(KEY_RIGHT)) - int(keys.has(KEY_A) or keys.has(KEY_LEFT)),
			int(keys.has(KEY_S) or keys.has(KEY_DOWN)) - int(keys.has(KEY_W) or keys.has(KEY_UP) or keys.has(KEY_SPACE)))
	if raw.length() < 0.13:
		return Vector2.ZERO
	return (raw * 1.35).limit_length(1.0)

func aim(hero_screen: Vector2) -> Vector2:
	if mouse_cast:
		return hero_screen.direction_to(mouse_at)
	if axes[1].length() >= 0.2:
		return axes[1].normalized()
	return Vector2.ZERO

func firing() -> bool:
	return mouse_cast or sticks[1] >= 0 or keys.has(KEY_F)
