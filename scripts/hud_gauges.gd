class_name HudGauges
extends Control
## The score, lives, stage, energy, Concentration, Spear, form and boss
## gauges, drawn with Ui. Every gauge keeps its own shown values here, so it
## can move, flash and burst when the game's value changes; the clock is
## game.time (they freeze with the pause) and nothing touches the game's
## random numbers.
##
## No frames: a soft shade along the top and bottom of the screen, and one
## level line per block that its gauge stands on. Only the two gauges that
## build up (energy, Concentration) are slanted. Each block is a node of its
## own: the bottom ones fade while the ship flies over them.

const BOT_H := 50.0
const FOOT := 9.0  # the bottom gauges stand this far above the edge
const CELL_W := 21.0
const CELL_STEP := 26.0
const CONC_STEPS := 7  # x1 ... x8
const CONC_SUB := 4  # slivers in a step
const ICON := 72  # pixels the ship icon is rendered at
const ICON_W := 31.0

var game: Game
var clock := 0.0  # game.time last seen
var shade: Control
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
	shade = _panel(_draw_shade)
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
	for c: Control in [shade, top, energy, conc, spear]:
		c.visible = playing
	boss.visible = game.state != Game.State.TITLE
	var dt := clampf(game.time - clock, 0.0, 0.1)
	clock = game.time
	if playing:
		_step(dt)
	_step_boss(dt)
	for c: Control in [shade, top, energy, conc, spear, boss]:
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
	for a: Array in [[energy, 0.0, 280.0], [conc, w * 0.5 - 164.0, w * 0.5 + 170.0], [spear, w - 256.0, w]]:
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

func _draw_shade() -> void:
	var w := size.x
	Ui.fade(shade, Rect2(0, 0, w, 58), Color(Ui.INK, 0.72), Color(Ui.INK, 0.0))
	if boss_id != 0:
		# deeper while a boss's gauge is up: its machinery is right behind
		var k := clampf(boss_t * 2.0, 0.0, 1.0)
		Ui.fade(shade, Rect2(0, 0, w, 40), Color(Ui.INK, 0.0), Color(Ui.INK, 0.62 * k))
		shade.draw_rect(Rect2(0, 40, w, 36), Color(Ui.INK, 0.62 * k))
		Ui.fade(shade, Rect2(0, 76, w, 34), Color(Ui.INK, 0.62 * k), Color(Ui.INK, 0.0))
	Ui.fade(shade, Rect2(0, size.y - 74.0, w, 74), Color(Ui.INK, 0.0), Color(Ui.INK, 0.8))


# ------------------------------------------------------------ top

func _draw_top() -> void:
	var c := top
	var w := size.x
	# score
	Ui.text(c, Vector2(16, 15), "SCORE", 9, Ui.STEEL)
	var glow := clampf(1.0 - score_t * 2.5, 0.0, 1.0)
	var sc := Ui.ICE.lerp(Ui.GOLD, glow)
	Ui.digits(c, Vector2(14, 36), "%08d" % int(score_shown), 19, sc)
	# the best score; beaten, it turns gold
	var best := game.score > 0 and game.score >= game.hi_score
	Ui.text(c, Vector2(w * 0.5 - 74.0, 15), "HI", 9, Ui.GOLD if best else Ui.STEEL)
	Ui.digits(c, Vector2(w * 0.5 - 52.0, 16), "%08d" % maxi(game.hi_score, int(score_shown)), 12, Ui.GOLD if best else Color(1.0, 0.9, 0.7))
	# stage and spare ships; the line under them is the way through the stage
	var x1 := w - 16.0
	var x0 := x1 - 224.0
	if game.stage != null:
		var st := game.stage
		var fight := st.phase != "waves"
		Ui.text(c, Vector2(x0, 15), "BOSS" if fight else "WAVE %d/%d" % [clampi(st.wi + 1, 0, st.wave_count()), st.wave_count()], 10, Ui.AMBER if fight else Ui.ICE)
		Ui.text(c, Vector2(x0, 32), "%d:%04.1f" % [int(game.stage_t / 60.0), fmod(game.stage_t, 60.0)], 10, Ui.STEEL.lightened(0.3))
		var f := 1.0 if fight else float(st.wi) / maxf(st.wave_count(), 1)
		c.draw_rect(Rect2(x0, 41, x1 - x0, 1), Color(Ui.STEEL, 0.4))
		c.draw_rect(Rect2(x0, 40.5, (x1 - x0) * f, 2), Ui.AMBER if fight else Ui.CYAN)
	_draw_ships(c, w)


