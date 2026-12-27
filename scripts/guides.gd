extends RefCounted
## The attack guides of the overlay (see Game.warn), in the shared look (Ui):
## drawn by the HUD from inside its _draw(). They say three things at a
## glance: who is about to attack, when, and where it will land.
##   who    SHOT (aimed bullets): a round sight, chevrons closing on it.
##          MOVE (charges, big moves): square brackets with a second pair
##          turning in, a slanted fuse and a tag with the seconds left
##   when   everything warms from ice through amber to red as the wait runs
##          out, whatever fills is full when it happens, and it all blinks
##          white just before
##   where  the ground the attack will cover, at its true size: a flight line
##          filling toward its target, a blast circle, a charge lane
## Beams draw their own guide on the field (sight.gd).
## Not a global class: preload it (see marked_strikes.gd).

const LAST := 0.16  # seconds of white blinking before the attack
const TAG_GAP := Vector2(92, 26)  # tags closer than this to another are left out


## The colour of a guide when `f` of its wait has gone.
static func heat(f: float) -> Color:
	if f < 0.65:
		return Ui.ICE.lerp(Ui.AMBER, smoothstep(0.15, 0.6, f))
	return Ui.AMBER.lerp(Ui.RED, smoothstep(0.65, 0.92, f))


static func draw(ci: CanvasItem, g: Game) -> void:
	var vs := ci.get_viewport_rect().size
	var tags: Array[Vector2] = []
	for w: Dictionary in g.warnings:
		var nd = w["node"]
		if not is_instance_valid(nd):
			continue
		var to = w["to"]
		var td: Dictionary = to if to is Dictionary else {}
		# (a "lane" is for the autopilot only, unless it is to be shown)
		if td.has("lane") and not td.get("show", false):
			continue
		var live: float = w["live"]
		var t := float(w["t"]) - live  # until it starts; below 0 it is running
		var f := clampf(1.0 - t / maxf(float(w["dur"]) - live, 0.01), 0.0, 1.0)
		var c := heat(f)
		if t >= 0.0 and t < LAST:
			c = Color(1, 1, 1, 1.0 if int(t * 40.0) % 2 == 0 else 0.45)
		var at: Vector3 = (nd as Enemy).hit_pos if nd is Enemy else (nd as Node3D).global_position
		var sp := g.camera.unproject_position(at)
		var rpx := g.camera.unproject_position(at + Vector3(float(w["r"]), 0, 0)).x - sp.x
		# where it will land, under the sight
		if td.has("r"):
			_impact(ci, g, at, float(td["r"]), f, c)
		elif td.has("lane"):
			_lane(ci, g, td["lane"], float(td["hw"]), f, c)
		# an attacker still off screen (from behind or a side): its sight
		# waits on that edge, with chevrons coming in from there
		var off := not Rect2(Vector2.ZERO, vs).has_point(sp)
		if off:
			var real := sp
			sp = Vector2(clampf(sp.x, 56.0, vs.x - 56.0), clampf(sp.y, 56.0, vs.y - 76.0))
			var into := (sp - real).normalized()
			for k in 3:
				var a := 0.25 + 0.75 * fposmod(k / 3.0 - g.time * 2.5, 1.0)
				Ui.chevron(ci, sp - into * (rpx + 14.0 + k * 9.0), into, 7.0, Color(c, c.a * a))
		var s := rpx * 1.2 + 8.0
		if w["kind"] == Game.Warn.SHOT:
			_shot(ci, g, sp, s, f, c)
			continue
		if to is String and to == "player" and g.player.alive:
			_flight(ci, g, _screen(g, PackedVector3Array([at, g.player.position])), s, f, c)
		elif to is Vector3:
			_flight(ci, g, _screen(g, PackedVector3Array([at, to])), s, f, c)
		elif to is PackedVector3Array:
			_flight(ci, g, _screen(g, to), 0.0, f, c)
		if td.has("r"):
			# (the circle is the sight: only the tag beside it)
			s = g.camera.unproject_position(at + Vector3(float(td["r"]) * 0.8, 0, 0)).x - sp.x
		else:
			_move(ci, g, sp, s, f, c)
		var near := false
		for q in tags:
			near = near or (absf(q.x - sp.x) < TAG_GAP.x and absf(q.y - sp.y) < TAG_GAP.y)
		if not near and t > 0.0:
			tags.append(sp)
			var word := "CHARGE"
			if td.has("r"):
				word = "IMPACT"
			elif td.has("laser") or td.has("sector"):
				word = "BEAM"
			elif to == null:
				word = "ALERT"
			_tag(ci, vs, sp, s, word, t, f, c)


