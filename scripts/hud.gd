extends Node2D

const DISPLAY := preload("res://assets/fonts/Almendra-Bold.ttf")
const BOLD := preload("res://assets/fonts/AtkinsonHyperlegible-Bold.ttf")
const BODY := preload("res://assets/fonts/AtkinsonHyperlegible-Regular.ttf")
const LIGHT := preload("res://assets/art/glow.png")
const INK := Color("0b0e20")
const NAVY := Color("171a30")
const EDGE := Color("686079")
const PAPER := Color("fff1cc")
const GOLD := Color("f4bc68")
const COPPER := Color("a66743")
const DIM := Color("bebaca")
const AQUA := Color("81e1cc")
const CORAL := Color("ff826e")
const SKY := Color("82c9f9")
const SHADE := Color("09091cea")
var game
var targets: Array = []
var chart_texture: ImageTexture
var w := 960.0
var h := 540.0
var cx := 480.0
var cy := 270.0
var pad := 24.0

func tap(point: Vector2) -> bool:
	for target in targets:
		if target.rect.has_point(point):
			game.action(target.action, target.index)
			return true
	return false

func _target(rect: Rect2, key: String, index := -1) -> void:
	targets.append({"rect":rect,"action":key,"index":index})

func _text(label: String, x: float, y: float, pt := 20, col := PAPER, font: Font = BODY,
		anchor := 0.5, limit := 0.0, shadow := false) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x
	if limit > 0 and width > limit:
		pt = maxi(11, floori(pt * limit / width))
		width = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x
	var pos := Vector2(x - width * anchor, y + (font.get_ascent(pt) - font.get_descent(pt)) * 0.5).round()
	if shadow:
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, pt, 5, INK)
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, pt, col)

func _box(rect: Rect2, fill: Color, edge: Color, cut := 5.0) -> void:
	var a := rect.position
	var b := rect.end
	var c := Vector2(cut,0)
	var d := Vector2(0,cut)
	var outline := PackedVector2Array([a+c, Vector2(b.x,a.y)-c, Vector2(b.x,a.y)+d, b-d, b-c,
		Vector2(a.x,b.y)+c, Vector2(a.x,b.y)-d, a+d, a+c])
	draw_colored_polygon(outline, fill)
	draw_polyline(outline, edge, 2)

func _star(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(i * PI / 4) * (r if i % 2 == 0 else r * 0.35))
	draw_colored_polygon(points, color)

func _line(a: float, b: float, y: float, color := EDGE) -> void:
	draw_line(Vector2(a, y), Vector2(b, y), color, 1)

func _ornament(x: float, y: float, length: float) -> void:
	_line(x-length,x-12,y,COPPER)
	_line(x+12,x+length,y,COPPER)
	_star(Vector2(x,y), 8, GOLD)
	for side in [-1,1]:
		_star(Vector2(x + side * length,y),3.5,GOLD)

func _button(key: String, label: String, x: float, y: float, width: float, primary := false,
		index := -1, disabled := false, height := 52.0) -> void:
	var rect := Rect2(x - width * 0.5, y - height * 0.5, width, height)
	var edge := (PAPER if primary else COPPER) if not disabled else EDGE
	var color := (GOLD if primary else Color("211e32")) if not disabled else NAVY
	_box(Rect2(rect.position + Vector2(0,4), rect.size), Color("080914"), Color("0b0918"), 7)
	_box(rect, color, edge, 7)
	if primary and not disabled:
		_line(rect.position.x + 7, rect.end.x - 7, rect.end.y - 3, COPPER)
		if width > 208:
			_star(Vector2(rect.position.x + 20,y),6,COPPER)
			_star(Vector2(rect.end.x - 20,y),6,COPPER)
	if not disabled:
		_target(rect.grow(3), key, index)
	var ink := DIM if disabled else (INK if primary else PAPER)
	_text(label, x, y - int(primary), 21 if primary else 19, ink, BOLD, 0.5, width - (62 if primary and width > 208 else 16))

