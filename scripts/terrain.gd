extends Node2D
## A stratum is a one-pixel-per-cell map. The generation pass paints a matching
## bitmap, split into tiles so a drop of water never uploads an entire level.

const GLOW := preload("res://assets/art/glow.png")
const AIR := 0
const ROCK := 1
const SAND := 2
const WATER := 3
const OIL := 4
const ACID := 5
const FIRE := 6
const LAVA := 7
const STEAM := 8
const ICE := 9
const WOOD := 10
const BRICK := 11
const MOSS := 12
const BEDROCK := 13
const CHARGE := 14
const SOLIDS := (1 << ROCK) | (1 << SAND) | (1 << ICE) | (1 << WOOD) | (1 << BRICK) | (1 << MOSS) | (1 << BEDROCK)
const MOBILE := (1 << WATER) | (1 << OIL) | (1 << ACID) | (1 << SAND) | (1 << LAVA) | (1 << FIRE) | (1 << STEAM) | (1 << CHARGE)
const FLUIDS := (1 << WATER) | (1 << OIL) | (1 << ACID) | (1 << LAVA) | (1 << CHARGE)
const BURNS := (1 << WOOD) | (1 << MOSS) | (1 << OIL)
const TILE := 192
const SIDE := 7
const W := SIDE * TILE
const H := W
const STEP := 1.0 / 30.0
const MAX_ACTIVE := 1050
const PALETTES := [
	# Stone shadow, facets, roof, cliff, turf shadow, turf, tips, flowers
	["100f20", "19172a", "25243a", "403248", "254746", "419272", "93cf76", "ffd772"],
	["101225", "1a1b32", "2b304d", "3e5374", "477697", "80b5c5", "d3f1da", "ffe5b2"],
	["180e1c", "251323", "41212c", "703136", "9b4328", "d76629", "ffad43", "ffe695"],
	["160e24", "23132f", "392048", "5f3653", "803c62", "c7658c", "ff9e9c", "ffe49a"],
	["0b1020", "131d33", "20304a", "244661", "175e6c", "38a9a0", "82e1c1", "f77483"],
	["120e21", "1d1331", "312148", "433360", "604691", "8769c8", "b79aec", "ffb875"],
	["170f1e", "241729", "402734", "684036", "985337", "d78843", "ffd378", "fff3c6"]
]
const POOLS := [
	[WATER, WATER, OIL, SAND, WATER],
	[WATER, ICE, WATER, SAND, ACID],
	[LAVA, SAND, OIL, WATER, OIL],
	[ACID, WATER, SAND, ACID, OIL],
	[WATER, WATER, WATER, OIL, ACID],
	[ACID, LAVA, WATER, ICE, OIL],
	[LAVA, WATER, OIL, SAND, ACID]
]

var world_size := Vector2(W, H)
var spawn := Vector2(672, 164)
var exit_pos := Vector2.ZERO
var bells: Array[Vector2] = []
var caches: Array[Vector2] = []
var nests: Array[Vector2] = []

var _rng := RandomNumberGenerator.new()
var _depth := 0
var _pal := PackedColorArray()
var _map: Image
var _art: Image
var _cells: PackedByteArray
var _cuts: Array[Rect2i] = []
var _ponds: Array[Vector2i] = []
var _lights: Array[Vector2i] = []
var _ripples: Array[Vector2i] = []
var _tiles: Array[ImageTexture] = []
var _dirty := PackedByteArray()
var _modified := PackedInt32Array()
var _touched := PackedByteArray()
var _queue := PackedInt32Array()
var _scheduled := PackedByteArray()
var _read := 0
var _accum := 0.0
var _clock := 0.0
var _focus := Vector2.ZERO


func generate(run_seed: int, depth: int) -> void:
	_depth = depth
	_rng.seed = run_seed ^ ((depth + 1) * 0x192b59cf)
	bells.clear()
	caches.clear()
	nests.clear()
	_lights.clear()
	_ripples.clear()
	_queue.clear()
	_modified.clear()
	_read = 0
	_accum = 0.0
	_clock = 0.0
	_focus = spawn
	_scheduled.resize(W * H)
	_scheduled.fill(0)
	_touched.resize(W * H)
	_touched.fill(0)
	_dirty.resize(SIDE * SIDE)
	_dirty.fill(1)
	_pal.clear()
	for c in PALETTES[depth]:
		_pal.append(Color(c))
	_art = Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	_map = Image.create_empty(W, H, false, Image.FORMAT_L8)
	_map.fill(_id_color(ROCK))
	_stone()
	_layout()
	_carve()
	_ponds_and_seams()
	_scenery()
	_map = null
	_flush()
	queue_redraw()


