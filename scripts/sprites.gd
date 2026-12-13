extends RefCounted
## Pixel figures from tools/paint.py. Each action is one 8-frame row.
const FIGURES := preload("res://assets/art/figures.png")
const GLINTS := preload("res://assets/art/glints.png")
const LIGHT := preload("res://assets/art/glow.png")
const SPECIES := {"moth":3, "toad":4, "wisp":5, "briar":6, "owl":7, "boss":8,
	"ram":13, "orchid":14, "raven":15}
const RATES := {"moth":17.0, "toad":4.0, "wisp":11.0, "briar":6.0, "owl":9.0, "boss":7.0,
	"ram":7.0, "orchid":6.0, "raven":10.0}
const KEEPERS := {"ram":Color("5dc8ff"), "orchid":Color("ff5170"), "raven":Color("9b60ff")}

static func _frame(canvas: CanvasItem, pos: Vector2, row: int, tick: int, left := false, flash := false, shade := Color.WHITE) -> void:
	var src := Rect2((tick % 8) * 64, row * 64, 64, 64)
	var extents := Vector2(-64 if left else 64, 64)
	var offset := Vector2(31 if left else 32, 40 if row in [11, 12] else 32)
	var dest := Rect2(pos.round() - offset, extents)
	canvas.draw_texture_rect_region(GLINTS if flash else FIGURES, dest, src, shade)

static func _aura(canvas: CanvasItem, pos: Vector2, radius: float, tint: Color) -> void:
	var half := Vector2.ONE * radius
	canvas.draw_texture_rect(LIGHT, Rect2(pos - half, half * 2.0), false, tint)

static func _point(canvas: CanvasItem, pos: Vector2, tint: Color) -> void:
	canvas.draw_rect(Rect2(pos.round(), Vector2.ONE), tint)

static func witch(canvas: CanvasItem, pos: Vector2, aim: Vector2, velocity: Vector2, time: float, flying: bool) -> void:
	var side := -1 if aim.x < 0.0 else 1
	var here := pos.round()
	var run := absf(velocity.x) > 5
	var row := 2 if flying or absf(velocity.y) > 10 else (1 if run else 0)
	var tick := int(time * (14 if run else 5))
	var swell := 1.5 if run or flying else 1.0
	# The scarf streams in the wind, lifting as the traveller falls.
	for i in range(12):
		var point := here + Vector2(-side * (i + 2), sin(i * 0.53 - time * 7) * swell - i * clampf(velocity.y / 240.0, -0.35, 0.53))
		_point(canvas, point, Color("fd623e"))
		_point(canvas, point + Vector2.DOWN, Color("e33440"))
		if i < 9:
			_point(canvas, point + Vector2(0, 2), Color("a01e3b"))
	if flying:
		for i in range(8):
			var elapsed := fmod(time * 2.1 + i * 0.413, 1.0)
			var spread := sin(i * 5.37 + time) * (3 + elapsed * 6)
			var spark := here + Vector2(spread, 6 + elapsed * 17)
			_point(canvas, spark, Color(0.62, 1.0, 0.85, 1 - elapsed))
		_aura(canvas, here + Vector2(0, 7), 14, Color(0.31, 1.0, 0.81, 0.63))
	_frame(canvas, here, row, tick, side < 0)
	var start := here + Vector2(side * 2, 1)
	var tip := (start + aim.normalized() * 9).round()
	canvas.draw_line(start + Vector2.DOWN, tip + Vector2.DOWN, Color("512336"))
	canvas.draw_line(start, tip, Color("ed974f"))
	_aura(canvas, tip, 9.0, Color(1.0, 0.55, 0.18, 0.78))
	canvas.draw_rect(Rect2(tip - Vector2.ONE, Vector2(3, 3)), Color("ffa648"))
	_point(canvas, tip, Color("ffffda"))
	_point(canvas, start, Color("ffdf9a"))

static func enemy(canvas: CanvasItem, kind: String, pos: Vector2, facing: float, time: float, flash: bool) -> void:
	if kind == "boss":
		_aura(canvas, pos, 68 + 6 * sin(time * 5), Color(1, 0.3, 0.14, 0.43))
	elif kind in KEEPERS:
		_aura(canvas, pos, 48 + 5 * sin(time * 4), Color(KEEPERS[kind], 0.42))
	elif kind == "wisp":
		_aura(canvas, pos, 18, Color(0.44, 0.39, 1, 0.54))
	var tick := int(time * float(RATES.get(kind, 9.0)))
	_frame(canvas, pos, SPECIES.get(kind, 3), tick, facing < 0, flash)

static func bell(canvas: CanvasItem, pos: Vector2, active: bool, time: float) -> void:
	var core := pos - Vector2(0, 5)
	if not active:
		_aura(canvas, core, 43 + sin(time * 3) * 4, Color(1, 0.56, 0.16, 0.61))
		_frame(canvas, pos, 9, 0)
		_aura(canvas, core, 12, Color(1, 0.86, 0.3, 0.5))
	else:
		_frame(canvas, pos, 9, int(time * 7), false, false, Color("94d4ce"))
		_aura(canvas, core, 24, Color(0.18, 1, 0.76, 0.52))
	for i in range(6):
		var elapsed := fmod(time * 0.52 + i / 6.0, 1.0)
		var spark := core + Vector2(sin(i * 7.9 + time * 1.3) * 12, 10 - 32 * elapsed)
		_point(canvas, spark, Color("8fffc5" if active else "fff192"))

static func cache(canvas: CanvasItem, pos: Vector2, time: float) -> void:
	_aura(canvas, pos, 26, Color(1, 0.54, 0.14, 0.46))
	_frame(canvas, pos, 10, int(time * 6))

static func gate(canvas: CanvasItem, pos: Vector2, active: bool, time: float) -> void:
	if active:
		_aura(canvas, pos - Vector2(0, 9), 50, Color(0.12, 1, 0.7, 0.64))
	_frame(canvas, pos, 12 if active else 11, int(time * 10))