func _sheet(title: String, width := 790.0, height := 494.0) -> void:
	draw_rect(Rect2(0,0,w,h), Color("06071cb0"))
	var area := Rect2(cx-width*0.5, cy-height*0.5, width, height)
	_box(area, Color("111326fc"), COPPER, 13)
	_box(area.grow(-6), Color.TRANSPARENT, Color("45334a"), 10)
	for x in [area.position.x + 9, area.end.x - 9]:
		for y in [area.position.y + 9, area.end.y - 9]:
			_star(Vector2(x,y),6,GOLD)
	_text(title, cx, area.position.y + 42, 39, PAPER, DISPLAY)

func _draw() -> void:
	if game == null:
		return
	w = game.size.x
	h = game.size.y
	cx = w * 0.5
	cy = h * 0.5
	pad = clampf((w - 960.0) * 0.23 + 20, 20, 70)
	targets.clear()
	var opening := clampf(game.page_time / 0.15, 0.0, 1.0)
	var modal: bool = game.screen not in ["run","title"]
	self_modulate.a = 1.0 - pow(1.0 - opening, 3.0) if modal else 1.0
	match game.screen:
		"title": _title()
		"run": _play()
		"craft": _craft()
		"cache": _loot()
		"blessing": _blessings()
		"upgrades": _mastery()
		"help": _help()
		"pause": _pause()
		"map": _map()
		"shop": _shop()
		"abandon":
			_sheet("End this descent?", 540, 262)
			_text("Keep your stars and leave both wands behind.", cx, cy - 18)
			_button("back","Stay",cx-112,cy+64,206,true)
			_button("end","Retire",cx+112,cy+64,206)
		"ending": _ending()
	if not game.repair_notice.is_empty():
		_text(game.repair_notice, cx, h-24, 18, CORAL, BOLD, 0.5, 0, true)
	if game.fade > 0:
		draw_rect(Rect2(0,0,w,h), Color(INK,game.fade * 1.75))

func _title() -> void:
	var x := 215 + (w - 960) * 0.29
	var t: float = game.clock
	var y := cy - 123 + 2 * sin(t * 1.4)
	draw_texture_rect(LIGHT,Rect2(x-217,y-146,434,315),false,Color("26305d55"))
	for i in 14:
		var dot := Vector2(x + 163 * sin(i*13.37),y - 9 + 69 * cos(i*8.35))
		_star(dot, 2.6 + 1.8 * sin(i*7.2+t*2), Color("ffdda989"))
	_ornament(x,y - 83, 88)
	_text("Witch",x+3,y+8,137,Color("441f3c"),DISPLAY)
	_text("Witch",x,y+4,137,Color("bd6b41"),DISPLAY)
	_text("Witch",x,y,137,PAPER,DISPLAY)
	_star(Vector2(x + 35,y-39), 8 + sin(t * 3) * 2,GOLD)
	_text("B E L L S    B E L O W",x,y+82,17,GOLD,BOLD)
	var cont: bool = not game.saved.is_empty()
	_button("begin","Continue" if cont else "Begin descent",x,cy+36,306,true,-1,false,60)
	if cont:
		_text("%s    ·    %s" % [game.REGIONS[game.saved.depth],game.elapsed(game.saved.age)],x,cy+93,18,AQUA)
	else:
		_text("Seven caverns beneath a sleeping town",x,cy+93,17,DIM)
	_button("upgrades","Mastery",x-80,cy+153,146)
	_button("help","Field guide",x+80,cy+153,146)
	_button("sound","Sound on" if game.profile.sound else "Sound off",w-pad-61,h-44,122,false,-1,false,46)
	if game.profile.runs > 0:
		_star(Vector2(x-56,cy+215),7,GOLD)
		_text("1 star" if game.profile.stars == 1 else "%d stars" % game.profile.stars,x+5,cy+215,19,GOLD,BOLD)
	else:
		_ornament(x,cy+215,46)

