class_name HudGauges
extends Control
## The score, lives, stage, energy, Concentration, Spear, form and boss
## gauges, drawn with Ui. Every gauge keeps its own shown values here, so it
## can move, flash and burst when the game's value changes; the clock is
## game.time (they freeze with the pause) and nothing touches the game's
## random numbers.
##
## Each block is a panel of its own: the bottom ones fade while the ship
## flies over them.

const TOP_H := 40.0
const BOT_H := 50.0
const CELL_W := 21.0
const CELL_STEP := 26.0
const CONC_STEPS := 7  # x1 ... x8
const CONC_SUB := 4  # slivers in a step
const ICON := 72  # pixels the ship icon is rendered at
const ICON_W := 31.0

var game: Game
var clock := 0.0  # game.time last seen
var top: Control
var energy: Control
var conc: Control
var spear: Control
var boss: Control
var icon: Texture2D

var score_shown := 0.0
var score_t := 9.0  # since the last big gain
var full_cells := 0
var cell_t: Array[float] = []  # since each cell filled
var spent_t: Array[float] = []  # since each cell was fired
var conc_ghost := 0.0
var conc_was := 0.0
var max_t := 9.0  # since Concentration last reached its maximum
var maxed := false
var max_armed := true
var ready_t := 9.0
var was_ready := true
var ships := 0
var ship_t := 9.0  # since the number of spare ships changed
var ship_up := false
var form := 0
var form_t := 9.0
var shield := false
var shield_t := 9.0
var boss_id := 0
var boss_t := 0.0
var bars: Array[Dictionary] = []  # shown, ghost, hold, hit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	for i in Player.MAX_HOMING:
		cell_t.append(9.0)
		spent_t.append(9.0)
	top = _panel(_draw_top)
	energy = _panel(_draw_energy)
	conc = _panel(_draw_conc)
	spear = _panel(_draw_spear)
	boss = _panel(_draw_boss)
	_make_icon()


