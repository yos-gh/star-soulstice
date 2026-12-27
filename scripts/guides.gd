extends RefCounted
## The attack guides of the overlay (see Game.warn), in the shared look (Ui).
## They say three things at a glance: who is about to attack, when, and where
## it will land.
##   who    SHOT (aimed bullets): a round sight, a dial of ticks going out.
##          MOVE (charges, big moves): four corners turning in, a dotted ring,
##          and a tag with the seconds left on a slanted fuse
##   when   everything warms from ice through amber to red as the wait runs
##          out, whatever fills is full when it happens, and it all blinks
##          white just before
##   where  the ground the attack will cover, at its true size: a corridor of
##          open arrowheads, a blast circle, a charge lane
## Nothing here can hit, and it must look so (yos: solid lines read as things
## with a body). So the guides are light thrown on the field, not objects:
## added to the picture (the HUD's `guides` layer), no dark casing, hairlines
## broken into dashes, fills that fade out inward, and marks that stand still
## while a glow runs over them, so nothing seems to fly. Only the tags, which
## are text, are drawn normally (tags()).
## Beams draw their own guide on the field (sight.gd), the same way.
## Not a global class: preload it (see marked_strikes.gd).

const LAST := 0.16  # seconds of white blinking before the attack
const TAG_GAP := Vector2(92, 26)  # tags closer than this to another are left out


## The colour of a guide when `f` of its wait has gone.
static func heat(f: float) -> Color:
	if f < 0.65:
		return Ui.ICE.lerp(Ui.AMBER, smoothstep(0.15, 0.6, f))
	return Ui.AMBER.lerp(Ui.RED, smoothstep(0.65, 0.92, f))


## What a warning shows now: {} if nothing, else t (seconds until it starts;
## below 0 it is running), f (0 to 1), c, at (world), sp (screen), off (its
## place on screen is really off it), real, rpx, td (`to` as a dictionary).
static func _read(ci: CanvasItem, g: Game, w: Dictionary) -> Dictionary:
	var nd = w["node"]
	if not is_instance_valid(nd):
		return {}
	var to = w["to"]
	var td: Dictionary = to if to is Dictionary else {}
	# (a "lane" is for the autopilot only, unless it is to be shown)
	if td.has("lane") and not td.get("show", false):
		return {}
	var vs := ci.get_viewport_rect().size
	var live: float = w["live"]
	var t := float(w["t"]) - live
	var f := clampf(1.0 - t / maxf(float(w["dur"]) - live, 0.01), 0.0, 1.0)
	var c := heat(f)
	if t >= 0.0 and t < LAST:
		c = Color(1, 1, 1, 1.0 if int(t * 40.0) % 2 == 0 else 0.45)
	var at: Vector3 = (nd as Enemy).hit_pos if nd is Enemy else (nd as Node3D).global_position
	var sp := g.camera.unproject_position(at)
	var rpx := g.camera.unproject_position(at + Vector3(float(w["r"]), 0, 0)).x - sp.x
	var real := sp
	# an attacker still off screen (from behind or a side): its sight waits on
	# that edge
	var off := not Rect2(Vector2.ZERO, vs).has_point(sp)
	if off:
		sp = Vector2(clampf(sp.x, 56.0, vs.x - 56.0), clampf(sp.y, 56.0, vs.y - 76.0))
	return {"t": t, "f": f, "c": c, "at": at, "sp": sp, "real": real, "off": off, "rpx": rpx, "td": td}


static func draw(ci: CanvasItem, g: Game) -> void:
	for w: Dictionary in g.warnings:
		var q := _read(ci, g, w)
		if q.is_empty():
			continue
		var to = w["to"]
		var td: Dictionary = q["td"]
		var f: float = q["f"]
		var c := _light(q["c"])
		var at: Vector3 = q["at"]
		var sp: Vector2 = q["sp"]
		var rpx: float = q["rpx"]
		if td.has("r"):
			_impact(ci, g, at, float(td["r"]), f, c)
		elif td.has("lane"):
			_lane(ci, g, td["lane"], float(td["hw"]), f, c)
		if q["off"]:
			# arrowheads coming in from where it is
			var into := (sp - (q["real"] as Vector2)).normalized()
			for k in 3:
				_arrow(ci, sp - into * (rpx + 14.0 + (2 - k) * 9.0), into, 8.0, Color(c, c.a * _run(g, k / 3.0, 0.9)), 1.6)
		var s := rpx * 1.2 + 8.0
		if w["kind"] == Game.Warn.SHOT:
			_shot(ci, sp, s, f, c)
			continue
		if to is String and to == "player" and g.player.alive:
			_flight(ci, g, PackedVector3Array([at, g.player.position]), s, rpx, f, c)
		elif to is Vector3:
			_flight(ci, g, PackedVector3Array([at, to]), s, rpx, f, c)
		elif to is PackedVector3Array:
			_flight(ci, g, to, 0.0, rpx, f, c)
		if not td.has("r"):
			_move(ci, g, sp, s, f, c)