func _draw_ships(c: Control, w: float) -> void:
	var at := func(i: int) -> Vector2: return Vector2(w - 32.0 - i * 35.0, 21.0)
	var room := 3
	for i in mini(ships, room):
		var p: Vector2 = at.call(i)
		var k := 1.0
		if ship_up and i == ships - 1:
			k = clampf(ship_t * 4.0, 0.0, 1.0)
			p.x += 34.0 * pow(1.0 - k, 2.0)
			var g := clampf(1.0 - ship_t * 1.4, 0.0, 1.0)
			c.draw_circle(p, 13.0 + 9.0 * (1.0 - g), Color(Ui.GOLD, 0.45 * g))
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
## fills flashes; fired, it leaps out of the row; with all of them full a
## light runs along the row.
func _draw_energy() -> void:
	var c := energy
	var y1 := size.y
	var foot := y1 - FOOT
	var full := full_cells == Player.MAX_HOMING
	Ui.rule(c, Vector2(16, foot + 2.0), 262.0, Color(Ui.GREEN, 0.6))
	Ui.text(c, Vector2(16, y1 - 35), "ENERGY", 10, Ui.GREEN)
	for i in Player.MAX_HOMING:
		var h := 11.0 + i * 1.7
		var r := Rect2(16.0 + i * CELL_STEP, foot - h, CELL_W, h)
		var f := clampf((game.player.energy - i * Player.ENERGY_PER_HOMING) / Player.ENERGY_PER_HOMING, 0.0, 1.0)
		Ui.slab(c, r, Color(0.25, 0.5, 0.4, 0.28))
		if f >= 1.0:
			var wave := 0.0
			if full:
				wave = pow(maxf(0.0, 1.0 - absf(fposmod(game.time * 9.0, 14.0) - i) * 0.55), 2.0)
			Ui.slab(c, r, Ui.GREEN.lerp(Color.WHITE, wave * 0.8))
		elif f > 0.0:
			Ui.slab(c, Rect2(r.position, Vector2(CELL_W * f, h)), Color(0.2, 0.58, 0.38))
		var t := cell_t[i] / 0.35
		if t < 1.0:
			var e := 1.0 - pow(1.0 - t, 3.0)
			Ui.slab(c, r.grow(6.0 * e), Color(Ui.GREEN, 0.4 * (1.0 - t)))
			Ui.slab(c, r, Color(1, 1, 1, 0.9 * (1.0 - t)))
		t = spent_t[i] / 0.45
		if t >= 0.0 and t < 1.0:
			var up := 46.0 * (1.0 - pow(1.0 - t, 2.0))
			Ui.slab(c, Rect2(r.position + Vector2(up * Ui.LEAN, -up), r.size), Color(0.75, 1.0, 0.85, 0.85 * (1.0 - t)))
		elif t < 0.0:
			Ui.slab(c, r, Color.WHITE)
	# how many are ready
	var pop := clampf(1.0 - cell_t[maxi(full_cells - 1, 0)] * 4.0, 0.0, 1.0)
	if full:
		Ui.text(c, Vector2(24.0 + Ui.text_w("ENERGY", 10), y1 - 35), "FULL", 10, Ui.GOLD)
	Ui.text(c, Vector2(262, foot), "%d" % full_cells, 20 + int(pop * 6.0), (Ui.GOLD if full else Ui.ICE).lerp(Color.WHITE, pop), HORIZONTAL_ALIGNMENT_RIGHT, true)