func _id_color(id: int) -> Color:
	return Color.from_rgba8(id, id, id)


func _rand(a: int, b: int) -> int:
	return _rng.randi_range(a, b)


func _stone() -> void:
	# Narrow, tilted shelves and angular feldspar inclusions cut through the dark mass.
	_art.fill(_pal[0])
	for i in 4300:
		var x := _rand(-50, W)
		var y := _rand(0, H)
		var width := _rand(4, 75)
		var height := _rand(2, 16)
		var shade := _pal[0].lerp(_pal[1], _rng.randf_range(0.2, 0.9))
		var lean := _rand(-2, 2)
		for j in range(0, width, 4):
			var h := mini(height, mini(j + 1, width - j))
			_art.fill_rect(Rect2i(x + j, y + ((j * lean) >> 3), 4, h), shade)
	for i in 135:
		var x := _rand(12, W - 12)
		var y := _rand(12, H - 12)
		for j in _rand(7, 25):
			_art.fill_rect(Rect2i(x, y, _rand(1, 5), _rand(1, 3)), _pal[_rand(2, 3)])
			if _rand(0, 7) == 0:
				_art.fill_rect(Rect2i(x + 1, y, 2, 1), _pal[5])
			x += _rand(-3, 5)
			y += _rand(-1, 3)


func _layout() -> void:
	# Horizontally interlinked galleries form a backbone. Randomly staggered
	# shafts make loops, blind side rooms contain caches and sealed springs.
	var rooms: Array[Vector2i] = []
	for row in 6:
		for col in 6:
			var room := Vector2i(147 + col * 210 + _rand(-27, 27), 303 + row * 156 + _rand(-25, 25))
			rooms.append(room)
	var first := _rand(0, 1)
	for i in 3:
		var on_left := (first + i) % 2 == 0
		var col := _rand(0, 1) if on_left else _rand(4, 5)
		bells.append(Vector2(rooms[(2 * i + 1) * 6 + col] - Vector2i(0, 8)))
	exit_pos = Vector2(672 + _rand(-80, 80), 1254)
	_grotto(Vector2i(spawn) + Vector2i(0, 8), 438, 260, true)
	_grotto(Vector2i(exit_pos) + Vector2i(0, 8), 357, 129, true)
	for side in [-1, 1]:
		_shaft(Vector2i(672 + side * _rand(124, 164), 172), rooms[2 if side < 0 else 3], 672)
		var a := rooms[31 if side < 0 else 34]
		_shaft(a + Vector2i(-side * 54, 0), Vector2i(exit_pos) + Vector2i(side * 219, 8), a.x)
	for i in rooms.size():
		var p := rooms[i]
		var center := Vector2(p - Vector2i(0, 8))
		_grotto(p, _rand(63, 116), _rand(75, 126))
		if not bells.has(center) and caches.size() < 7 and i >= 3 + caches.size() * 4 and (_rand(0, 1) == 1 or i >= 4 + caches.size() * 4):
			caches.append(center)
		if spawn.distance_to(center) > 199:
			nests.append(center - Vector2(0, _rand(23, 39)))
		if i % 6 != 5:
			_gallery(p, rooms[i + 1])
	for row in 5:
		# Branches inside a tier can lead to descending passages on either side.
		for half in 2:
			var i := 6 * row + 3 * half + _rand(0, 2)
			var sign_x := 1 if _rand(0, 1) == 1 else -1
			_shaft(rooms[i] + Vector2i(sign_x * 51, 0), rooms[i + 6], rooms[i].x)
		if _rand(0, 2) == 0:
			var i := 6 * row + _rand(1, 4)
			_shaft(rooms[i] - Vector2i(52, 0), rooms[i + 6], rooms[i].x)
	var secret_row := _rand(0, 5)
	for i in 6:
		# A secret vault with a diggable entrance hides the final cache.
		var p := rooms[i * 6 + (0 if i % 2 == 0 else 5)]
		p.x = 39 if i % 2 == 0 else W - 39
		_grotto(p, 25, 47)
		if i == secret_row:
			caches.append(Vector2(p - Vector2i(0, 8)))


func _cut(x: int, y: int, w: int, h: int) -> void:
	var bounds := Rect2i(x, y, w, h).intersection(Rect2i(6, 0, W - 12, H - 6))
	if bounds.has_area():
		_cuts.append(bounds)
		_map.fill_rect(bounds, Color.BLACK)


