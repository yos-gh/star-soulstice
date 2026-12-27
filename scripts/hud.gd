class_name Hud
extends Control
## Screen overlay: attack guides, messages, pause and results. The gauges
## are HudGauges, the title is TitleScreen (both drawn underneath this); the
## typeface, colours and parts are Ui.

const CYAN := Ui.CYAN
const GOLD := Ui.GOLD

var game: Game
var font: Font
var gauges: HudGauges
var title: TitleScreen
var msg_age := 0.0  # since the message on screen came up
var msg_seen := 0.0  # game.msg_t and game.time when last drawn
var msg_clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = Ui.font()
	# slanted edges need it: polygons have no smoothing of their own
	get_viewport().msaa_2d = Viewport.MSAA_4X
	title = TitleScreen.new()
	title.game = game
	add_child(title)
	gauges = HudGauges.new()
	gauges.game = game
	add_child(gauges)


func _text(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(font, p, s, align, width, size, 6, Color(0, 0, 0, 0.8 * c.a))
	draw_string(font, p, s, align, width, size, c)


func _center(y: float, s: String, size: int, c: Color) -> void:
	_text(Vector2(0, y), s, size, c, HORIZONTAL_ALIGNMENT_CENTER, size_v().x)


func size_v() -> Vector2:
	return get_viewport_rect().size


func _draw() -> void:
	var g := game
	var sz := size_v()
	if g.state == Game.State.TITLE:
		_notice(sz)
		return
	_warnings()
	if g.state == Game.State.VIEWER:
		# the viewer draws its own panel; keep what the subject shows
		_messages(sz)
		if g.flash_a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, g.flash_a * 0.5))
		_notice(sz)
		return
	_messages(sz)
	if g.state == Game.State.CLEAR and g.state_t > 3.0:
		_results(sz)
	if g.paused:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(Ui.INK, 0.6))
		_band(sz.y * 0.45, 1.0, 1.0, "PAUSE", 36, Ui.ICE, "%s : RESUME      %s : TITLE" % [Controls.label("pause"), Controls.label("back")])
	if g.flash_a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, g.flash_a * 0.5))
	_notice(sz)


func _messages(sz: Vector2) -> void:
	var g := game
	if g.msg_t <= 0.0 or g.alert.on:
		return
	var a := clampf(g.msg_t * 2.0, 0.0, 1.0)
	if g.msg_warning:
		var blink := 0.5 + 0.5 * sin(g.time * 10.0)
		draw_rect(Rect2(0, sz.y * 0.36, sz.x, 96), Color(0.6, 0.0, 0.08, 0.35 * a))
		_center(sz.y * 0.36 + 60, g.msg, 52, Color(1.0, 0.3 + 0.3 * blink, 0.35, a))
		_center(sz.y * 0.36 + 120, g.msg_sub, 16, Color(1, 0.8, 0.85, a))
	else:
		_banner(sz, a)


## An ordinary message: a slanted band opens across the middle.
func _banner(sz: Vector2, a: float) -> void:
	var g := game
	if g.msg_t > msg_seen:
		msg_age = 0.0
	msg_age += clampf(g.time - msg_clock, 0.0, 0.1)
	msg_seen = g.msg_t
	msg_clock = g.time
	var c := Ui.ICE
	match g.msg:
		"STAGE CLEAR", "1UP":
			c = Ui.GOLD
		"GAME OVER", "SHIELD BROKEN":
			c = Ui.RED
	_band(sz.y * 0.4, clampf(msg_age / 0.28, 0.0, 1.0), a, g.msg, 34, c, g.msg_sub)