func _panel(painter: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	add_child(c)
	return c


## The spare ships are pictures of the ship itself: its Form I model (what a
## new ship comes in as) seen from above, rendered once.
func _make_icon() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(ICON, ICON)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ship := MeshInstance3D.new()
	ship.mesh = Vox.get_mesh("ship0")
	vp.add_child(ship)
	var box := ship.mesh.get_aabb()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.x, box.size.z) * 1.04
	cam.position = box.get_center() + Vector3(0, 10, 0)
	cam.rotation = Vector3(-PI / 2.0, 0, 0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.7
	cam.environment = env
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.5, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	add_child(vp)
	icon = vp.get_texture()


func _process(_delta: float) -> void:
	var playing := game.state != Game.State.TITLE and game.state != Game.State.VIEWER
	for c: Control in [top, energy, conc, spear]:
		c.visible = playing
	boss.visible = game.state != Game.State.TITLE
	var dt := clampf(game.time - clock, 0.0, 0.1)
	clock = game.time
	if playing:
		_step(dt)
	_step_boss(dt)
	for c: Control in [top, energy, conc, spear, boss]:
		if c.visible:
			c.queue_redraw()


# ------------------------------------------------------------ values

func _step(dt: float) -> void:
	var p := game.player
	# the score runs up to its value
	score_t += dt
	var gap := game.score - score_shown
	if gap < 0.0 or gap > 500000.0:
		score_shown = game.score
	elif gap > 0.0:
		if gap >= 1000.0:
			score_t = 0.0
		score_shown = minf(game.score, score_shown + maxf(gap * 9.0, 600.0) * dt)
	# energy cells: filled, fired
	var n := p.homing_ready()
	for i in Player.MAX_HOMING:
		cell_t[i] += dt
		spent_t[i] += dt
		if i >= full_cells and i < n:
			cell_t[i] = 0.0
		elif i < full_cells and i >= n:
			# they go off one after the other
			spent_t[i] = -0.03 * (i - n)
	full_cells = n
	# Concentration: what was lost lingers for a moment
	conc_was = p.conc
	conc_ghost = maxf(p.conc, conc_ghost - 0.45 * dt)
	max_t += dt
	# (held full by tapping, it wavers just under the top: it stays "max"
	# there, and only bursts again after a real drop)
	if p.conc >= 0.995:
		maxed = true
		if max_armed:
			max_armed = false
			max_t = 0.0
	elif p.conc < 0.93:
		maxed = false
		max_armed = max_armed or p.conc < 0.8
	# the Spear
	ready_t += dt
	var r := p.spear_cd <= 0.0
	if r and not was_ready:
		ready_t = 0.0
	was_ready = r
	# spare ships, form, shield
	ship_t += dt
	var s := maxi(0, game.lives - (1 if p.alive else 0))
	if s != ships:
		ship_up = s > ships
		ship_t = 0.0
		ships = s
	form_t += dt
	if p.level != form:
		form = p.level
		form_t = 0.0
	shield_t += dt
	if p.shield != shield:
		shield = p.shield
		shield_t = 0.0
	# the ship over a bottom panel: let it show through
	var at := Vector2(-999, -999)
	if p.alive:
		at = game.camera.unproject_position(p.position)
	var w := size.x
	for a: Array in [[energy, 0.0, 292.0], [conc, w * 0.5 - 178.0, w * 0.5 + 196.0], [spear, w - 272.0, w]]:
		var over: bool = at.y > size.y - BOT_H - 34.0 and at.x > float(a[1]) - 30.0 and at.x < float(a[2]) + 30.0
		var c: Control = a[0]
		c.modulate.a = move_toward(c.modulate.a, 0.3 if over else 1.0, dt * 5.0)


func _boss_data() -> Array:
	for i in range(game.bosses.size() - 1, -1, -1):
		var b := game.bosses[i]
		if is_instance_valid(b):
			var gd := b.gauge()
			if not gd.is_empty():
				return [b.get_instance_id(), gd]
	return []


func _step_boss(dt: float) -> void:
	var d := _boss_data()
	if d.is_empty():
		boss_id = 0
		return
	var gd: Dictionary = d[1]
	var fs: Array = gd.get("fracs", [gd["frac"]])
	if d[0] != boss_id or bars.size() != fs.size():
		boss_id = d[0]
		boss_t = 0.0
		bars.clear()
		for f in fs:
			bars.append({"shown": 0.0, "ghost": 0.0, "hold": 0.0, "hit": 0.0})
	boss_t += dt
	for i in fs.size():
		var b := bars[i]
		var f := clampf(fs[i], 0.0, 1.0)
		b["hit"] = maxf(0.0, float(b["hit"]) - dt * 6.0)
		if f < float(b["shown"]) - 0.0001:
			# lost at once; the ghost waits, then runs after it
			b["hit"] = minf(1.0, float(b["hit"]) + 0.3 + (float(b["shown"]) - f) * 20.0)
			if float(b["ghost"]) <= float(b["shown"]) + 0.002:
				b["hold"] = 0.35
			b["shown"] = f
		else:
			b["shown"] = move_toward(b["shown"], f, dt * 1.4)
		b["hold"] = maxf(0.0, float(b["hold"]) - dt)
		if float(b["hold"]) <= 0.0:
			b["ghost"] = maxf(b["shown"], float(b["ghost"]) - dt * maxf(0.12, (float(b["ghost"]) - float(b["shown"])) * 3.0))
		b["ghost"] = maxf(b["ghost"], b["shown"])


# ------------------------------------------------------------ shared parts

## A panel between x0 and x1 (at the foot), its free ends slanted; `up`
## hangs it from the bottom of the screen. The rim runs along the field.
func _plate(c: Control, x0: float, x1: float, y0: float, y1: float, up: bool, tint: Color) -> void:
	var r := Rect2(x0, y0, x1 - x0, y1 - y0)
	Ui.slab(c, r, Color(Ui.INK, 0.6))
	var p := Ui.slab_pts(r)
	var rim := Color(Ui.STEEL, 0.75)
	var edge := PackedVector2Array([p[3], p[0], p[1], p[2]]) if up else PackedVector2Array([p[0], p[3], p[2], p[1]])
	c.draw_polyline(edge, rim, 1.0, true)
	# a short heavy piece of the rim in the gauge's colour
	var a := p[0] if up else p[3]
	if a.x < 0.0:
		a.x = 0.0
	c.draw_line(a, a + Vector2(46, 0), tint, 3.0)


## A burst off a slab: its outline grows and fades (t = 0 to 1).
func _burst(c: Control, r: Rect2, col: Color, t: float, by := 9.0) -> void:
	if t < 0.0 or t >= 1.0:
		return
	var e := 1.0 - pow(1.0 - t, 3.0)
	Ui.slab_line(c, r.grow(by * e), Color(col, 1.0 - t), 2.0)


# ------------------------------------------------------------ top

func _draw_top() -> void:
	var c := top
	var w := size.x
	# score
	_plate(c, -30.0, 184.0, 0.0, TOP_H, false, Ui.CYAN)
	Ui.text(c, Vector2(14, 13), "SCORE", 9, Ui.STEEL)
	var glow := clampf(1.0 - score_t * 2.5, 0.0, 1.0)
	Ui.digits(c, Vector2(12, 33), "%08d" % int(score_shown), 19, Ui.ICE.lerp(Ui.GOLD, glow))
	# the best score; beaten, it lights up
	var best := game.score > 0 and game.score >= game.hi_score
	var hi := Rect2(w * 0.5 - 96.0, 0, 180, 22)
	_plate(c, hi.position.x, hi.end.x, 0.0, hi.end.y, false, Ui.GOLD if best else Ui.STEEL)
	if best:
		Ui.slab(c, Rect2(hi.position.x + fposmod(game.time * 90.0, 420.0), 0, 14, 22).intersection(hi), Color(Ui.GOLD, 0.35))
	Ui.text(c, Vector2(hi.position.x + 18, 15), "HI", 10, Ui.GOLD if best else Ui.STEEL)
	Ui.digits(c, Vector2(hi.position.x + 44, 16), "%08d" % maxi(game.hi_score, int(score_shown)), 13, Ui.GOLD if best else Color(1.0, 0.9, 0.7))
	# stage and spare ships
	var x0 := w - 262.0
	_plate(c, x0, w + 30.0, 0.0, TOP_H, false, Ui.CYAN)
	if game.stage != null:
		var st := game.stage
		var fight := st.phase != "waves"
		Ui.text(c, Vector2(x0 + 24, 16), "BOSS" if fight else "WAVE %d/%d" % [clampi(st.wi + 1, 0, st.wave_count()), st.wave_count()], 10, Ui.AMBER if fight else Ui.ICE)
		Ui.text(c, Vector2(x0 + 20, 32), "%d:%04.1f" % [int(game.stage_t / 60.0), fmod(game.stage_t, 60.0)], 10, Ui.STEEL)
		if not fight:
			# how far through the waves
			var bar := Rect2(x0 + 6, TOP_H + 4.0, 104, 3)
			Ui.slab(c, bar, Color(Ui.INK, 0.6))
			Ui.slab(c, Rect2(bar.position, Vector2(bar.size.x * float(st.wi) / maxf(st.wave_count(), 1), bar.size.y)), Ui.CYAN)
	_draw_ships(c, w)


func _draw_ships(c: Control, w: float) -> void:
	var at := func(i: int) -> Vector2: return Vector2(w - 22.0 - i * 35.0, TOP_H * 0.5 - 1.0)
	var room := 3
	for i in mini(ships, room):
		var p: Vector2 = at.call(i)
		var k := 1.0
		if ship_up and i == ships - 1:
			k = clampf(ship_t * 4.0, 0.0, 1.0)
			p.x += 34.0 * pow(1.0 - k, 2.0)
			_burst(c, Rect2(p - Vector2(17, 12), Vector2(24, 24)), Ui.GOLD, ship_t * 1.6, 12.0)
		_icon(c, p, 1.0, k)
	if ships > room:
		Ui.text(c, at.call(room) + Vector2(12, 5), "+%d" % (ships - room), 10, Ui.ICE, HORIZONTAL_ALIGNMENT_RIGHT)
	# the one just taken lifts off
	if not ship_up and ship_t < 0.5 and ships < room:
		var t := ship_t / 0.5
		var p: Vector2 = at.call(ships)
		c.draw_line(p, p - Vector2(0, 50.0 * t * t), Color(Ui.CYAN, 0.7 * (1.0 - t)), 3.0)
		_icon(c, p - Vector2(0, 50.0 * t * t), 1.0 + 0.2 * t, 1.0 - t)


func _icon(c: Control, p: Vector2, k: float, a: float) -> void:
	var s := Vector2.ONE * ICON_W * k
	c.draw_texture_rect(icon, Rect2(p - s * 0.5, s), false, Color(1, 1, 1, a))


# ------------------------------------------------------------ bottom

## Energy: 8 cells climbing in height, one homing laser each. A cell that
## fills flashes and throws off its outline; fired, it leaps out of the row;
## with all of them full a light runs along the row.
func _draw_energy() -> void:
	var c := energy
	var y1 := size.y
	var full := full_cells == Player.MAX_HOMING
	_plate(c, -30.0, 286.0, y1 - BOT_H, y1, true, Ui.GREEN)
	Ui.text(c, Vector2(14, y1 - 34), "ENERGY", 10, Ui.GREEN)
	var foot := y1 - 8.0
	for i in Player.MAX_HOMING:
		var h := 11.0 + i * 1.7
		var r := Rect2(12.0 + i * CELL_STEP, foot - h, CELL_W, h)
		var f := clampf((game.player.energy - i * Player.ENERGY_PER_HOMING) / Player.ENERGY_PER_HOMING, 0.0, 1.0)
		Ui.slab(c, r, Color(0.02, 0.1, 0.07, 0.85))
		if f >= 1.0:
			var wave := 0.0
			if full:
				wave = pow(maxf(0.0, 1.0 - absf(fposmod(game.time * 9.0, 14.0) - i) * 0.55), 2.0)
			Ui.slab(c, r, Ui.GREEN.lerp(Color.WHITE, wave * 0.8))
			# the lit upper half (its foot is where the slant has got to)
			var hh := h * 0.45
			Ui.slab(c, Rect2(r.position.x + (h - hh) * Ui.LEAN, r.position.y, CELL_W, hh), Color(1, 1, 1, 0.22))
		elif f > 0.0:
			var fr := Rect2(r.position, Vector2(CELL_W * f, h))
			Ui.slab(c, fr, Color(0.16, 0.5, 0.32))
			Ui.slab(c, Rect2(fr.end.x - 2.0, r.position.y, 2.0, h), Color(0.7, 1.0, 0.8))
		Ui.slab_line(c, r, Color(Ui.GREEN, 0.75 if f >= 1.0 else 0.3))
		var t := cell_t[i] / 0.4
		if t < 1.0:
			Ui.slab(c, r, Color(1, 1, 1, 0.9 * (1.0 - t)))
			_burst(c, r, Ui.GREEN, t, 7.0)
		t = spent_t[i] / 0.45
		if t >= 0.0 and t < 1.0:
			var up := 46.0 * (1.0 - pow(1.0 - t, 2.0))
			Ui.slab(c, Rect2(r.position + Vector2(up * Ui.LEAN, -up), r.size), Color(0.75, 1.0, 0.85, 0.85 * (1.0 - t)))
		elif t < 0.0:
			Ui.slab(c, r, Color.WHITE)
	# how many are ready
	var pop := clampf(1.0 - cell_t[maxi(full_cells - 1, 0)] * 4.0, 0.0, 1.0)
	Ui.text(c, Vector2(108, y1 - 34), "FULL" if full else "HOMING", 10, Ui.GOLD if full else Ui.STEEL)
	Ui.text(c, Vector2(272, y1 - 12), "%d" % full_cells, 22 + int(pop * 6.0), (Ui.GOLD if full else Ui.ICE).lerp(Color.WHITE, pop), HORIZONTAL_ALIGNMENT_RIGHT, true, true)


## Concentration: a wedge of slivers, four to a multiplier, widening from
## cold to gold. What drains off lingers dimly behind it. At the top the
## wedge bursts, stripes run through it and sparks come off its end.
func _draw_conc() -> void:
	var c := conc
	var y1 := size.y
	var x0 := size.x * 0.5 - 178.0
	var f := conc_was
	var col := Ui.CYAN.lerp(Ui.GOLD, smoothstep(0.3, 1.0, f))
	_plate(c, x0, x0 + 348.0, y1 - BOT_H, y1, true, col)
	var foot := y1 - 8.0
	var n := CONC_STEPS * CONC_SUB
	var x := x0 + 16.0
	var last := Rect2()
	for i in n:
		if i > 0 and i % CONC_SUB == 0:
			x += 3.0
		var u := float(i) / (n - 1)
		var h := lerpf(7.0, 25.0, u)
		var r := Rect2(x, foot - h, 5.5, h)
		var lit := clampf(f * n - i, 0.0, 1.0)
		var sc := Ui.CYAN.lerp(Ui.GOLD, u)
		Ui.slab(c, r, Color(sc.r * 0.14, sc.g * 0.14, sc.b * 0.16, 0.9))
		var gh := clampf(conc_ghost * n - i, 0.0, 1.0)
		if gh > lit:
			Ui.slab(c, r, Color(1.0, 0.55, 0.3, 0.45 * gh))
		if lit > 0.0:
			var k := sc
			if maxed:
				# light bands climbing the wedge
				k = Ui.GOLD.lerp(Color.WHITE, 0.75 * pow(0.5 + 0.5 * sin(i * 0.7 - game.time * 16.0), 3.0))
			Ui.slab(c, r, Color(k, lit))
		last = r
		x += 7.5
	var pop := clampf(1.0 - max_t * 2.2, 0.0, 1.0)
	if pop > 0.0:
		var box := Rect2(x0 + 14.0, foot - 25.0, x - x0 - 16.0, 25.0)
		Ui.slab(c, box, Color(1, 1, 1, 0.6 * pop * pop))
		_burst(c, box, Ui.GOLD, 1.0 - pop, 14.0)
	if maxed:
		for k in 7:
			# sparks: each on its own beat, off the wedge's tip
			var t := fposmod(game.time * 1.7 + k * 0.381, 1.0)
			var a := -0.35 - 1.5 * fposmod(k * 0.618, 1.0)
			var p := Vector2(last.end.x + 12.0, last.position.y) + Vector2(cos(a), sin(a)) * (6.0 + 34.0 * t)
			c.draw_line(p, p + Vector2(cos(a), sin(a)) * 7.0 * (1.0 - t), Color(Ui.GOLD, 1.0 - t), 2.0)
	var name := "CONCENTRATION"
	Ui.text(c, Vector2(x0 + 34, y1 - 34), name, 10, col)
	if maxed:
		Ui.text(c, Vector2(x0 + 44 + Ui.text_w(name, 10), y1 - 34), "MAX", 10, Color(Color.WHITE, 0.6 + 0.4 * sin(game.time * 12.0)))
	Ui.text(c, Vector2(x0 + 342, y1 - 12), "x%.1f" % game.player.shot_mul(), 20 + int(pop * 8.0), col.lerp(Color.WHITE, pop), HORIZONTAL_ALIGNMENT_RIGHT, true, true)


## The Spear (stripes run through it while it charges; ready, it flashes and
## chevrons stream along it), and the ship's form and shield.
func _draw_spear() -> void:
	var c := spear
	var y1 := size.y
	var x0 := size.x - 266.0
	var p := game.player
	var on := p.spear_cd <= 0.0
	_plate(c, x0, size.x + 40.0, y1 - BOT_H, y1, true, Ui.CYAN if on else Ui.STEEL)
	Ui.text(c, Vector2(x0 + 34, y1 - 34), "SPEAR", 10, Ui.CYAN if on else Ui.STEEL)
	var r := Rect2(x0 + 14.0, y1 - 26.0, 132, 18)
	Ui.slab(c, r, Color(0.02, 0.07, 0.12, 0.9))
	if on:
		var beat := 0.5 + 0.5 * sin(game.time * 5.0)
		Ui.slab(c, r, Color(0.1, 0.5, 0.68).lerp(Color(0.16, 0.66, 0.85), beat))
		for k in 5:
			var u := fposmod(game.time * 0.9 + k * 0.2, 1.0)
			Ui.chevron(c, Vector2(r.position.x + 16.0 + u * (r.size.x - 16.0), r.get_center().y), Vector2.RIGHT, 6.0, Color(1, 1, 1, 0.55 * sin(u * PI)))
		Ui.text(c, Vector2(r.get_center().x + 5.0, r.end.y - 4.0), "READY", 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	else:
		var f := 1.0 - p.spear_cd / Player.SPEAR_CD
		var fr := Rect2(r.position, Vector2(r.size.x * f, r.size.y))
		Ui.slab(c, fr, Color(0.16, 0.32, 0.42))
		Ui.hatch(c, fr, Color(Ui.CYAN, 0.35), game.time * 40.0, 12.0, 5.0)
		Ui.slab(c, Rect2(fr.end.x - 3.0, r.position.y, 3.0, r.size.y), Color(0.85, 1.0, 1.0))
		Ui.text(c, Vector2(r.end.x + 2.0, y1 - 34), "%.1f" % p.spear_cd, 10, Ui.STEEL, HORIZONTAL_ALIGNMENT_RIGHT)
	Ui.slab_line(c, r, Color(Ui.CYAN if on else Ui.STEEL, 0.8))
	if ready_t < 0.45:
		var t := ready_t / 0.45
		Ui.slab(c, r, Color(1, 1, 1, 0.9 * (1.0 - t)))
		_burst(c, r, Ui.CYAN, t, 12.0)
	# form
	var fx := x0 + 168.0
	var blue := Color(0.45, 0.68, 1.0)
	Ui.text(c, Vector2(fx + 18, y1 - 34), "SHIELD" if shield else "FORM", 10, blue if shield else Ui.STEEL)
	for i in 3:
		var q := Rect2(fx + i * 28.0, y1 - 26.0, 24, 18)
		var cur := i == form
		Ui.slab(c, q, (blue if shield else Color(0.62, 0.8, 0.92)) if cur else Color(0.02, 0.07, 0.12, 0.9))
		Ui.slab_line(c, q, Color(Ui.STEEL, 0.9 if cur else 0.45))
		var roman: String = ["I", "II", "III"][i]
		Ui.text(c, Vector2(q.get_center().x + 4.5, q.end.y - 5.0), roman, 10, Color.WHITE if cur else Color(Ui.STEEL, 0.7), HORIZONTAL_ALIGNMENT_CENTER, cur)
		if cur and form_t < 0.5:
			Ui.slab(c, q, Color(1, 1, 1, 1.0 - form_t * 2.0))
			_burst(c, q, Ui.ICE, form_t * 2.0, 10.0)
	var rail := Rect2(fx, y1 - 26.0, 80, 18)
	if shield:
		Ui.slab_line(c, rail.grow(2.5), Color(blue, 0.55 + 0.35 * sin(game.time * 4.0)), 1.5)
	if shield_t < 0.6:
		_burst(c, rail, blue if shield else Ui.RED, shield_t / 0.6, 14.0)


# ------------------------------------------------------------ boss

## The gauge of the last boss on the field that shows one (the stage boss
## comes after the mid-boss): fills up as the fight starts; damage comes off
## at once and leaves a ghost that runs after it.
func _draw_boss() -> void:
	var d := _boss_data()
	if d.is_empty() or bars.is_empty():
		return
	var c := boss
	var gd: Dictionary = d[1]
	var left := ViewerPanel.W if game.state == Game.State.VIEWER and game.viewer.panel.visible else 0.0
	var span := size.x - left
	var x := left + span * float(gd["x"])
	var h := float(gd["h"]) + 3.0
	var y := 49.0
	var n := bars.size()
	var gap := 14.0
	var w := (span * float(gd["w"]) - gap * (n - 1)) / n
	var opened := 1.0 - pow(1.0 - clampf(boss_t * 2.5, 0.0, 1.0), 3.0)
	for i in n:
		var b := bars[i]
		var r := Rect2(x + i * (w + gap), y, w * opened, h)
		Ui.slab(c, r.grow(3.0), Color(Ui.INK, 0.65))
		var s := float(b["shown"])
		var col: Color = gd["color"]
		if s < 0.25:
			col = col.lerp(Ui.RED, 0.45 + 0.45 * sin(game.time * 9.0))
		var g := float(b["ghost"])
		if g > s:
			Ui.slab(c, Rect2(r.position.x + r.size.x * s, y, r.size.x * (g - s), h), Color(1.0, 0.95, 0.85, 0.8))
		var fr := Rect2(r.position, Vector2(r.size.x * s, h))
		Ui.slab(c, fr, col.lerp(Color.WHITE, 0.35 * float(b["hit"])))
		var hh := h * 0.4
		Ui.slab(c, Rect2(fr.position.x + (h - hh) * Ui.LEAN, y, fr.size.x, hh), Color(1, 1, 1, 0.25))
		# notches at the quarters
		for q in [0.25, 0.5, 0.75]:
			Ui.slab(c, Rect2(r.position.x + r.size.x * q - 1.0, y, 2.0, h), Color(Ui.INK, 0.75))
		# the edge being cut away
		if s > 0.0 and float(b["hit"]) > 0.0:
			Ui.slab(c, Rect2(fr.end.x - 2.0, y - 2.0, 3.0, h + 4.0), Color(1, 1, 1, b["hit"]))
		Ui.slab_line(c, r.grow(3.0), Color(Ui.STEEL, 0.8))
	var at := Vector2(x + 4.0, y + h + 17.0)
	Ui.chevron(c, at + Vector2(6, -4), Vector2.RIGHT, 4.0, gd["color"])
	Ui.text(c, at + Vector2(13, 0), gd["name"], 11, Color(gd["name_color"], opened), HORIZONTAL_ALIGNMENT_LEFT, true)