func _grotto(center: Vector2i, half: int, high: int, grand := false) -> void:
	var rough := 0.0
	var ridge := 0.0
	var phase := _rng.randf() * TAU
	for dx in range(-half, half + 1):
		var q := absf(float(dx) / half)
		ridge = clampf(ridge * 0.94 + _rng.randf_range(-1.5, 1.5), -5, 5)
		rough = clampf(rough * 0.96 + _rng.randf_range(-2.7, 2.7), -12, 12)
		var lip := 0 if abs(dx) < (70 if grand else 24) else int(ridge + 5 * sin(dx * 0.073 + phase))
		var toe := center.y + lip - int(pow(q, 7) * high * 0.18)
		var crown := center.y - int(high * (1.0 - pow(q, 4) * 0.54)) + int(rough + 6 * sin(dx * 0.11 + phase))
		if not grand and center.y < 345:
			crown = maxi(crown, 191 + int(rough * 0.5))
		_cut(center.x + dx, crown, 1, maxi(12, toe - crown))


func _gallery(a: Vector2i, b: Vector2i) -> void:
	var slope := _rand(-40, 20)
	var wide := _rand(35, 61)
	var roll := 0.0
	var n := b.x - a.x
	for dx in n:
		var t := float(dx) / n
		roll = clampf(roll * 0.95 + _rng.randf_range(-1.3, 1.3), -6.0, 6.0)
		var y := lerpf(a.y, b.y, t) + sin(t * PI) * slope - 6.0
		var floor_y := int(y + roll)
		if dx < 25 or dx > n - 25:
			floor_y = mini(floor_y, a.y if dx < 25 else b.y)
		var h := wide + int(5 * sin(dx * 0.098) + roll)
		if a.y < 345:
			h = mini(h, floor_y - 186)
		_cut(a.x + dx, floor_y - h, 1, h)
	if _rand(0, 3) != 0:
		_ponds.append(Vector2i((a.x + b.x) >> 1, ((a.y + b.y) >> 1) + slope - 6))


func _shaft(a: Vector2i, b: Vector2i, anchor_x: int) -> void:
	var bow := _rand(-36, 36)
	var size := _rand(23, 35)
	var roll := 0.0
	for y in range(a.y - 32, b.y - 24):
		roll = clampf(roll * 0.93 + _rng.randf_range(-1.6, 1.6), -6, 6)
		var t := clampf(float(y - a.y - 12) / (b.y - a.y - 37), 0, 1)
		var middle := int(lerpf(a.x, b.x, t) + bow * sin(t * PI) + roll)
		var r := maxi(23, size + int(5 * sin(y * 0.135) + roll * 0.4))
		if y < a.y + 12:
			# A shaft cannot undercut the center of its starting platform.
			var margin := (90 if a.y == 172 else 20) + r
			middle = maxi(middle, anchor_x + margin) if a.x > anchor_x else mini(middle, anchor_x - margin)
		_cut(middle - r, y, r * 2, 1)


func _carve() -> void:
	_cells = _map.get_data()
	# Back-to-front strata. Shelves get long shadows below their lit upper lip.
	var tops: Array[Vector2i] = []
	var roofs: Array[Vector2i] = []
	for r in _cuts:
		var x := r.position.x
		var y := r.position.y
		if r.size.x > 1:
			if _cells[y * W + x - 1] == ROCK:
				_art.fill_rect(Rect2i(x - 6, y, 6, 1), _pal[1])
				_art.fill_rect(Rect2i(x - 2, y, 2, 1), _pal[2])
			if _cells[y * W + r.end.x] == ROCK:
				_art.fill_rect(Rect2i(r.end.x, y, 6, 1), _pal[1])
				_art.fill_rect(Rect2i(r.end.x, y, 2, 1), _pal[2])
			continue
		if _cells[r.end.y * W + x] == ROCK:
			tops.append(Vector2i(x, r.end.y))
		if y > 1 and _cells[(y - 1) * W + x] == ROCK:
			roofs.append(r.position)
	for p in roofs:
		var t := int(sin(p.x * 0.062) * 4.0) + _rand(0, 3)
		_art.fill_rect(Rect2i(p.x, p.y - 14 - t, 1, 14 + t), _pal[1])
		_art.fill_rect(Rect2i(p.x, p.y - 6 - (t >> 1), 1, 6 + (t >> 1)), _pal[2])
		_art.fill_rect(Rect2i(p.x, p.y - _rand(1, 3), 1, 3), _pal[3])
	for p in tops:
		var t := int(sin(p.x * 0.13) * 3 + sin(p.x * 0.043) * 3) + _rand(0, 4)
		_art.fill_rect(Rect2i(p, Vector2i(1, 21 + t)), _pal[1])
		_art.fill_rect(Rect2i(p, Vector2i(1, 13 + t)), _pal[2])
		_art.fill_rect(Rect2i(p, Vector2i(1, 8 + (t >> 1))), _pal[3])
		_art.fill_rect(Rect2i(p, Vector2i(1, 4 + (t >> 1))), _pal[4])
		_art.fill_rect(Rect2i(p, Vector2i(1, _rand(1, 3))), _pal[5])
		if _rand(0, 5) != 0:
			_art.set_pixelv(p, _pal[6])
		_cells[p.y * W + p.x] = MOSS if _depth != 1 else ICE
	for r in _cuts:
		_art.fill_rect(r, Color.TRANSPARENT)
	_cuts.clear()
	for p in roofs:
		if _rand(0, 43) == 0:
			_vine(p, _rand(7, 34))
	for p in tops:
		if _rand(0, 2) == 0:
			_sprig(p)
	# Non-erodible rim beneath the painted stone.
	for i in 6:
		for x in W:
			_cells[(H - 1 - i) * W + x] = BEDROCK
		for y in H:
			_cells[y * W + i] = BEDROCK
			_cells[y * W + W - 1 - i] = BEDROCK