func _mastery() -> void:
	_sheet("Star mastery",720)
	var locked: bool = not game.saved.is_empty()
	_text("%d stars   ·   %d descents   ·   %d victories" % [game.profile.stars,game.profile.runs,game.profile.wins],cx,cy-158,20,GOLD,BOLD)
	for i in 4:
		var y := cy-100+i*68
		var rank: int = game.profile.ranks[i]
		_text(game.MASTERY[i][0],cx-300,y-12,23,PAPER,BOLD,0)
		_text(game.MASTERY[i][1],cx-300,y+12,17,DIM,BODY,0)
		for n in 5:
			_star(Vector2(cx - 31 + 27*n,y),10,GOLD if rank>n else EDGE)
		var price: int = game.cost(rank)
		_button("rank","%d stars" % price if rank < 5 else "Complete",cx+219,y,169,true,i,locked or game.profile.stars < price or rank >= 5,48)
	_text("Spend stars after this descent." if locked else "Every bell and every 12 kills earn a star. Upgrades last forever.",cx,cy+150,18,AQUA)
	_button("back","Back",cx,cy+201,194,false,-1,false,48)

func _help() -> void:
	_sheet("Field guide",844)
	var notes := [
		["Move & fly", "Drag on the left. Push up to fly. Land or swim to refill lift."],
		["Cast", "Hold on the right to target foes. Drag to aim through the world."],
		["Tunnel", "Swap to Molewood and aim into rock. Burrow costs no mana."],
		["Weave", "Tap Wands to swap runes. A modifier changes the next spell."],
		["Survive", "Use water on fire. Avoid live water, lava, acid and your own blasts."],
		["Ring", "Follow the gold star. Stay near each bell for three waves, then exit."],
		["Return", "Stars survive death. Spend them on permanent mastery at home."],
	]
	for i in notes.size():
		var y := cy - 147 + i * 43
		_text(notes[i][0],cx-374,y,19,GOLD,BOLD,0)
		_text(notes[i][1],cx-248,y,19,PAPER,BODY,0,625)
	if OS.has_feature("mobile"):
		_text("Tap the map to buy runes or heal with gold. Touch water or acid to fill an empty flask.",cx,cy+155,18,AQUA)
	else:
		_text("Keyboard    WASD fly    ·    Mouse cast    ·    F auto    ·    Q swap    ·    E weave    ·    R pour    ·    M map",cx,cy+155,16,DIM)
	_button("back","Back",cx,cy+202,189,true,-1,false,46)

func _pause() -> void:
	_sheet("Rest a while",625)
	_text("%s   ·   %s   ·   %d stars" % [game.REGIONS[game.depth],game.elapsed(game.age),game.shards],cx,cy-153,20,GOLD,BOLD)
	_button("run","Resume",cx,cy-86,425,true)
	_button("help","Field guide",cx-111,cy-17,203)
	_button("sound","Sound on" if game.profile.sound else "Sound off",cx+111,cy-17,203)
	_button("hints","Hints on" if game.profile.hints else "Hints off",cx-111,cy+51,203)
	_button("abandon","End descent",cx+111,cy+51,203)
	_button("home","Save & return home",cx,cy+121,425)
	_text("Seed %s    ·    Saves automatically" % game.run_seed,cx,cy+192,17,DIM)

func _ending() -> void:
	var won: bool = game.outcome == "victory"
	var retired: bool = game.outcome == "Retired"
	_sheet("The town wakes" if won else ("Home again" if retired else "The light goes out"),635,444)
	_text("The bells have broken the Moon Queen’s spell." if won else ("Your stars are safe." if retired else "Felled by " + game.outcome),cx,cy-115,23,GOLD,BOLD)
	_text("%s   ·   %s   ·   %d foes" % [game.REGIONS[game.depth],game.elapsed(game.age),game.kills],cx,cy-60,20,PAPER)
	_ornament(cx,cy-19,137)
	_text("+1 star" if game.shards == 1 else "+%d stars" % game.shards,cx,cy+28,39,AQUA,DISPLAY)
	_text("Spend your stars on permanent mastery.",cx,cy+76,19,DIM)
	_button("upgrades","Mastery",cx-124,cy+150,224,true)
	_button("back","Home",cx+124,cy+150,224)