## The tags of the big moves (text: not light, so not on the same layer),
## left out where they would lie under a boss's alert.
static func tags(ci: CanvasItem, g: Game) -> void:
	var vs := ci.get_viewport_rect().size
	var seen: Array[Vector2] = []
	for w: Dictionary in g.warnings:
		if w["kind"] == Game.Warn.SHOT:
			continue
		var q := _read(ci, g, w)
		if q.is_empty() or q["t"] <= 0.0:
			continue
		var sp: Vector2 = q["sp"]
		var near := false
		for o in seen:
			near = near or (absf(o.x - sp.x) < TAG_GAP.x and absf(o.y - sp.y) < TAG_GAP.y)
		if near:
			continue
		seen.append(sp)
		var td: Dictionary = q["td"]
		var s: float = q["rpx"] * 1.2 + 8.0
		var word := "CHARGE"
		if td.has("r"):
			word = "IMPACT"
			s = g.camera.unproject_position((q["at"] as Vector3) + Vector3(float(td["r"]) * 0.8, 0, 0)).x - (q["real"] as Vector2).x
		elif td.has("laser") or td.has("sector"):
			word = "BEAM"
		elif w["to"] == null:
			word = "ALERT"
		# a tag gives way to a boss's alert (its sight and its path stay)
		if not g.alert.covers(sp.y + s * 0.55, sp.y + s * 0.55 + 28.0):
			_tag(ci, vs, sp, s, word, q["t"], q["f"], q["c"])


## A colour as light: added to the picture it pales, so its grey is taken out
## first (the warm ones; ice is nearly all grey and stays).
static func _light(c: Color) -> Color:
	var m := minf(c.r, minf(c.g, c.b)) * c.s
	return Color(c.r - m, c.g - m, c.b - m, c.a)


## The glow running over a row of marks: how bright the one at `x` (0 to 1
## along the row) is now.
static func _run(g: Game, x: float, rate: float) -> float:
	var b := fposmod(g.time * rate - x, 1.0)
	return 0.2 + 0.8 * pow(1.0 - b, 3.0)


## A hairline of light with a faint glow round it.
static func _hair(ci: CanvasItem, pts: PackedVector2Array, c: Color, w := 1.2) -> void:
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, Color(c, c.a * 0.1), w + 4.0, true)
	ci.draw_polyline(pts, Color(c, c.a * 0.75), w, true)


## An open arrowhead, two hairlines: tip at `tip`, `half` wide either side.
static func _arrow(ci: CanvasItem, tip: Vector2, dir: Vector2, half: float, c: Color, w := 1.2) -> void:
	var n := Vector2(-dir.y, dir.x) * half
	var b := dir * half * 0.55
	_hair(ci, PackedVector2Array([tip - b + n, tip, tip - b - n]), c, w)