func _ponds_and_seams() -> void:
	for p in _ponds:
		var r := _rand(15, 35)
		var y := p.y - 18
		for x in range(p.x - r, p.x + r + 1):
			var bottom := p.y - 14
			while bottom < p.y + 25 and _cells[bottom * W + x] == AIR:
				bottom += 1
			y = maxi(y, bottom)
		if y > p.y + 22:
			continue
		var kind: int = POOLS[_depth][_rand(0, 4)]
		var h := _rand(8, 17)
		if not _sealed(p.x, y, r, h):
			continue
		for dx in range(-r, r + 1):
			var x := p.x + dx
			var dip := int((1.0 - pow(float(dx) / r, 4)) * h)
			var lip := y
			while lip > y - 32 and _cells[(lip - 1) * W + x] != AIR:
				lip -= 1
			for line in range(lip - 7, y + dip):
				_paint(line * W + x, kind if line >= y else AIR)
		if FLUIDS & (1 << kind):
			_ripples.append(Vector2i(p.x, y))
	# Puncturing a stone blister releases its contents into the room beneath.
	for attempt in 180:
		var x := _rand(56, W - 58)
		var y := _rand(228, H - 110)
		var r := _rand(10, 28)
		if not _sealed(x, y, r, 18) or _cells[(y + 37) * W + x] != AIR:
			continue
		var kind: int = POOLS[_depth][_rand(0, 4)]
		for dx in range(-r, r + 1):
			var tip := int(7 * (1 - pow(float(dx) / r, 2)))
			for dy in range(9 - tip, 9 + tip):
				_paint((y + dy) * W + x + dx, kind)
	_ponds.clear()


func _sealed(x: int, y: int, r: int, h: int) -> bool:
	for dx in range(-r - 2, r + 3):
		for dy in range(0, h + 2):
			if _cells[(y + dy) * W + x + dx] == AIR:
				return false
	return true


func _scenery() -> void:
	# Half-buried masonry and brass vigil lamps mark safe landing places.
	var shrines: Array[Vector2] = [spawn, exit_pos]
	shrines.append_array(bells)
	for point in shrines:
		var feet := Vector2i(point) + Vector2i(0, 8)
		var width := 46 if point == spawn else 22
		for x in range(feet.x - width, feet.x + width):
			for y in range(feet.y, feet.y + 7):
				_paint(y * W + x, BRICK)
			_art.set_pixel(x, feet.y, _pal[7] if x % 9 != 0 else _pal[3])
		for d in [-1, 1]:
			var base := feet + Vector2i(d * (width - 4), 0)
			_pillar(base, d, _rand(19, 31) if point != spawn else _rand(46, 61))
	for p in nests:
		var spot := Vector2i(p)
		spot.x += _rand(-31, 31)
		while spot.y < H - 2 and _cells[spot.y * W + spot.x] == AIR:
			spot.y += 1
		if _cells[spot.y * W + spot.x] in [BRICK, WATER, LAVA, OIL, ACID]:
			continue
		if _rand(0, 3) == 0:
			_pillar(spot, 1 if _rand(0, 1) == 1 else -1, _rand(20, 46))
		else:
			_fungi(spot)
	for d in [-1, 1]:
		_fungi(Vector2i(672 + d * 55, 172))
		# Broken timber cribbing at the two descent mouths.
		var x: int = 672 + d * 81
		_art.fill_rect(Rect2i(x, 153, 4, 20), Color("58384a"))
		_art.fill_rect(Rect2i(x + 1, 153, 1, 20), Color("ad6b43"))
		_lamp(Vector2i(x + 1, 149))
		_banner(Vector2i(x + 1, 176), d)
	for point in caches:
		var feet := Vector2i(point) + Vector2i(0, 8)
		for dx in range(-13, 14):
			for dy in 4:
				_paint((feet.y + dy) * W + feet.x + dx, WOOD)
	# The first view always has a broad descent on both sides. Silhouettes,
	# climbing flowers and hanging ribbons frame the playable center.
	for direction in [-1, 1]:
		var x: int = 672 + direction * 213
		var foot := 120
		while _cells[foot * W + x] == AIR and foot < 212:
			foot += 1
		_thicket(Vector2i(x, foot), direction)