func _meter(x: float, y: float, span: float, fill: float, col: Color, thick := 7.0) -> void:
	draw_rect(Rect2(x,y,span,thick),Color("3b334c"))
	if fill > 0:
		var width := span * clampf(fill,0.0,1.0)
		draw_rect(Rect2(x,y,width,thick),col)
		draw_rect(Rect2(x,y,width,1.5),Color(1,1,1,0.42))

func _play() -> void:
	var g = game
	var hero = g.witch
	var wand: Dictionary = g.fight.wands[g.fight.active]
	if g.damage_flash > 0:
		draw_rect(Rect2(0,0,w,h),Color(CORAL,g.damage_flash * 0.65))
	for part in g.particles:
		var pt: Vector2 = g.world.position + part.pos * 2 - Vector2(0,38 + (1-part.life)*36)
		_text(part.text,pt.x,pt.y,18,part.color,BOLD,0.5,0,true)
	# Health, mana and flight bars share one dark backing to stay legible over lava.
	_box(Rect2(pad,16,218,81),SHADE,Color("664557"))
	for i in 3:
		var percent: float = [float(g.hp)/g.max_hp, wand.mana/wand.max_mana, hero.lift][i]
		var col: Color = [CORAL,SKY,AQUA][i]
		var label: String = ["HP","Mana","Rest" if hero.exhausted else "Lift"][i]
		var value: String = [str(g.hp),str(floori(wand.mana)),str(roundi(hero.lift * 100))+"%"][i]
		_text(label,pad+13,34 + i*22,16,col,BOLD,0)
		_meter(pad+62,30+i*22,91,percent,col)
		_text(value,pad+204,34+i*22,16,PAPER,BOLD,1)
	var condition: String = "Burning!  Pour water" if hero.burning > 0 else ("Oiled" if hero.oily > 0 else ("Wet" if hero.soaked > 0 else ""))
	if condition != "":
		_text(condition,pad+8,116,18,CORAL if hero.burning > 0 else SKY,BOLD,0,0,true)
	# Pin the objective and map in the middle, out of the thumb regions.
	var goal_text := "%s  ·  %d / 3" % [g.REGIONS[g.depth],g.rung.size()]
	if g.rung.size() == 3:
		goal_text = "Find the gate"
	if g.ritual >= 0:
		goal_text = (g.CHIMES[g.chimes[g.ritual]] + " bell" if hero.pos.distance_to(g.goal()) <= g.REACH else "Return to bell") + "   %ds" % ceili(g.BELL_TIME-g.progress)
	if g.guardian and not g.fight.boss_dead:
		goal_text = g.fight.boss_name()
	var plaque := Rect2(cx-131,16,262,58)
	_box(plaque,SHADE,COPPER,8)
	_target(plaque.grow(3),"map")
	_text(goal_text,cx,35,19,GOLD,BOLD)
	if g.guardian and not g.fight.boss_dead:
		_meter(cx-105,54,210,g.fight.boss_hp(),CORAL)
	elif g.ritual >= 0:
		_meter(cx-105,54,210,g.progress/g.BELL_TIME,GOLD)
	else:
		_text("Bells    ·    Tap for map" if g.rung.size() < 3 else "Tap for map",cx,57,15,DIM)
	_button("craft","Wands",w-pad-146,44,115)
	_button("pause","II",w-pad-36,44,67)
	if g.gold > 0 or g.shards > 0:
		_text("%d gold    ·    %d stars" % [g.gold,g.shards],w-pad-5,94,17,GOLD,BOLD,1,188,true)
	var here: Vector2 = g.world.position + hero.pos * 2
	var to: Vector2 = g.goal() * 2 + g.world.position - here
	if to.length() > 109 and (g.ritual < 0 or to.length() > g.REACH * 2) and not (g.guardian and not g.fight.boss_dead):
		var angle: float = to.angle()
		var spot: Vector2 = here + to.normalized() * (82 + sin(g.age * 3) * 3)
		var side := Vector2.from_angle(angle + PI / 2)
		draw_circle(spot,13,Color("100e21bc"))
		_star(spot,8,GOLD)
		var tip := spot + Vector2.from_angle(angle) * 21
		draw_colored_polygon(PackedVector2Array([tip,spot+to.normalized()*12+side*5,spot+to.normalized()*12-side*5]),GOLD)
	if g.message_time > 0:
		_text(g.message,cx,107,23,PAPER,BOLD,0.5,452,true)
	elif g.profile.hints and g.depth == 0 and g.ritual < 0 and g.age < 28:
		var tip: String = ["Follow the star to a bell", "Hold right to auto-cast. Drag to aim.", "Swap to Molewood to dig.", "Touch a chest to find spells.", "Tap Wands to weave your starting runes."][mini(4,int(g.age / 5.6))]
		_text(tip,cx,107,19,PAPER,BOLD,0.5,428,true)
	for side in 2:
		var active: bool = g.controls.sticks[side] != -1
		var base: Vector2 = g.controls.anchors[side] if active else Vector2(116+pad if side == 0 else w-116-pad, h-116)
		var col: Color = AQUA if side == 0 else GOLD
		var alpha := 0.68 if active else 0.32
		draw_circle(base,53,Color(INK,0.25))
		draw_arc(base,53,0,TAU,48,Color(col,alpha),2)
		for i in 4:
			_star(base+Vector2.from_angle(i*PI*0.5)*53,4,Color(col,alpha+0.14))
		draw_circle(base + g.controls.axes[side]*43,22,Color(col,0.36 if active else 0.13))
		if not active and g.profile.hints and g.age < 45:
			_text("Move" if side == 0 else "Cast",base.x,base.y,20,PAPER,BOLD,0.5,0,true)
			_text("Up to fly" if side == 0 else "Drag to aim",base.x,base.y+74,17,PAPER,BOLD,0.5,0,true)
	var foot := h - 51
	_box(Rect2(cx-170,foot-30,209,60),SHADE,COPPER)
	_text(wand.name,cx-65,foot-10,19,PAPER,BOLD,0.5,149)
	_text("Swap wand",cx-65,foot+12,16,GOLD,BOLD)
	var rune: String = wand.slots[wand.cursor]
	if rune != "":
		_star(Vector2(cx-151,foot),7,_rune_color(rune))
		_star(Vector2(cx+20,foot),7,_rune_color(rune))
	_target(Rect2(cx-170,foot-32,209,66),"swap")
	_button("pour","%s  %d" % [hero.bottle.capitalize(),hero.doses],cx+111,foot,116,false,-1,false,56)