static func _screen(g: Game, path: PackedVector3Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for q in path:
		pts.append(g.camera.unproject_position(q))
	return pts


static func _arc(at: Vector2, r: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(3, int(absf(a1 - a0) * 6.0))
	for k in n + 1:
		pts.append(at + Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r)
	return pts


## Aimed bullets: a round sight. A dial running out, four chevrons closing in
## on the diagonals, fine ticks once it has settled.
static func _shot(ci: CanvasItem, g: Game, at: Vector2, s: float, f: float, c: Color) -> void:
	var e := 1.0 - pow(1.0 - f, 3.0)
	var r := s * lerpf(1.5, 1.0, e)
	var turn := lerpf(-1.2, 0.0, e)
	# the dial: what is left of the wait, over a dim full ring in four parts
	for k in 4:
		var a := turn + k * PI * 0.5 + PI * 0.25
		ci.draw_polyline(_arc(at, r, a - 0.6, a + 0.6), Color(c, c.a * 0.35), 1.0, true)
	if f < 0.98:
		Ui.stroke(ci, _arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - f)), c, 1.6)
	for k in 4:
		var d := Vector2.from_angle(turn + PI * 0.25 + k * PI * 0.5)
		Ui.chevron(ci, at + d * (r + lerpf(16.0, 2.0, e)), -d, 5.0, c)
	if f > 0.5:
		for k in 4:
			var d := Vector2.from_angle(k * PI * 0.5)
			ci.draw_line(at + d * (r - 5.0), at + d * (r - 5.0 - 6.0 * (f - 0.5) * 2.0), c, 1.5, true)


## Big moves: brackets spinning in onto the attacker, an outer broken ring
## turning the other way.
static func _move(ci: CanvasItem, g: Game, at: Vector2, s: float, f: float, c: Color) -> void:
	var e := 1.0 - pow(1.0 - f, 3.0)
	var h := s * lerpf(1.9, 1.0, e)
	Ui.brackets(ci, at, Vector2(h, h), maxf(9.0, h * 0.42), c, 2.0, lerpf(PI / 4.0, 0.0, e))
	var r := h * 1.46
	for k in 3:
		var a := -g.time * 1.1 + TAU * k / 3.0
		ci.draw_polyline(_arc(at, r, a, a + 0.75), Color(c, c.a * 0.55), 1.2, true)
		ci.draw_polyline(_arc(at, r + 4.0, a, a + 0.22), Color(c, c.a * 0.8), 2.5, true)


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


## A flight line (screen points): a fine rail the whole way, a bright one
## filling it toward the target, chevrons running along it, a mark where it
## ends. `from` pixels are left clear at the attacker.
static func _flight(ci: CanvasItem, g: Game, pts: PackedVector2Array, from: float, f: float, c: Color) -> void:
	var total := 0.0
	for k in pts.size() - 1:
		total += pts[k].distance_to(pts[k + 1])
	if total < from + 14.0:
		return
	Ui.stroke(ci, _part(pts, from, total), Color(c, c.a * 0.4), 1.0, 0.0)
	var front := lerpf(from, total, 1.0 - (1.0 - f) * (1.0 - f))
	Ui.stroke(ci, _part(pts, from, front), c, 2.0)
	var gap := 30.0
	var k := from + 8.0 + fmod(g.time * 130.0, gap)
	while k < total - 4.0:
		var a := _part(pts, k - 2.0, k)
		if a.size() >= 2:
			var tip := a[a.size() - 1]
			var dir := (tip - a[0]).normalized()
			var fade := clampf(minf(k - from, total - k) / 24.0, 0.0, 1.0)
			Ui.chevron(ci, tip, dir, 6.5, Color(Ui.INK, 0.5 * fade * c.a), 0.7)
			Ui.chevron(ci, tip, dir, 5.5, Color(c, c.a * fade * (1.0 if k < front else 0.55)), 0.5)
		k += gap
	# where it ends: a diamond turning, ticks outside it
	var end := pts[pts.size() - 1]
	var r := lerpf(17.0, 9.0, f)
	var box := PackedVector2Array()
	for i in 5:
		box.append(end + Vector2.from_angle(g.time * 1.6 + i * PI * 0.5) * r)
	Ui.stroke(ci, box, c, 1.5)
	for i in 4:
		var d := Vector2.from_angle(i * PI * 0.5)
		ci.draw_line(end + d * (r + 4.0), end + d * (r + 9.0), c, 1.5, true)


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


