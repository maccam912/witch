extends Node2D
## The air in front of the caverns. Coordinates here are single material pixels.

const Sprites = preload("res://scripts/sprites.gd")
const LIGHT = preload("res://assets/art/glow.png")
const AMBER := Color("ffbf5b")
const MINT := Color("83e8c6")
var game

func _light(p: Vector2, r: float, c: Color, opacity: float) -> void:
	draw_texture_rect(LIGHT, Rect2(p - Vector2.ONE * r, Vector2.ONE * 2.0 * r), false, Color(c, opacity))

func _draw() -> void:
	var terrain = game.terrain
	var avatar = game.witch
	var t: float = game.age
	var p: Vector2 = avatar.pos.round()
	var pulse := 0.5 + 0.5 * sin(t * 3.2)
	var focus: Vector2 = game.center
	for i in 42:
		var size: Vector2 = game.size * 0.5
		var x := fposmod(i * 143.0 + t * (i % 3 + 1.0) * 1.7 + 7 * sin(t + i) - focus.x * 0.77, size.x)
		var y := fposmod(i * 77.0 - t * (i % 3 + 0.4) * 3.5 - focus.y * 0.77, size.y)
		var dot_pos := (focus - size * 0.5 + Vector2(x,y)).round()
		draw_rect(Rect2(dot_pos, Vector2.ONE), Color(AMBER, 0.36 + 0.29 * sin(t * 2 + i)))
	for i in terrain.bells.size():
		var bell: Vector2 = terrain.bells[i]
		if bell.distance_to(p) > 510:
			continue
		var done: bool = i in game.rung
		_light(bell, 50 + pulse * 8, MINT if done else AMBER, 0.25)
		if game.ritual == i:
			_light(bell, game.REACH, AMBER, 0.14)
			for n in 95:
				var q: Vector2 = bell + Vector2.from_angle(TAU * n / 95 + t * 0.08) * game.REACH
				draw_rect(Rect2(q.round(), Vector2(2,2)), Color(AMBER, 0.65))
			draw_arc(bell, 26, -PI * 0.5, TAU * game.progress / game.BELL_TIME - PI * 0.5, 56, AMBER, 2)
		Sprites.bell(self, bell, done, t)
	for i in terrain.caches.size():
		var point: Vector2 = terrain.caches[i]
		if i not in game.opened and point.distance_to(p) < 470:
			_light(point, 34 + 4 * pulse, MINT, 0.22)
			Sprites.cache(self, point, t)
	var unlocked: bool = game.rung.size() == 3 and (not game.guardian or game.fight.boss_dead)
	Sprites.gate(self, terrain.exit_pos, unlocked, t)
	if not game.omen.is_empty():
		var omen: Dictionary = game.omen
		var tint: Color = [MINT, Color("ff6343"), Color("59caff")][omen.kind]
		_light(omen.pos, 32.0, tint, 0.48)
		draw_arc(omen.pos, 6 + 22 * omen.time / omen.total, 0, TAU, 40, tint, 1.5)
		for axis in [Vector2.UP, Vector2.LEFT]:
			draw_line(omen.pos - axis * 4, omen.pos + axis * 4, tint, 2)
		draw_circle(omen.pos, 2, Color("fff6d5"))
	_light(p, 64 + 3 * pulse, Color("ffd897"), 0.12)
	if avatar.flying or avatar.burning > 0 or avatar.soaked > 0:
		for i in 10:
			var f := fposmod(t * 2 + i * 0.1, 1.0)
			var flame: bool = avatar.burning > 0
			var color := Color("ff7743") if flame else (Color("64cefb") if avatar.soaked > 0 else AMBER)
			var pos := p + Vector2(5 * sin(9 * i + t * 8), 6 + f * (-25 if flame else 15))
			pos.x -= avatar.velocity.x * f * 0.18
			draw_rect(Rect2(pos.round(), Vector2(2,2)), Color(color, 1.0 - f))
	if game.invulnerable > 0 and game.invulnerable < 0.72:
		draw_arc(p, 14 + pulse, 0, TAU, 30, Color("ff907a99"))
	Sprites.witch(self, p, avatar.aim, avatar.velocity, t, avatar.flying)
	if game.controls.firing() and game.controls.aim(Vector2.ZERO) != Vector2.ZERO:
		for i in 6:
			var q: Vector2 = p + avatar.aim * (22 + 5 * i)
			if terrain.solid(q):
				break
			draw_rect(Rect2(q.round(), Vector2.ONE), Color(1, 0.94, 0.68, 0.9 - i * 0.1))