func _rune_name(id: String) -> String:
	if id == "":
		return "Empty"
	return game.fight.RUNES[id].name

func _rune_color(id: String) -> Color:
	return game.fight.RUNES[id].color if id != "" else EDGE

func _rune(id: String, index: int, x: float, y: float) -> void:
	var is_mod: bool = id != "" and game.fight.RUNES[id].mod
	var selected: bool = index == game.selected
	var col := _rune_color(id)
	var rect := Rect2(x-41,y-28,82,56)
	_box(rect,Color("3b3545") if selected else NAVY,PAPER if selected else (col if id != "" else Color("48465c")))
	_target(rect.grow(2),"slot",index)
	if id == "":
		draw_circle(Vector2(x,y),5,EDGE,false,1.5)
	else:
		if is_mod:
			_star(Vector2(x-10,y-10),7,col)
		else:
			draw_circle(Vector2(x-10,y-10),5,col)
		_text(str(game.fight.RUNES[id].cost),x+9,y-10,15,DIM,BOLD)
		_text(_rune_name(id),x,y+11,16,col,BOLD,0.5,76)

func _stats(wand: Dictionary) -> String:
	return "%.2fs cast   ·   %.2fs rest   ·   %d mana   ·   +%d/s" % [wand.delay,wand.recharge,wand.max_mana,roundi(wand.regen * game.fight.efficiency)]