## Concentration: a wedge of slivers, four to a multiplier, widening from
## cold to gold. What drains off lingers dimly behind it. At the top the
## wedge flashes, light climbs through it and sparks come off its end.
func _draw_conc() -> void:
	var c := conc
	var y1 := size.y
	var foot := y1 - FOOT
	var x0 := size.x * 0.5 - 160.0
	var f := conc_was
	var col := Ui.CYAN.lerp(Ui.GOLD, smoothstep(0.3, 1.0, f))
	var n := CONC_STEPS * CONC_SUB
	var pop := clampf(1.0 - max_t * 2.2, 0.0, 1.0)
	Ui.rule(c, Vector2(x0, foot + 2.0), 320.0, Color(col.lerp(Color.WHITE, pop), 0.6 + 0.4 * pop), 1.0 + 2.0 * pop)
	var x := x0
	var last := Rect2()
	for i in n:
		if i > 0 and i % CONC_SUB == 0:
			x += 3.0
		var u := float(i) / (n - 1)
		var h := lerpf(6.0, 24.0, u)
		var r := Rect2(x, foot - h, 5.5, h)
		var lit := clampf(f * n - i, 0.0, 1.0)
		var sc := Ui.CYAN.lerp(Ui.GOLD, u)
		Ui.slab(c, r, Color(sc.r * 0.5, sc.g * 0.5, sc.b * 0.55, 0.24))
		var gh := clampf(conc_ghost * n - i, 0.0, 1.0)
		if gh > lit:
			Ui.slab(c, r, Color(1.0, 0.55, 0.3, 0.45 * gh))
		if lit > 0.0:
			var k := sc
			if maxed:
				k = Ui.GOLD.lerp(Color.WHITE, 0.6 * pow(0.5 + 0.5 * sin(i * 0.7 - game.time * 16.0), 3.0))
			Ui.slab(c, r, Color(k.lerp(Color.WHITE, pop), lit))
		last = r
		x += 7.5
	if maxed:
		for k in 5:
			# sparks: each on its own beat, off the wedge's tip
			var t := fposmod(game.time * 1.7 + k * 0.381, 1.0)
			var a := -0.35 - 1.5 * fposmod(k * 0.618, 1.0)
			var p := Vector2(last.end.x + 12.0, last.position.y) + Vector2(cos(a), sin(a)) * (4.0 + 26.0 * t)
			c.draw_line(p, p + Vector2(cos(a), sin(a)) * 6.0 * (1.0 - t), Color(Ui.GOLD, 1.0 - t), 2.0)
	var name := "CONCENTRATION"
	Ui.text(c, Vector2(x0, y1 - 35), name, 10, col)
	if maxed:
		Ui.text(c, Vector2(x0 + 10 + Ui.text_w(name, 10), y1 - 35), "MAX", 10, Ui.GOLD.lerp(Color.WHITE, 0.5 + 0.5 * sin(game.time * 12.0)))
	Ui.text(c, Vector2(x0 + 322, foot), "x%.1f" % game.player.shot_mul(), 18 + int(pop * 6.0), col.lerp(Color.WHITE, pop), HORIZONTAL_ALIGNMENT_RIGHT, true)