## Where something lands or sweeps round: the circle it will reach, a disc
## filling out to it, slanted hatching through it, chevrons closing in from
## outside and a broken ring turning round it.
static func _impact(ci: CanvasItem, g: Game, at: Vector3, r: float, f: float, c: Color) -> void:
	var pt := func(p: Vector3) -> Vector2: return g.camera.unproject_position(at + p)
	var ring := func(rr: float, a0: float, a1: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var n := maxi(4, int((a1 - a0) * 6.0))
		for k in n + 1:
			var a := lerpf(a0, a1, float(k) / n)
			pts.append(pt.call(Vector3(cos(a), 0, sin(a)) * rr))
		return pts
	var disc: PackedVector2Array = ring.call(r, 0.0, TAU)
	disc.remove_at(disc.size() - 1)
	ci.draw_colored_polygon(disc, Color(c, c.a * 0.08))
	var fill := r * (1.0 - (1.0 - f) * (1.0 - f))
	if fill > 0.1:
		var core: PackedVector2Array = ring.call(fill, 0.0, TAU)
		core.remove_at(core.size() - 1)
		ci.draw_colored_polygon(core, Color(c, c.a * 0.16))
		core.append(core[0])
		ci.draw_polyline(core, Color(c, c.a * 0.7), 1.2, true)
	# the hatching: chords along the overlay's slant, drifting across
	var along := Vector3(Ui.LEAN, 0, -1).normalized()
	var across := Vector3(-along.z, 0, along.x)
	var gap := maxf(0.55, r / 5.0)
	var o := -r + fmod(g.time * 0.9, gap)
	while o < r:
		var h := sqrt(maxf(r * r - o * o, 0.0))
		ci.draw_line(pt.call(across * o - along * h), pt.call(across * o + along * h), Color(c, c.a * 0.2), 1.5, true)
		o += gap
	Ui.stroke(ci, ring.call(r, 0.0, TAU), c, 1.8)
	for k in 3:
		var a := g.time * 1.4 + TAU * k / 3.0
		ci.draw_polyline(ring.call(r + 0.28, a, a + 0.8), Color(c, c.a * 0.8), 2.5, true)
	var e := 1.0 - pow(1.0 - f, 2.0)
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		var tip: Vector2 = pt.call(d * (r + lerpf(2.2, 0.45, e)))
		Ui.chevron(ci, tip, ((pt.call(Vector3.ZERO) as Vector2) - tip).normalized(), 6.0, c)


## Something wide about to charge down a corridor (BEHEMOTH's dozer blade):
## the corridor on the plane from `lane[0]` to `lane[1]`, `hw` either side:
## rails, V bands streaming down it, bright as far as the wait has run, and
## a heavy line with cut corners across where the charge stops.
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
	ci.draw_colored_polygon(PackedVector2Array([pt.call(0.0, -1.0), pt.call(0.0, 1.0), pt.call(l, 1.0), pt.call(l, -1.0)]), Color(c, c.a * 0.06))
	if front > 0.1:
		ci.draw_colored_polygon(PackedVector2Array([pt.call(0.0, -1.0), pt.call(0.0, 1.0), pt.call(front, 1.0), pt.call(front, -1.0)]), Color(c, c.a * 0.1))
	# V bands, their arms on the overlay's slant
	var rise := hw * Ui.LEAN
	var gap := 2.6
	var band := 0.9
	var z := fmod(g.time * 9.0, gap)
	while z + rise + band < l:
		var fade := clampf(minf(z, l - z - rise - band) / 1.5, 0.0, 1.0) * (0.5 if z + rise < front else 0.2)
		if fade > 0.01:
			for s: float in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([
					pt.call(z, 0.9 * s), pt.call(z + rise, 0.0), pt.call(z + rise + band, 0.0), pt.call(z + band, 0.9 * s)]), Color(c, c.a * fade))
		z += gap
	for s: float in [-1.0, 1.0]:
		Ui.stroke(ci, PackedVector2Array([pt.call(0.0, s), pt.call(l, s)]), Color(c, c.a * 0.9), 2.0)
		# range ticks down the rails
		var k := 1.5
		while k < l - 1.0:
			ci.draw_line(pt.call(k, s), pt.call(k, s * 0.93), Color(c, c.a * 0.8), 1.5, true)
			k += 1.5
	if front > 0.1 and front < l - 0.1:
		Ui.stroke(ci, PackedVector2Array([pt.call(front, -1.0), pt.call(front, 1.0)]), c, 1.5)
	Ui.stroke(ci, PackedVector2Array([
		pt.call(l - 1.4, -1.0), pt.call(l - 0.5, -1.0), pt.call(l, -0.86),
		pt.call(l, 0.86), pt.call(l - 0.5, 1.0), pt.call(l - 1.4, 1.0)]), c, 3.5)