func _craft() -> void:
	_sheet("Wand weaving",874,508)
	var g = game
	for i in 2:
		var y := cy - 136 + i * 72
		var wand: Dictionary = g.fight.wands[i]
		_text(wand.name + ("  •" if i == g.fight.active else ""),cx-400,y-12,21,GOLD if i == g.fight.active else PAPER,BOLD,0)
		_text(_stats(wand),cx-400,y+12,16,DIM,BODY,0,326)
		for n in wand.slots.size():
			_rune(wand.slots[n], i*5+n,cx-8+91*n,y)
	_line(cx-400,cx+400,cy-20)
	_text("Satchel",cx-400,cy+12,23,PAPER,BOLD,0)
	_text("Free Burrow",cx-400,cy+48,17,GOLD,BOLD,0)
	_text("Tap it, then an empty wand slot.",cx-400,cy+73,16,DIM,BODY,0)
	_rune("dig",20,cx-113,cy+50)
	for i in 10:
		_rune(g.bag[i],10+i,cx-8+91*(i%5),cy+22+67*floori(i/5.0))
	_line(cx-400,cx+400,cy+135)
	var line1 := "Tap two slots to swap. Wands cast from left to right."
	var line2 := "Stars modify the next spell, wrapping at the end. Numbers show mana cost."
	if g.selected >= 0:
		var id: String = g.slot_at(g.selected)
		line1 = "Empty slot" if id == "" else _rune_name(id) + ("   ·   Modifier" if g.fight.RUNES[id].mod else "   ·   Spell")
		line2 = "Tap a rune to move it here." if id == "" else str(g.fight.RUNES[id].desc)
		if g.selected >= 10 and g.selected < 20 and id != "":
			_button("drop","Discard",cx+141,cy+188,117)
	_text(line1,cx-400,cy+169,19,GOLD,BOLD,0,550)
	_text(line2,cx-400,cy+201,17,PAPER,BODY,0,582 if g.selected < 10 else 465)
	_button("back","Done",cx+312,cy+188,160,true)

func _loot() -> void:
	_sheet("A hidden cache",805)
	var offer: Dictionary = game.offer
	var wand: Dictionary = offer.wand
	var id: String = offer.rune
	_text("Choose one reward",cx,cy-161,19,DIM)
	_text(wand.name,cx,cy-113,29,GOLD,DISPLAY)
	_text(_stats(wand),cx,cy-79,19,PAPER)
	var spells := PackedStringArray()
	for slot in wand.slots:
		spells.append(_rune_name(slot))
	_text("    ›    ".join(spells),cx,cy-47,19,AQUA,BOLD)
	for i in 2:
		_button("replace","Replace " + game.fight.wands[i].name,cx-179+358*i,cy+10,336,false,i)
	_line(cx-344,cx+344,cy+62)
	_text(_rune_name(id),cx,cy+92,22,_rune_color(id),BOLD)
	_text(game.fight.RUNES[id].desc,cx,cy+124,19,PAPER)
	_button("rune","Take rune" if game.bag.has("") else "Satchel full",cx-179,cy+185,332,true,-1,not game.bag.has(""))
	_button("salvage","Salvage   +5 gold   +12 HP",cx+179,cy+185,332)

func _blessings() -> void:
	_sheet("The quiet between",800)
	_text("Take a gift for this run. The next cavern restores 40 health.",cx,cy-146,20,PAPER)
	for n in 3:
		var i: int = game.choices[n]
		var x := cx-240+240*n
		var rect := Rect2(x-110,cy-94,220,208)
		_box(rect,NAVY,COPPER,9)
		_star(Vector2(x,cy-39),26+2*sin(game.clock*3+n),[CORAL,GOLD,SKY,AQUA,AQUA,GOLD][i])
		_text(game.GIFTS[i][0],x,cy+19,28,PAPER,DISPLAY,0.5,206)
		_text(game.GIFTS[i][1],x,cy+65,18,GOLD,BOLD,0.5,204)
		_target(rect,"gift",i)
	_text("Descending to " + game.REGIONS[game.depth+1],cx,cy+166,22,AQUA,BOLD)
	_ornament(cx,cy+207,96)