## The Spear: a level bar that charges; ready, it flashes and a light
## passes along it. Beside it the ship's form (underlined) and shield.
func _draw_spear() -> void:
	var c := spear
	var y1 := size.y
	var foot := y1 - FOOT
	var x1 := size.x - 16.0
	var p := game.player
	var on := p.spear_cd <= 0.0
	var r := Rect2(x1 - 236.0, foot - 8.0, 130, 8)
	Ui.text(c, Vector2(r.position.x, y1 - 35), "SPEAR", 10, Ui.CYAN if on else Ui.STEEL)
	Ui.text(c, Vector2(r.end.x, y1 - 35), "READY" if on else "%.1f" % p.spear_cd, 10, Ui.ICE if on else Ui.STEEL, HORIZONTAL_ALIGNMENT_RIGHT, on)
	c.draw_rect(r, Color(0.3, 0.45, 0.55, 0.28))
	if on:
		c.draw_rect(r, Ui.CYAN)
		var u := fposmod(game.time * 0.6, 1.0) * 1.6 - 0.3
		var gx := r.position.x + r.size.x * u
		var a := clampf(gx - 18.0, r.position.x, r.end.x)
		var b := clampf(gx + 18.0, r.position.x, r.end.x)
		if b > a:
			c.draw_rect(Rect2(a, r.position.y, b - a, r.size.y), Color(1, 1, 1, 0.45))
	else:
		var f := 1.0 - p.spear_cd / Player.SPEAR_CD
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(0.24, 0.5, 0.64))
		c.draw_rect(Rect2(r.position.x + r.size.x * f - 2.0, r.position.y, 2.0, r.size.y), Color(0.85, 1.0, 1.0))
	if ready_t < 0.45:
		var t := ready_t / 0.45
		c.draw_rect(r.grow(5.0 * t), Color(1, 1, 1, 0.85 * (1.0 - t)))
	# form
	var fx := r.end.x + 28.0
	var blue := Color(0.5, 0.72, 1.0)
	var lit := blue if shield else Ui.ICE
	Ui.text(c, Vector2(fx, y1 - 35), "SHIELD" if shield else "FORM", 10, blue if shield else Ui.STEEL)
	for i in 3:
		var cur := i == form
		var cx := fx + 11.0 + i * 28.0
		var roman: String = ["I", "II", "III"][i]
		Ui.text(c, Vector2(cx, foot - 4.0), roman, 12, lit if cur else Color(Ui.STEEL, 0.55), HORIZONTAL_ALIGNMENT_CENTER, cur)
		if cur:
			var k := clampf(1.0 - form_t * 2.0, 0.0, 1.0)
			c.draw_rect(Rect2(cx - 11.0 - 6.0 * k, foot, 22.0 + 12.0 * k, 2.0 + 2.0 * k), lit.lerp(Color.WHITE, k))
	if shield_t < 0.6:
		var t := shield_t / 0.6
		c.draw_rect(Rect2(fx, foot - 20.0, 78, 22).grow(5.0 * t), Color(blue if shield else Ui.RED, 0.55 * (1.0 - t)))


# ------------------------------------------------------------ boss

## The gauge of the last boss on the field that shows one (the stage boss
## comes after the mid-boss): a level bar that fills up as the fight starts;
## damage comes off at once and leaves a ghost that runs after it.
func _draw_boss() -> void:
	var d := _boss_data()
	if d.is_empty() or bars.is_empty():
		return
	var c := boss
	var gd: Dictionary = d[1]
	var left := ViewerPanel.W if game.state == Game.State.VIEWER and game.viewer.panel.visible else 0.0
	var span := size.x - left
	var x := left + span * float(gd["x"])
	var h := float(gd["h"])
	var y := 50.0
	var n := bars.size()
	var gap := 14.0
	var w := (span * float(gd["w"]) - gap * (n - 1)) / n
	var opened := 1.0 - pow(1.0 - clampf(boss_t * 2.5, 0.0, 1.0), 3.0)
	for i in n:
		var b := bars[i]
		var r := Rect2(x + i * (w + gap), y, w * opened, h)
		c.draw_rect(r.grow(2.0), Color(Ui.INK, 0.85))
		var s := float(b["shown"])
		var col: Color = gd["color"]
		if s < 0.25:
			col = col.lerp(Ui.RED, 0.45 + 0.45 * sin(game.time * 9.0))
		var g := float(b["ghost"])
		if g > s:
			c.draw_rect(Rect2(r.position.x + r.size.x * s, y, r.size.x * (g - s), h), Color(1.0, 0.95, 0.85, 0.8))
		var fr := Rect2(r.position, Vector2(r.size.x * s, h))
		c.draw_rect(fr, col.lerp(Color.WHITE, 0.35 * float(b["hit"])))
		# notches at the quarters
		for q in [0.25, 0.5, 0.75]:
			c.draw_rect(Rect2(r.position.x + r.size.x * q - 1.0, y, 2.0, h), Color(Ui.INK, 0.7))
		# the edge being cut away
		if s > 0.0 and float(b["hit"]) > 0.0:
			c.draw_rect(Rect2(fr.end.x - 2.0, y - 2.0, 3.0, h + 4.0), Color(1, 1, 1, b["hit"]))
	Ui.text(c, Vector2(x, y + h + 17.0), gd["name"], 12, Color((gd["name_color"] as Color).lerp(Color.WHITE, 0.4), opened), HORIZONTAL_ALIGNMENT_LEFT, true)