func _banner(p: Vector2i, d: int) -> void:
	var length := _rand(25, 40)
	for i in length:
		var x := p.x + int(sin(i * 0.14) * 2.5)
		var y := p.y + i
		var width := mini(7, length - i)
		_art.fill_rect(Rect2i(x - 3, y, width, 1), Color("843250"))
		if i % 7 < 2:
			_art.set_pixel(x, y, _pal[7])
		_art.set_pixel(x - d * 3, y, Color("cb5851"))


func _thicket(p: Vector2i, side: int) -> void:
	for i in 4:
		var x := p.x + _rand(-7, 7)
		var h := _rand(50, mini(133, p.y - 38))
		var rough := 0.0
		for j in h:
			rough = rough * 0.96 + _rng.randf_range(-0.7, 0.7)
			var y := p.y - j
			var radius := maxi(2, (h - j) >> 4)
			var xx := x + int(rough) + side * int(17 * sin(j * 0.034))
			_art.fill_rect(Rect2i(xx - radius, y, radius * 2, 1), _pal[1])
			_art.set_pixel(xx - radius * side, y, _pal[3])
			if j > 30 and _rand(0, 13) == 0:
				var lean := _rand(-11, 8)
				for k in range(1, 32):
					var tx := xx + int(lean * k / 8.0)
					var ty := y - k
					_art.fill_rect(Rect2i(tx, ty, 4, 2), _pal[1])
					if k > 14:
						var w := _rand(5, 17)
						_art.fill_rect(Rect2i(tx - w, ty - 4, w * 2, 6), _pal[4 if k > 19 else 3])
						_art.fill_rect(Rect2i(tx - w, ty - 4, w, 1), _pal[5])
						if _rand(0, 6) == 0:
							_vine(Vector2i(tx + w, ty), _rand(19, 46))
							_art.fill_rect(Rect2i(tx + w, ty - 2, 2, 2), _pal[7])


func _sprig(p: Vector2i) -> void:
	var h := _rand(2, 6)
	var lean := _rand(-1, 1)
	for j in range(1, h + 1):
		var x := p.x + ((lean * j) >> 2)
		var y := p.y - j
		if _cells[y * W + x] != AIR:
			return
		_art.set_pixel(x, y, _pal[_rand(4, 6)])
		if j == h and _rand(0, 20) == 0:
			_art.fill_rect(Rect2i(x - 1, y - 1, 2, 2), _pal[7])


func _vine(p: Vector2i, size: int) -> void:
	var x := p.x
	for j in size:
		x += _rand(-1, 1) if j % 4 == 0 else 0
		var y := p.y + j
		if _cells[y * W + x] != AIR:
			break
		_art.set_pixel(x, y, _pal[4])
		if _rand(0, 5) == 0:
			var side := -1 if _rand(0, 1) == 1 else 1
			_art.fill_rect(Rect2i(x + side, y, 2, 3), _pal[5])
			_art.set_pixel(x + side, y, _pal[6])
		if j == size - 1 and _rand(0, 5) == 0:
			_art.fill_rect(Rect2i(x, y, 2, 3), _pal[7])


func _fungi(p: Vector2i) -> void:
	for i in _rand(3, 5):
		var h := _rand(3, 12)
		var r := h >> 1
		var x := p.x + _rand(-9, 8)
		if _depth == 1 or _depth == 5 or _depth == 6:
			var length := h * 2
			for j in length:
				var u := x + ((i - 2) * j >> 3)
				var width := mini(r, length - j)
				_art.fill_rect(Rect2i(u, p.y - j, width, 1), _pal[4])
				_art.set_pixel(u, p.y - j, _pal[5 if j < h else 6])
				if j > length - 4:
					_art.set_pixel(u, p.y - j, _pal[7])
			continue
		_art.fill_rect(Rect2i(x, p.y - h, 2, h), _pal[3])
		_art.fill_rect(Rect2i(x - r, p.y - h, r * 2 + 2, 2), _pal[5])
		_art.fill_rect(Rect2i(x - r + 1, p.y - h - 1, r * 2, 2), _pal[6])
		_art.fill_rect(Rect2i(x - r + 2, p.y - h - 2, r * 2 - 2, 2), _pal[7])


