extends Node2D
## A view in terrain coordinates. Mountains, vaulted stone and suspended dust
## move at different rates, with no simulation state to save or restore.

const VESPERS := preload("res://assets/art/vespers.png")
const RIBBON := preload("res://assets/art/ribbon.png")
const GLOW := preload("res://assets/art/glow.png")
const VAULT := preload("res://assets/art/vault.png")
const DISTANCE := [
	preload("res://assets/art/depth0.png"),
	preload("res://assets/art/depth1.png"),
	preload("res://assets/art/depth2.png"),
	preload("res://assets/art/depth3.png"),
	preload("res://assets/art/depth4.png"),
	preload("res://assets/art/depth5.png"),
	preload("res://assets/art/depth6.png"),
]
const DUST := ["ffe090", "bdeaaa", "ff8156", "ffb2ca", "8ae2e8", "d5a7fd", "ffac52"]
var _extent := Vector2.ZERO
var _camera := Vector2.ZERO
var _depth := -1
var _time := 0.0

func paint_menu(size: Vector2, time: float) -> void:
	_extent = size
	_depth = -1
	_time = time
	queue_redraw()

func paint_world(size: Vector2, cam_center: Vector2, depth: int, time: float) -> void:
	_extent = size
	_camera = cam_center
	_depth = depth
	_time = time
	queue_redraw()

func _draw() -> void:
	if _extent.x <= 0:
		return
	if _depth < 0:
		_paint_night()
	else:
		_paint_vault()

func _shine(at: Vector2, radius: float, shade: Color) -> void:
	var half := Vector2.ONE * radius
	draw_texture_rect(GLOW, Rect2(at - half, half * 2), false, shade)

func _paint_night() -> void:
	# The view expands in either axis on tablets and ultrawide phones.
	var origin := Vector2(roundf((_extent.x - 480) * 0.65), roundf((_extent.y - 270) * 0.5))
	draw_rect(Rect2(Vector2.ZERO, _extent), Color("090c20"))
	draw_texture(VESPERS, origin - Vector2(352, 120))
	var frame := int(_time * 8) % 8
	draw_texture_rect_region(RIBBON, Rect2(origin + Vector2(394, 118), Vector2(66, 54)), Rect2(frame * 66, 0, 66, 54))
	_shine(origin + Vector2(345, 137), 20 + 5 * sin(_time * 3), Color(1.0, 0.72, 0.32, 0.48))
	_shine(origin + Vector2(292, 99), 18, Color(1, 0.52, 0.2, 0.28 + 0.12 * sin(_time * 1.8)))
	for i in 45:
		var phase := _time * 0.43 + i * 3.54
		var local := Vector2(196 + (i * 73) % 309 + sin(phase) * 9, 130 + (i * 27) % 132 + cos(phase * 1.17) * 5)
		var lum := 0.55 + 0.44 * sin(phase * 3.3)
		var at := (origin + local).round()
		_shine(at, 7 + 4 * lum, Color(1, 0.42, 0.1, 0.6 * lum))
		draw_rect(Rect2(at, Vector2.ONE), Color(1, 0.92, 0.5, lum))
		if lum > 0.9:
			draw_rect(Rect2(at - Vector2.DOWN, Vector2(1, 3)), Color(1, 0.73, 0.4, (lum - 0.9) * 7))
	for i in 12:
		var age := fmod(_time * 0.085 + i * 0.526, 1.0)
		var x := 449 - age * 180 + 47 * sin(age * 8 + i)
		var y := 37 + age * 215 + sin(age * 24) * 3
		var at := origin + Vector2(roundf(x), roundf(y))
		var tint := Color("fa7955", sin(PI * age) * 0.88)
		draw_rect(Rect2(at, Vector2(2, 1)), tint)
		draw_rect(Rect2(at + Vector2(signf(sin(age * TAU * 5)), 1), Vector2.ONE), tint.darkened(0.24))

func _paint_vault() -> void:
	var focus := _camera - Vector2(672, 672)
	var half := _extent * 0.5
	var far_pos := (half - Vector2(512, 320) - focus * 0.217).round()
	var near_pos := (half - Vector2(512, 430) - focus * 0.4).round()
	draw_texture(DISTANCE[_depth], far_pos)
	draw_texture(VAULT, near_pos, Color(1, 1, 1, 0.39))
	var color := Color(DUST[_depth])
	for i in 36:
		var phase := i * 3.52 + _time * 0.93
		var local := Vector2(i * 101.25 + sin(phase) * 5, i * 43.75 - _time * 7 + sin(phase * 0.71) * 4)
		var at := (local - focus * (0.46 + 0.12 * (i % 3))).posmodv(_extent).round()
		color.a = 0.36 + 0.31 * cos(phase)
		draw_rect(Rect2(at, Vector2.ONE), color)