static func _arc(at: Vector2, r: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(3, int(absf(a1 - a0) * 6.0))
	for k in n + 1:
		pts.append(at + Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r)
	return pts


## Points of a circle lying on the plane.
static func _ring(g: Game, at: Vector3, r: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(2, int((a1 - a0) * 6.0))
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / n)
		pts.append(g.camera.unproject_position(at + Vector3(cos(a), 0, sin(a)) * r))
	return pts


## The same circle in `n` dashes, turned by `turn`.
static func _dashes(ci: CanvasItem, g: Game, at: Vector3, r: float, n: int, turn: float, c: Color, w := 1.2) -> void:
	for k in n:
		var a := turn + TAU * k / n
		_hair(ci, _ring(g, at, r, a, a + TAU / n * 0.5), c, w)


## A band of light on the plane between two circles, fading inward.
static func _glow(ci: CanvasItem, g: Game, at: Vector3, r0: float, r1: float, c: Color) -> void:
	var a := _ring(g, at, r0, 0.0, TAU)
	var b := _ring(g, at, r1, 0.0, TAU)
	var o := Color(c, 0.0)
	for k in a.size() - 1:
		ci.draw_polygon(PackedVector2Array([a[k], b[k], b[k + 1], a[k + 1]]), PackedColorArray([o, c, c, o]))


## Aimed bullets: a round sight. A dial of ticks going out one by one, four
## arrowheads closing in on the diagonals.
static func _shot(ci: CanvasItem, at: Vector2, s: float, f: float, c: Color) -> void:
	var e := 1.0 - pow(1.0 - f, 3.0)
	var r := s * lerpf(1.5, 1.0, e)
	var n := 28
	for k in n:
		var d := Vector2.from_angle(-PI * 0.5 + TAU * (k + 0.5) / n)
		var on := float(k) / n < 1.0 - f
		ci.draw_line(at + d * r, at + d * (r + (5.0 if on else 2.5)), Color(c, c.a * (0.85 if on else 0.25)), 1.3, true)
	var turn := lerpf(-1.2, 0.0, e)
	for k in 4:
		var d := Vector2.from_angle(turn + PI * 0.25 + k * PI * 0.5)
		_arrow(ci, at + d * (r + lerpf(20.0, 8.0, e)), -d, 5.0, c, 1.3)


## Big moves: four corners turning in onto the attacker, a dotted ring
## turning the other way.
static func _move(ci: CanvasItem, g: Game, at: Vector2, s: float, f: float, c: Color) -> void:
	var e := 1.0 - pow(1.0 - f, 3.0)
	var h := s * lerpf(1.9, 1.0, e)
	var ang := lerpf(PI / 4.0, 0.0, e)
	var l := maxf(7.0, h * 0.28)
	for k in 4:
		var o := Vector2(h if k % 2 == 0 else -h, h if k < 2 else -h)
		_hair(ci, PackedVector2Array([
			at + (o - Vector2(signf(o.x) * l, 0)).rotated(ang), at + o.rotated(ang),
			at + (o - Vector2(0, signf(o.y) * l)).rotated(ang)]), c, 1.4)
	var r := h * 1.5
	var n := 36
	for k in n:
		var d := Vector2.from_angle(TAU * k / n - g.time * 0.5)
		ci.draw_line(at + d * r, at + d * (r + 2.0), Color(c, c.a * 0.5), 1.3, true)


## The tag beside a big move: a leader line, what is coming, the seconds
## left, and a slanted fuse of eight cells.
static func _tag(ci: CanvasItem, vs: Vector2, at: Vector2, s: float, word: String, t: float, f: float, c: Color) -> void:
	var w := 86.0
	var side := 1.0 if at.x + s + w + 40.0 < vs.x else -1.0
	var p0 := at + Vector2(side * s * 1.05, s * 0.55)
	var p1 := p0 + Vector2(side * 9.0, 14.0)
	p1.y = minf(p1.y, vs.y - 70.0)
	var p2 := p1 + Vector2(side * w, 0)
	Ui.stroke(ci, PackedVector2Array([p0, p1, p2]), Color(c, c.a * 0.85), 1.0, 0.0)
	var x := minf(p1.x, p2.x) + 2.0
	Ui.text(ci, Vector2(x + 2.0, p1.y - 4.0), word, 8, c)
	Ui.text(ci, Vector2(x + w - 2.0, p1.y - 4.0), "%.1f" % maxf(t, 0.0), 8, c, HORIZONTAL_ALIGNMENT_RIGHT)
	var n := 8
	var cells := ceili((1.0 - f) * n)
	for k in n:
		var r := Rect2(x + k * 10.5, p1.y + 4.0, 8.0, 5.0)
		Ui.slab(ci, r.grow(1.0), Color(Ui.INK, 0.6))
		Ui.slab(ci, r, c if k < cells else Color(Ui.STEEL, 0.3))


## Where a charge will go (world points): a corridor of open arrowheads as
## wide as what is coming (`half` pixels at the attacker), standing still while
## a glow runs along them; the ones the wait has reached stay lit. Dots down
## both sides, and a dashed circle closing on the place it ends. `from` pixels
## are left clear at the attacker.
static func _flight(ci: CanvasItem, g: Game, path: PackedVector3Array, from: float, half: float, f: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for q in path:
		pts.append(g.camera.unproject_position(q))
	var total := 0.0
	for k in pts.size() - 1:
		total += pts[k].distance_to(pts[k + 1])
	if total < from + 14.0:
		return
	var front := lerpf(from, total, 1.0 - (1.0 - f) * (1.0 - f))
	var wide := clampf(half * 0.8, 9.0, 34.0)
	var gap := maxf(20.0, wide * 1.1)
	var n := maxi(1, int((total - from) / gap))
	for k in n:
		var x := from + (k + 0.5) * (total - from) / n
		var a := _part(pts, x - 2.0, x)
		if a.size() < 2:
			continue
		var tip := a[a.size() - 1]
		var dir := (tip - a[0]).normalized()
		var b := (0.65 if x < front else 0.3) + 0.35 * _run(g, (x - from) / 260.0, 1.3)
		_arrow(ci, tip, dir, wide, Color(c, c.a * b), 1.2)
		var side := Vector2(-dir.y, dir.x) * (wide + 5.0)
		for m: float in [-1.0, 1.0]:
			ci.draw_line(tip + side * m - dir * 1.5, tip + side * m + dir * 1.5, Color(c, c.a * b * 0.7), 1.4, true)
	var end := path[path.size() - 1]
	var r := 0.95
	_dashes(ci, g, end, r * lerpf(1.8, 1.0, f), 8, g.time * 0.6, Color(c, c.a * 0.8), 1.3)
	_glow(ci, g, end, 0.0, r, Color(c, c.a * 0.16 * f))


## The part of a polyline between two distances along it.
static func _part(pts: PackedVector2Array, a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := 0.0
	for k in pts.size() - 1:
		var l := pts[k].distance_to(pts[k + 1])
		if l > 0.001 and at + l > a and at < b:
			if out.is_empty():
				out.append(pts[k].lerp(pts[k + 1], clampf((a - at) / l, 0.0, 1.0)))
			out.append(pts[k].lerp(pts[k + 1], clampf((b - at) / l, 0.0, 1.0)))
		at += l
	return out


## Where something lands or sweeps round: the circle it will reach in dashes,
## a wave of light spreading out to it as the wait runs out, arrowheads
## closing in from outside.
static func _impact(ci: CanvasItem, g: Game, at: Vector3, r: float, f: float, c: Color) -> void:
	var fill := r * (1.0 - (1.0 - f) * (1.0 - f))
	_glow(ci, g, at, r * 0.7, r, Color(c, c.a * 0.09))
	if fill > 0.1:
		_glow(ci, g, at, fill * 0.6, fill, Color(c, c.a * 0.15))
		_hair(ci, _ring(g, at, fill, 0.0, TAU), Color(c, c.a * 0.35), 1.0)
	_dashes(ci, g, at, r, clampi(int(r * 10.0), 16, 48), g.time * 0.35 / maxf(r * 0.5, 1.0), c, 1.5)
	var mid := g.camera.unproject_position(at)
	var e := 1.0 - pow(1.0 - f, 2.0)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var tip := g.camera.unproject_position(at + Vector3(cos(a), 0, sin(a)) * (r + lerpf(2.2, 0.45, e)))
		_arrow(ci, tip, (mid - tip).normalized(), 7.0, c, 1.3)


## Something wide about to charge down a corridor (BEHEMOTH's dozer blade):
## the corridor on the plane from `lane[0]` to `lane[1]`, `hw` either side:
## dashed sides, open arrowheads right across it with a glow running down
## them, light along both sides as far as the wait has run, and a double
## dashed line where the charge stops.
static func _lane(ci: CanvasItem, g: Game, lane: PackedVector3Array, hw: float, f: float, c: Color) -> void:
	var a := lane[0]
	var h := lane[1] - a
	h.y = 0.0
	var l := h.length()
	if l < 0.1:
		return
	h /= l
	var n := Vector3(-h.z, 0, h.x)
	# z along the lane, x across it (-1 to 1)
	var pt := func(z: float, x: float) -> Vector2: return g.camera.unproject_position(a + h * clampf(z, 0.0, l) + n * hw * x)
	var front := l * (1.0 - (1.0 - f) * (1.0 - f))
	var o := Color(c, 0.0)
	for s: float in [-1.0, 1.0]:
		var edge := Color(c, c.a * 0.2)
		ci.draw_polygon(PackedVector2Array([pt.call(0.0, s), pt.call(front, s), pt.call(front, s * 0.45), pt.call(0.0, s * 0.45)]), PackedColorArray([edge, edge, o, o]))
		var k := 0.0
		while k < l:
			_hair(ci, PackedVector2Array([pt.call(k, s), pt.call(k + 0.55, s)]), Color(c, c.a * (0.95 if k < front else 0.5)), 1.4)
			k += 1.0
	var rise := hw * 0.35
	var rows := maxi(1, int(l / 2.2))
	for k in rows:
		var z := (k + 0.5) * l / rows
		var b := (0.5 if z < front else 0.15) + 0.5 * _run(g, z / 14.0, 1.2)
		for d: float in [0.0, 0.4]:
			_hair(ci, PackedVector2Array([pt.call(z - rise - d, -0.8), pt.call(z - d, 0.0), pt.call(z - rise - d, 0.8)]), Color(c, c.a * b * (1.0 if d == 0.0 else 0.5)), 1.4)
	for d: float in [0.0, 0.45]:
		for k in 12:
			var x := -1.0 + k / 6.0
			_hair(ci, PackedVector2Array([pt.call(l - d, x + 0.03), pt.call(l - d, x + 0.13)]), Color(c, c.a * (1.0 if d == 0.0 else 0.5)), 1.6)