func _pillar(base: Vector2i, side: int, h: int) -> void:
	var x := base.x
	for i in h:
		var y := base.y - 1 - i
		var r := 4 if i < 6 or i > h - 7 else 2
		_art.fill_rect(Rect2i(x - r - 1, y, r * 2 + 3, 1), _pal[0])
		if i % 7 != 0:
			_art.fill_rect(Rect2i(x - r, y, r * 2, 1), _pal[2])
			_art.set_pixel(x - side * r, y, _pal[4])
	_art.fill_rect(Rect2i(x - 5, base.y - h, 11, 2), _pal[5])
	for i in 5:
		_sprig(Vector2i(x + _rand(-4, 4), base.y - h))
	var y := base.y - h + 4
	for i in 13:
		_art.fill_rect(Rect2i(x - side * i, y, 1, maxi(2, 12 - i)), _pal[1] if i % 4 == 0 else _pal[2])
		_art.set_pixel(x - side * i, y, _pal[5])
	var chain := x - side * 11
	_art.fill_rect(Rect2i(chain, y + 2, 1, 6), _pal[3])
	_lamp(Vector2i(chain, y + 10))


func _lamp(p: Vector2i) -> void:
	_art.fill_rect(Rect2i(p.x - 3, p.y - 4, 7, 9), _pal[0])
	_art.fill_rect(Rect2i(p.x - 2, p.y - 3, 5, 7), Color("cf672f"))
	_art.fill_rect(Rect2i(p.x - 1, p.y - 2, 3, 5), Color("fff197"))
	_art.fill_rect(Rect2i(p.x - 2, p.y - 5, 5, 1), _pal[6])
	_lights.append(p)


func _draw() -> void:
	# The camera has a little extra headroom at the bottom for touch buttons.
	# Continue the bedrock below the playable world so the sky cannot show through.
	if not _pal.is_empty():
		draw_rect(Rect2(0,H,W,128), _pal[0])
	for p in _ripples:
		if absf(p.x - _focus.x) > 410 or absf(p.y - _focus.y) > 250:
			continue
		var id := _cells[p.y * W + p.x]
		if not (FLUIDS & (1 << id)):
			continue
		var hot := id == ACID or id == LAVA
		var shade := Color("ffb430") if id == LAVA else Color("bbff55")
		if hot:
			draw_texture_rect(GLOW, Rect2(Vector2(p) - Vector2(42, 26), Vector2(84, 52)), false, Color(shade, 0.26))
		for i in 5:
			var phase := fposmod(_clock * 0.9 + p.x + 0.2 * i, 1.0)
			var x := p.x + int(sin(_clock * 0.7 + i * 4) * 14)
			if _cells[p.y * W + x] == id:
				draw_rect(Rect2(x, p.y, 3, 1), Color(1, 1, 1, 0.63 * sin(phase * PI)))
				if hot:
					draw_rect(Rect2(x, p.y - int(phase * 12), 1, 1), Color(shade, 1.0 - phase))
	for p in _lights:
		if absf(p.x - _focus.x) > 410 or absf(p.y - _focus.y) > 250:
			continue
		if _art.get_pixelv(p).r < 0.9:
			continue
		var flicker := 0.92 + sin(_clock * 7.0 + p.x) * 0.08
		var glow := Vector2.ONE * int(40 * flicker)
		draw_texture_rect(GLOW, Rect2(Vector2(p) - glow, glow * 2), false, Color(1.0, 0.55, 0.09, 0.47))
		for i in 3:
			var t := fposmod(_clock * 0.57 + i * 0.33 + p.x, 1.0)
			var ember := Vector2(p) - Vector2(6 * sin(t * 5 + i), t * 25)
			draw_rect(Rect2(ember.floor(), Vector2.ONE), Color(1, 0.76, 0.3, 1 - t))


