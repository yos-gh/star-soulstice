class_name Hud
extends Control
## Screen overlay: attack guides (guides.gd), messages, pause and results.
## The gauges are HudGauges, the title is TitleScreen (both drawn underneath
## this); the typeface, colours and parts are Ui.

const CYAN := Ui.CYAN
const GOLD := Ui.GOLD

const Guides := preload("res://scripts/guides.gd")

var game: Game
var font: Font
var gauges: HudGauges
var title: TitleScreen
var guides := Control.new()  # the attack guides, drawn as light: under the gauges
var msg_age := 0.0  # since the message on screen came up
var msg_seen := 0.0  # game.msg_t and game.time when last drawn
var msg_clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = Ui.font()
	# slanted edges need it: polygons have no smoothing of their own
	get_viewport().msaa_2d = Viewport.MSAA_4X
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	guides.material = add
	guides.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guides.show_behind_parent = true
	guides.draw.connect(func() -> void:
		if game.state != Game.State.TITLE:
			Guides.draw(guides, game))
	add_child(guides)
	get_tree().process_frame.connect(guides.queue_redraw)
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
	Guides.tags(self, g)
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