## The band itself, its text's baseline at `y`: opened by `k`, faded by `a`.
func _band(y: float, k: float, a: float, s: String, size: int, c: Color, sub := "") -> void:
	var cx := size_v().x * 0.5
	var e := 1.0 - pow(1.0 - k, 3.0)
	var w := maxf(Ui.text_w(s, size, true) + 150.0, Ui.text_w(sub, 12) + 110.0) * e
	var r := Rect2(cx - w * 0.5 - 15.0, y - size * 1.05, w, size * 1.4)
	Ui.slab(self, r, Color(Ui.INK, 0.6 * a))
	# the rails, running past the band on opposite sides
	var k0 := r.size.y * Ui.LEAN
	for q: Array in [[Vector2(r.position.x + k0, r.position.y), 1.0], [r.end, -1.0]]:
		var p: Vector2 = q[0]
		var d: float = q[1]
		draw_line(p - Vector2(d * 60.0 * e, 0), p + Vector2(d * w, 0), Color(c, 0.35 * a), 1.0)
		draw_line(p, p + Vector2(d * w * 0.22, 0), Color(c, 0.9 * a), 3.0)
	var ends := 34.0
	if w > ends * 2.0:
		Ui.hatch(self, Rect2(r.position, Vector2(ends, r.size.y)), Color(c, 0.4 * a), game.time * 24.0, 9.0, 3.5)
		Ui.hatch(self, Rect2(r.end.x - ends, r.position.y, ends, r.size.y), Color(c, 0.4 * a), game.time * 24.0, 9.0, 3.5)
	# a flash as it opens
	if k < 1.0:
		Ui.slab(self, r, Color(1, 1, 1, 0.5 * (1.0 - k) * a))
	var ta := a * smoothstep(0.35, 0.9, k)
	Ui.text(self, Vector2(cx, y), s, size, Color(c, ta), HORIZONTAL_ALIGNMENT_CENTER, true, true)
	if sub != "":
		Ui.text(self, Vector2(cx - 10.0, r.end.y + 20.0), sub, 12, Color(Ui.ICE, ta), HORIZONTAL_ALIGNMENT_CENTER)