func _paint(i: int, id: int) -> void:
	_cells[i] = id
	var x := i % W
	@warning_ignore("integer_division")
	var y := i / W
	var salt := (x * 67 + y * 139) ^ (x * 15 + y * 23)
	var shade := ((salt * 2654435761) >> 20) & 7
	var c := Color.TRANSPARENT
	match id:
		ROCK: c = _pal[1 if shade < 6 else 2]
		MOSS: c = _pal[5]
		SAND: c = Color("dda864") if shade < 4 else Color("ab674d")
		WATER: c = Color("2d89b8b8") if shade < 7 else Color("45a5c9b8")
		OIL: c = Color("25183beb") if shade < 6 else Color("412c60eb")
		ACID: c = Color("7dc936cf") if shade < 5 else Color("a3de45d6")
		LAVA: c = Color("e95423") if shade < 5 else Color("ff8d24")
		FIRE: c = Color("fff790") if shade < 2 else Color("ff6d19da")
		STEAM: c = Color("bfdde44c")
		ICE: c = Color("94dce3d5") if shade < 6 else Color("b4efedd5")
		CHARGE: c = Color("ffff89") if shade < 3 else Color("52ebff")
		WOOD: c = Color("5e4036") if x % 4 != 0 else Color("9b6540")
		BRICK:
			c = _pal[2] if y % 4 == 0 or (x + ((y >> 2) & 1) * 6) % 13 == 0 else _pal[3]
	if id == WATER or id == OIL or id == ACID or id == LAVA:
		if i < W or _cells[i - W] == AIR:
			c = c.lightened(0.58)
	_art.set_pixel(x, y, c)


func _flush() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in _dirty.size():
		if _dirty[i] == 0:
			continue
		_dirty[i] = 0
		@warning_ignore("integer_division")
		var origin := Vector2i(i % SIDE, i / SIDE) * TILE
		var page := _art.get_region(Rect2i(origin.x, origin.y, TILE, TILE))
		if i >= _tiles.size():
			var sprite := Sprite2D.new()
			sprite.centered = false
			sprite.position = origin
			sprite.show_behind_parent = true
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.texture = ImageTexture.create_from_image(page)
			_tiles.append(sprite.texture)
			add_child(sprite)
		else:
			_tiles[i].update(page)


func material(p: Vector2) -> int:
	if p.x < 0 or p.y < 0 or p.x >= W or p.y >= H:
		return BEDROCK
	return _cells[int(p.y) * W + int(p.x)]


func solid(p: Vector2) -> bool:
	return (SOLIDS & (1 << material(p))) != 0


func clear_line(a: Vector2, b: Vector2) -> bool:
	var delta := b - a
	var n := maxi(1, ceili(maxf(absf(delta.x), absf(delta.y))))
	var d := delta / n
	var p := a
	for i in n + 1:
		if solid(p):
			return false
		p += d
	return true


func blast(p: Vector2, radius: float, element: String = "") -> void:
	var r := ceili(radius)
	var r2 := radius * radius
	for y in range(maxi(1, int(p.y) - r), mini(H - 1, int(p.y) + r + 1)):
		for x in range(maxi(6, int(p.x) - r), mini(W - 6, int(p.x) + r + 1)):
			var d2 := Vector2(x, y).distance_squared_to(p)
			if d2 > r2:
				continue
			var i := y * W + x
			var id := _cells[i]
			if id == BEDROCK:
				continue
			match element:
				"fire":
					if id == WATER or id == CHARGE:
						_put(i, STEAM)
					elif id == ICE:
						_put(i, WATER)
					elif BURNS & (1 << id) or (id == AIR and _rand(0, 4) == 0):
						_put(i, FIRE)
				"spark":
					if id == WATER:
						_put(i, CHARGE)
					elif id == OIL:
						_put(i, FIRE)
				"frost":
					if id == WATER or id == CHARGE:
						_put(i, ICE)
					elif id == LAVA:
						_put(i, ROCK)
					elif id == FIRE or id == STEAM:
						_put(i, AIR)
				"water":
					if id == LAVA:
						_put(i, ROCK)
					elif id == FIRE or (id == AIR and _rand(0, 2) != 0):
						_put(i, WATER)
				"acid", "oil":
					if id == AIR or (element == "acid" and id != LAVA and d2 <= r2 * 0.23):
						_put(i, ACID if element == "acid" else OIL)
				"dig", "":
					# Cut a clean tunnel with Burrow. Only explosives leave jagged edges.
					if not (FLUIDS & (1 << id)) and (element == "dig" or d2 < r2 * 0.8 or _rand(0, 4) > 0):
						_put(i, AIR)
					elif id == OIL and element == "":
						_put(i, FIRE)
			_wake(i)


func _wake(i: int) -> void:
	# Guard the map edge and schedule each active pixel only once.
	if i < W or i >= W * (H - 1) or _scheduled[i] != 0:
		return
	if MOBILE & (1 << _cells[i]):
		_queue.append(i)
		_scheduled[i] = 1


func _put(i: int, id: int) -> void:
	_paint(i, id)
	if _touched[i] == 0:
		_touched[i] = 1
		_modified.append(i)
	@warning_ignore("integer_division")
	_dirty[(i / (W * TILE)) * SIDE + (i % W) / TILE] = 1
	_wake(i)
	_wake(i - W)
	_wake(i - 1)
	_wake(i + 1)
	_wake(i + W)