func chart() -> void:
	var terrain = game.terrain
	var sample := Image.create_empty(168,168,false,Image.FORMAT_RGB8)
	for y in 168:
		for x in 168:
			var p := Vector2(x*8+4,y*8+4)
			var tile := Vector2i(p/48)
			var visited: bool = game.seen.has(tile)
			var fill := Color("34304b") if terrain.solid(p) else Color("111326")
			if visited:
				fill = Color("776269") if terrain.solid(p) else Color("23515c")
			sample.set_pixel(x,y,fill)
	chart_texture = ImageTexture.create_from_image(sample)

func _map() -> void:
	_sheet("Cavern map",819,502)
	var corner := Vector2(cx-370,cy-161)
	draw_texture_rect(chart_texture,Rect2(corner,Vector2(363,363)),false)
	var ratio: float = 363 / game.terrain.world_size.x
	for i in game.terrain.bells.size():
		_star(corner+game.terrain.bells[i]*ratio,10,AQUA if i in game.rung else GOLD)
	for i in game.terrain.caches.size():
		if i not in game.opened:
			draw_rect(Rect2(corner+game.terrain.caches[i]*ratio-Vector2(3,3),Vector2(6,6)),SKY)
	draw_arc(corner+game.terrain.exit_pos*ratio,9,0,TAU,24,CORAL,3)
	var p: Vector2 = corner+game.witch.pos*ratio
	draw_circle(p,6,PAPER)
	draw_arc(p,11+2*sin(game.clock*4),0,TAU,24,PAPER,2)
	var x := cx+193
	_text("%d. %s" % [game.depth+1,game.REGIONS[game.depth]],x,cy-147,28,GOLD,DISPLAY)
	_text("Bells  %d / 3    ·    %s" % [game.rung.size(),game.elapsed(game.age)],x,cy-106,18,PAPER)
	for i in 4:
		var col: Color = [GOLD, AQUA, SKY, CORAL][i]
		var pos := Vector2(x-137+151*(i%2), cy-62+34*floori(i/2.0))
		if i < 2:
			_star(pos,8,col)
		elif i == 2:
			draw_rect(Rect2(pos-Vector2(4,4),Vector2(8,8)),col)
		else:
			draw_arc(pos,7,0,TAU,22,col,2)
		_text(["Bell","Awake","Cache","Gate"][i],pos.x+17,pos.y,18,col,BOLD,0)
	_text("%d gold    ·    %d stars" % [game.gold,game.shards],x,cy+14,20,PAPER,BOLD)
	_button("buy","Heal 25 HP   ·   %d gold" % game.shop_cost,x,cy+60,289,false,-1,game.gold<game.shop_cost or game.hp>=game.max_hp,45)
	_button("shop","Rune shop",x,cy+118,289,false,-1,false,45)
	_button("back","Return",x,cy+179,289,true,-1,false,48)


func _shop() -> void:
	_sheet("The travelling shop",804)
	_text("%d gold   ·   %d empty slots   ·   Stock changes each cavern" % [game.gold, game.bag.count("")],cx,cy-153,19,GOLD,BOLD)
	for i in 3:
		var y := cy-85+85*i
		var id: String = game.stock[i]
		_star(Vector2(cx-341,y),11,_rune_color(id))
		_text(_rune_name(id) if id != "" else "Sold",cx-312,y-14,22,_rune_color(id),BOLD,0)
		if id != "":
			_text(game.fight.RUNES[id].desc,cx-312,y+14,18,PAPER,BODY,0,480)
			_button("purchase","Buy   ·   16 gold",cx+264,y,168,false,i,game.gold<16 or not game.bag.has(""))
	_line(cx-355,cx+355,cy+139)
	_button("back","Back to map",cx-129,cy+188,224)
	_button("craft","Weave runes",cx+129,cy+188,224,true)