func _results(sz: Vector2) -> void:
	var g := game
	var y := sz.y * 0.5
	var t := g.state_t - 3.0
	var rows := [
		["DESTRUCTION", "%d" % g.destroy_score],
		["ITEMS", "%d" % g.item_score],
		["TIME", "%d:%04.1f" % [int(g.clear_t / 60.0), fmod(g.clear_t, 60.0)]],
		["TIME BONUS", "%d" % g.bonus],
	]
	var w := sz.x * 0.52
	# one slanted row after another slides in, each a step further left
	for i in rows.size():
		var k := clampf((t - i * 0.12) / 0.3, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var row: Array = rows[i]
		var r := Rect2(sz.x * 0.25 - i * 16.0 + 80.0 * (1.0 - e), y - 20.0 + i * 32.0, w, 28)
		var last := i == rows.size() - 1
		var c := Ui.GOLD if last else Ui.ICE
		Ui.slab(self, r, Color(Ui.INK, 0.68 * e))
		Ui.slab(self, Rect2(r.position, Vector2(5, r.size.y)), Color(Ui.GOLD if last else Ui.CYAN, e))
		if last and g.bonus > 0 and t > 0.5:
			Ui.hatch(self, r, Color(Ui.GOLD, 0.14), g.time * 60.0, 16.0, 7.0)
		Ui.text(self, Vector2(r.position.x + 30.0, r.end.y - 9.0), row[0], 12, Color(Ui.GOLD if last else Ui.STEEL.lightened(0.25), e))
		Ui.text(self, Vector2(r.end.x - 14.0, r.end.y - 8.0), row[1], 15, Color(c, e), HORIZONTAL_ALIGNMENT_RIGHT, true)
	var fa := clampf(t * 2.0 - 1.0, 0.0, 1.0)
	Ui.text(self, Vector2(sz.x * 0.5 - 10.0, y + 4 * 32.0 + 8.0), "TILES %d     KILLS %d     MISS %d" % [g.tiles_broken, g.kills, g.deaths], 11, Color(Ui.ICE, 0.8 * fa), HORIZONTAL_ALIGNMENT_CENTER)
	if g.state_t > 9.0:
		Ui.text(self, Vector2(sz.x * 0.5 - 10.0, y + 178.0), "PRESS %s" % Controls.label("confirm"), 13, Color(Ui.CYAN, 0.55 + 0.45 * sin(g.time * 5.0)), HORIZONTAL_ALIGNMENT_CENTER, true)


func _notice(sz: Vector2) -> void:
	if Controls.notice_t > 0.0:
		_text(Vector2(0, sz.y - 62), Controls.notice, 12, Color(1, 1, 1, clampf(Controls.notice_t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, sz.x)


## Telegraphs (see Game.warn), all in white: a lock-on reticle of four
## corner brackets that spins in from 45 degrees and closes on the attacker,
## inner ticks in the second half, a fuse bar of four cells counting down,
## and a blink just before the attack. Charges and big moves get doubled
## corners and chevrons streaming along the path.
func _warnings() -> void:
	var g := game
	for w: Dictionary in g.warnings:
		var nd = w["node"]
		if not is_instance_valid(nd):
			continue
		# (a "lane" is for the autopilot only, unless it is to be shown)
		if w["to"] is Dictionary and (w["to"] as Dictionary).has("lane") and not w["to"].get("show", false):
			continue
		var at: Vector3 = (nd as Enemy).hit_pos if nd is Enemy else (nd as Node3D).global_position
		var sp := g.camera.unproject_position(at)
		var rpx := g.camera.unproject_position(at + Vector3(float(w["r"]), 0, 0)).x - sp.x
		# an attacker still off screen (from behind or a side): the lock-on
		# waits on that edge, fuse bar included
		var vs := size_v()
		if not Rect2(Vector2.ZERO, vs).has_point(sp):
			sp = Vector2(clampf(sp.x, 56.0, vs.x - 56.0), clampf(sp.y, 56.0, vs.y - 76.0))
		var t: float = w["t"]
		var f := 1.0 - t / maxf(float(w["dur"]), 0.01)
		var e := 1.0 - pow(1.0 - f, 3.0)
		var heavy: bool = w["kind"] == Game.Warn.MOVE
		var last := t < 0.16
		if last and int(t * 40.0) % 2 == 1:
			continue
		var c := Color(1, 1, 1)
		var s := rpx * lerpf(2.4, 1.25, e) + 9.0
		var ang := lerpf(PI / 4.0, 0.0, e)
		var l := maxf(7.0, s * 0.45)
		var wdt := 3.0 if last else 2.0
		for k in 4:
			var sx := 1.0 if k % 2 == 0 else -1.0
			var sy := 1.0 if k < 2 else -1.0
			for inset: float in ([0.0, 5.0] if heavy else [0.0]):
				var corner := Vector2(sx, sy) * (s - inset)
				var pts := PackedVector2Array([
					sp + (corner - Vector2(sx * l, 0)).rotated(ang),
					sp + corner.rotated(ang),
					sp + (corner - Vector2(0, sy * l)).rotated(ang),
				])
				draw_polyline(pts, Color(0, 0, 0, 0.55), wdt + 2.5)
				draw_polyline(pts, c, wdt)
		if f > 0.5:
			var tick := 6.0 * (f - 0.5) * 2.0
			for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var a := sp + (dir * s).rotated(ang)
				var b := sp + (dir * (s - tick)).rotated(ang)
				draw_line(a, b, c, 2.0)
		# fuse: four cells under the reticle
		var cells := ceili((1.0 - f) * 4.0)
		var cw := maxf(4.0, s * 0.32)
		var y := sp.y + s + 7.0
		for k in 4:
			var r := Rect2(sp.x - cw * 2.0 - 3.0 + k * (cw + 2.0), y, cw, 3.0)
			draw_rect(r.grow(1.0), Color(0, 0, 0, 0.5))
			if k < cells:
				draw_rect(r, c)
		# charge path: chevrons streaming toward the target
		var to = w["to"]
		var target := Vector2.INF
		if to is String and to == "player" and g.player.alive:
			target = g.camera.unproject_position(g.player.position)
		elif to is Vector3:
			target = g.camera.unproject_position(to)
		elif to is PackedVector3Array:
			_path_chevrons(to as PackedVector3Array)
		elif to is Dictionary and (to as Dictionary).has("r"):
			_impact_ring(at, float(to["r"]), f)
		elif to is Dictionary and (to as Dictionary).has("lane"):
			_charge_lane(to["lane"], float(to["hw"]), f)
		# (a "laser" path: its attacker draws the sight itself, TEMPEST)
		if target != Vector2.INF:
			var d := target - sp
			var len := minf(d.length(), 420.0)
			if len > s + 10.0:
				var dir := d / d.length()
				var side := Vector2(-dir.y, dir.x)
				var k := s + 6.0 + fmod(g.time * 90.0, 22.0)
				while k < len:
					var tip := sp + dir * k
					var a := clampf(1.0 - k / len, 0.25, 0.9)
					var col := Color(1, 1, 1, a)
					var pts := PackedVector2Array([tip - dir * 6.0 + side * 5.0, tip, tip - dir * 6.0 - side * 5.0])
					draw_polyline(pts, Color(0, 0, 0, a * 0.5), 4.0)
					draw_polyline(pts, col, 2.0)
					k += 22.0


## Where something lands (a lobbed shell): the circle it will blast,
## dashed and turning, and a second ring closing in on it as the fuse runs
## down (`f` 0 to 1).
func _impact_ring(at: Vector3, r: float, f: float) -> void:
	var g := game
	var pts := PackedVector2Array()
	var inner := PackedVector2Array()
	var n := 28
	var spin := g.time * 1.5
	var ri := r * lerpf(2.2, 1.0, 1.0 - pow(1.0 - f, 2.0))
	for k in n + 1:
		var a := TAU * k / n + spin
		pts.append(g.camera.unproject_position(at + Vector3(cos(a), 0, sin(a)) * r))
		inner.append(g.camera.unproject_position(at + Vector3(cos(a), 0, sin(a)) * ri))
	for k in n:
		if k % 2 == 0:
			var seg := PackedVector2Array([pts[k], pts[k + 1]])
			draw_polyline(seg, Color(0, 0, 0, 0.55), 4.5)
			draw_polyline(seg, Color(1, 1, 1, 0.9), 2.0)
	draw_polyline(inner, Color(1, 1, 1, 0.35 + 0.4 * f), 1.5)


## Something wide about to charge down a corridor (BEHEMOTH's dozer
## blade): the corridor on the plane from `lane[0]` to `lane[1]`, `hw`
## either side, edged, filling from where it starts toward its end as the
## fuse runs (`f`), with rows of wide chevrons streaming down it and a
## heavy line across where the charge stops.
func _charge_lane(lane: PackedVector3Array, hw: float, f: float) -> void:
	var g := game
	var a := lane[0]
	var b := lane[1]
	var h := b - a
	h.y = 0.0
	var l := h.length()
	if l < 0.1:
		return
	h /= l
	var n := Vector3(-h.z, 0, h.x)
	var pulse := 0.5 + 0.5 * sin(g.time * 14.0)
	var quad := func(z0: float, z1: float) -> PackedVector2Array:
		return PackedVector2Array([
			g.camera.unproject_position(a + h * z0 - n * hw), g.camera.unproject_position(a + h * z0 + n * hw),
			g.camera.unproject_position(a + h * z1 + n * hw), g.camera.unproject_position(a + h * z1 - n * hw)])
	draw_colored_polygon(quad.call(0.0, l), Color(1, 1, 1, 0.07 + 0.05 * pulse))
	if f > 0.03:
		draw_colored_polygon(quad.call(0.0, l * (1.0 - pow(1.0 - f, 2.0))), Color(1, 1, 1, 0.12))
	# the edges, and the stop line with ticks back up the edges
	for s: float in [-1.0, 1.0]:
		var e0 := g.camera.unproject_position(a + n * hw * s)
		var e1 := g.camera.unproject_position(b + n * hw * s)
		draw_line(e0, e1, Color(0, 0, 0, 0.55), 5.5)
		draw_line(e0, e1, Color(1, 1, 1, 0.9), 3.0)
	var stop := PackedVector2Array([
		g.camera.unproject_position(b - n * hw - h * 1.2), g.camera.unproject_position(b - n * hw),
		g.camera.unproject_position(b + n * hw), g.camera.unproject_position(b + n * hw - h * 1.2)])
	draw_polyline(stop, Color(0, 0, 0, 0.55), 6.0)
	draw_polyline(stop, Color(1, 1, 1, 0.95), 3.5)
	# wide chevrons streaming down it
	var gap := 3.2
	var k := fmod(g.time * 9.0, gap)
	while k < l - 0.6:
		var p := a + h * k
		var fade := clampf(minf(k, l - k) / 2.0, 0.0, 1.0) * 0.8
		var v := PackedVector2Array([
			g.camera.unproject_position(p - n * hw * 0.82),
			g.camera.unproject_position(p + h * 1.6),
			g.camera.unproject_position(p + n * hw * 0.82)])
		draw_polyline(v, Color(0, 0, 0, fade * 0.5), 6.0)
		draw_polyline(v, Color(1, 1, 1, fade), 3.0)
		k += gap


## A big move along a path of points on the plane (a boom's sweep):
## chevrons streaming along the whole path.
func _path_chevrons(path: PackedVector3Array) -> void:
	var g := game
	var pts := PackedVector2Array()
	for q in path:
		pts.append(g.camera.unproject_position(q))
	var total := 0.0
	for k in pts.size() - 1:
		total += pts[k].distance_to(pts[k + 1])
	var k := fmod(g.time * 90.0, 22.0)
	var seg := 0
	var seg_start := 0.0
	while k < total and seg < pts.size() - 1:
		var sl := pts[seg].distance_to(pts[seg + 1])
		if k > seg_start + sl:
			seg_start += sl
			seg += 1
			continue
		var dir := (pts[seg + 1] - pts[seg]) / maxf(sl, 0.001)
		var side := Vector2(-dir.y, dir.x)
		var tip := pts[seg] + dir * (k - seg_start)
		var a := clampf(1.0 - k / total, 0.3, 0.9)
		var tri := PackedVector2Array([tip - dir * 6.0 + side * 5.0, tip, tip - dir * 6.0 - side * 5.0])
		draw_polyline(tri, Color(0, 0, 0, a * 0.5), 4.0)
		draw_polyline(tri, Color(1, 1, 1, a), 2.0)
		k += 22.0