func _exchange(i: int, j: int) -> void:
	var old := _cells[i]
	_put(i, _cells[j])
	_put(j, old)


func _gas(i: int, id: int, side: int) -> void:
	if id == FIRE:
		var j := i + (side * W if _rand(0, 1) > 0 else side)
		if BURNS & (1 << _cells[j]):
			_put(j, FIRE)
		elif _cells[j] == WATER or _cells[j] == CHARGE:
			_put(i, STEAM)
			return
		elif _cells[j] == ICE:
			_put(j, WATER)
	if _rand(0, 11 if id == FIRE else 22) == 0:
		_put(i, AIR)
		return
	var up := i - W
	if up < W:
		_put(i, AIR)
	elif _cells[up] == AIR:
		_exchange(i, up)
	elif _cells[up + side] == AIR:
		_exchange(i, up + side)
	elif _cells[i + side] == AIR:
		_exchange(i, i + side)
	else:
		_wake(i)


func _fall(i: int, id: int) -> void:
	if id == AIR or not (MOBILE & (1 << id)):
		return
	var side := -1 if _rng.randi() & 1 else 1
	if id == STEAM or id == FIRE:
		_gas(i, id, side)
		return
	if id == CHARGE:
		if _rand(0, 17) == 0:
			_put(i, WATER)
		else:
			_wake(i)
		return
	var down := i + W
	var below := _cells[down]
	if id == ACID:
		var victim := down if _rand(0, 2) != 0 else i + side
		if SOLIDS & (1 << _cells[victim]) and _cells[victim] != BEDROCK:
			_put(victim, AIR)
			_put(i, STEAM if _rand(0, 2) == 0 else ACID)
			return
	if id == LAVA:
		var near := i + (side * W if _rand(0, 1) == 1 else side)
		if _cells[near] == WATER or _cells[near] == CHARGE:
			_put(i, ROCK)
			_put(near, STEAM)
			return
		if BURNS & (1 << _cells[near]):
			_put(near, FIRE)
		if _rand(0, 2) != 0:
			_wake(i)
			return
	if id == WATER and below == LAVA:
		_put(down, ROCK)
		_put(i, STEAM)
		return
	if below == AIR:
		# Fast drops still check every intervening cell.
		for n in 2:
			if _cells[down + W] != AIR or id == LAVA:
				break
			down += W
		_exchange(i, down)
		return
	if below == STEAM or below == FIRE or (id == SAND and FLUIDS & (1 << below)) or (id == WATER and below == OIL):
		_exchange(i, down)
		return
	if _cells[down + side] == AIR:
		_exchange(i, down + side)
		return
	if _cells[down - side] == AIR:
		_exchange(i, down - side)
		return
	if id == SAND:
		return
	# A liquid under pressure spreads sideways, otherwise a flat surface sleeps.
	for direction in [side, -side]:
		var target := i
		for n in 4:
			if _cells[target + direction] != AIR:
				break
			target += direction
			if _cells[target + W] == AIR:
				break
		if target != i and (_cells[i - W] == id or _cells[target + W] == AIR):
			_exchange(i, target)
			return


func step(delta: float, focus: Vector2) -> void:
	_focus = focus
	_accum = minf(STEP * 2.0, _accum + delta)
	_clock += delta
	while _accum >= STEP:
		_accum -= STEP
		var stop := mini(_read + MAX_ACTIVE, _queue.size())
		while _read < stop:
			var i := _queue[_read]
			_read += 1
			_scheduled[i] = 0
			_fall(i, _cells[i])
		if _read == _queue.size():
			_queue.clear()
			_read = 0
		elif _read >= 8192:
			_queue = _queue.slice(_read)
			_read = 0
		_flush()
		queue_redraw()


func pack_state() -> Dictionary:
	# Only changed pixels need saving. Recreate the untouched art from the seed.
	var diff := PackedInt32Array()
	diff.resize(_modified.size())
	for k in _modified.size():
		var i := _modified[k]
		diff[k] = (i << 4) | _cells[i]
	return {"diff": diff, "active": _queue.slice(_read), "rng": _rng.state, "phase": _accum}


func restore_state(data: Dictionary) -> void:
	var diff: PackedInt32Array = data.diff
	for value in diff:
		var i := value >> 4
		_cells[i] = value & 15
		_modified.append(i)
		_touched[i] = 1
	for value in diff:
		_paint(value >> 4, value & 15)
	_queue = data.active
	for i in _queue:
		_scheduled[i] = 1
	_read = 0
	_rng.state = data.rng
	_accum = data.phase
	_dirty.fill(1)
	_flush()
