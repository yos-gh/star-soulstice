class_name TitleScreen
extends Control
## The title: the name over an eclipse (the solstice's sun), the menu on
## slanted slabs, the controls beside it. The stage's world goes on moving
## behind. Drawn with Ui; the letters and the sun have shaders of their own
## (logo, eclipse).

const LOGO_X := 62.0
const LOGO_Y := 238.0  # baseline of the second line
const BIG := 92
const SMALL := 46

var game: Game
var sun: ColorRect
var logo: Control
var sun_mat: ShaderMaterial
var logo_mat: ShaderMaterial
var clock := 0.0
var sel := 0
var sel_t := 9.0  # since the menu cursor moved
var stage := 1
var stage_t := 9.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	sun_mat = ShaderMaterial.new()
	sun_mat.shader = load("res://shaders/eclipse.gdshader")
	sun = ColorRect.new()
	sun.material = sun_mat
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.position = Vector2(430, -130)
	sun.size = Vector2(620, 620)
	add_child(sun)
	logo_mat = ShaderMaterial.new()
	logo_mat.shader = load("res://shaders/logo.gdshader")
	logo = Control.new()
	logo.material = logo_mat
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.draw.connect(_draw_logo)
	add_child(logo)
	var over := Control.new()
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_menu.bind(over))
	add_child(over)


func _process(_delta: float) -> void:
	visible = game.state == Game.State.TITLE
	if not visible:
		return
	var dt := clampf(game.time - clock, 0.0, 0.1)
	clock = game.time
	sel_t += dt
	stage_t += dt
	if game.title_sel != sel:
		sel = game.title_sel
		sel_t = 0.0
	if game.start_stage != stage:
		stage = game.start_stage
		stage_t = 0.0
	var t := game.state_t
	sun_mat.set_shader_parameter("t", game.time)
	sun_mat.set_shader_parameter("open", _ease(t / 1.2))
	logo_mat.set_shader_parameter("top_y", LOGO_Y - BIG * 0.75)
	logo_mat.set_shader_parameter("bottom_y", LOGO_Y)
	logo_mat.set_shader_parameter("open", _ease((t - 0.15) / 0.9))
	logo_mat.set_shader_parameter("shine", fposmod(t - 1.0, 5.0) * 900.0 - 200.0 if t > 1.0 else -1000.0)
	queue_redraw()
	for c in get_children():
		(c as CanvasItem).queue_redraw()


static func _ease(k: float) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)


## Behind everything: the world dimmed, darker under the words, with the
## slant running through the whole screen.
func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(Ui.INK, 0.6))
	var k := _ease(game.state_t / 0.7)
	Ui.slab(self, Rect2(-400.0, sz.y * 0.58, 400.0 + sz.x * 0.46 * k, sz.y * 0.42), Color(Ui.INK, 0.5))
	Ui.slab(self, Rect2(sz.x * 0.46 * k + 8.0, sz.y * 0.58, 3.0, sz.y * 0.42), Color(Ui.CYAN, 0.55 * k))
	Ui.slab(self, Rect2(sz.x * 0.46 * k + 16.0, sz.y * 0.58, 1.0, sz.y * 0.42), Color(Ui.CYAN, 0.3 * k))


func _draw_logo() -> void:
	var f := Ui.font(true)
	for l: Array in [["STAR", SMALL, Vector2(LOGO_X + 44.0, LOGO_Y - BIG * 0.98)], ["SOULSTICE", BIG, Vector2(LOGO_X, LOGO_Y)]]:
		logo.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-Ui.LEAN * 0.5, 1), l[2]))
		logo.draw_string(f, Vector2.ZERO, l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1])


func _draw_menu(c: Control) -> void:
	var sz := size
	var t := game.state_t
	# under the name
	var k := _ease((t - 0.5) / 0.6)
	var y := LOGO_Y + 24.0
	c.draw_line(Vector2(LOGO_X - 14.0, y), Vector2(LOGO_X - 14.0 + 780.0 * k, y), Color(Ui.STEEL, 0.8), 1.0)
	c.draw_line(Vector2(LOGO_X - 14.0, y), Vector2(LOGO_X - 14.0 + 150.0 * k, y), Ui.CYAN, 3.0)
	Ui.hatch(c, Rect2(LOGO_X - 20.0, y + 8.0, 120.0 * k, 10.0), Color(Ui.CYAN, 0.7), game.time * 16.0, 10.0, 4.0)
	Ui.text(c, Vector2(LOGO_X + 122.0, y + 18.0), "PROTOTYPE  /  %d STAGES" % Stages.count(), 11, Color(Ui.ICE, k))
	if game.hi_score > 0:
		Ui.text(c, Vector2(sz.x - 200.0, 32), "HI", 11, Ui.GOLD)
		Ui.digits(c, Vector2(sz.x - 172.0, 33), "%08d" % game.hi_score, 16, Ui.GOLD)
	# menu
	var many := Stages.count() > 1
	var menu := ["GAME START", "VIEWER"]
	for i in menu.size():
		var on := sel == i
		var e := _ease((t - 0.45 - i * 0.12) / 0.45)
		var grow := _ease(sel_t / 0.2) if on else 1.0 - _ease(sel_t / 0.2)
		var r := Rect2(LOGO_X - 30.0 * (1.0 - e) - i * 32.0 + 40.0, sz.y * 0.655 + i * 64.0, 250.0 + 46.0 * grow, 42)
		Ui.slab(c, r, Color(Ui.INK.lerp(Color(0.05, 0.42, 0.58), grow), 0.85 * e))
		if on:
			Ui.hatch(c, r, Color(Ui.CYAN, 0.16 * e), game.time * 30.0, 22.0, 11.0)
			Ui.slab_line(c, r, Color(Ui.CYAN, e), 1.5)
			Ui.slab(c, Rect2(r.position, Vector2(7, r.size.y)), Color(Ui.ICE, e))
			for q in 3:
				Ui.chevron(c, Vector2(r.end.x - 34.0 + q * 11.0, r.get_center().y), Vector2.RIGHT, 7.0, Color(1, 1, 1, e * (0.3 + 0.7 * pow(0.5 + 0.5 * sin(game.time * 7.0 - q * 1.1), 2.0))))
			if sel_t < 0.25:
				Ui.slab(c, r, Color(1, 1, 1, 0.5 * (1.0 - sel_t * 4.0)))
		else:
			Ui.slab_line(c, r, Color(Ui.STEEL, 0.6 * e))
		Ui.text(c, Vector2(r.position.x + 38.0, r.end.y - 14.0), menu[i], 18, Color(Color.WHITE if on else Ui.STEEL.lightened(0.2), e), HORIZONTAL_ALIGNMENT_LEFT, true, true)
	# the stage to start at
	if many:
		var on := sel == 0
		var e := _ease((t - 0.8) / 0.4)
		var o := Vector2(LOGO_X + 58.0, sz.y * 0.605)
		Ui.text(c, o + Vector2(0, 14), "STAGE", 11, Color(Ui.CYAN if on else Ui.STEEL, e))
		for i in Stages.count():
			var r := Rect2(o.x + 72.0 + i * 36.0, o.y, 30, 20)
			var cur := i + 1 == stage
			Ui.slab(c, r, Color(Ui.CYAN if on else Ui.STEEL, e) if cur else Color(Ui.INK, 0.8 * e))
			Ui.slab_line(c, r, Color(Ui.CYAN if on else Ui.STEEL, (1.0 if cur else 0.45) * e))
			if cur and stage_t < 0.3:
				Ui.slab_line(c, r.grow(8.0 * _ease(stage_t / 0.3)), Color(Ui.CYAN, 1.0 - stage_t / 0.3), 2.0)
			Ui.text(c, Vector2(r.get_center().x + 5.0, r.end.y - 5.0), "%d" % (i + 1), 12, Color(Ui.INK if cur else Ui.STEEL, e), HORIZONTAL_ALIGNMENT_CENTER, cur)
	# controls
	var lines := [
		["MOVE", Controls.label("move"), ""],
		["SHOT", Controls.label("shot"), "TAP FAST : POWER x%d    HOLD : AUTO" % int(Player.CONC_MAX_MUL)],
		["SPEAR + HOMING", Controls.label("side"), "ERASES NEARBY BULLETS"],
		["PAUSE", Controls.label("pause"), ""],
	]
	var cy := sz.y * 0.645
	for i in lines.size():
		var l: Array = lines[i]
		var e := _ease((t - 0.7 - i * 0.08) / 0.4)
		var x := sz.x * 0.655 - (cy - sz.y * 0.645) * Ui.LEAN + 24.0 * (1.0 - e)
		Ui.slab(c, Rect2(x - 14.0, cy - 10.0, 4, 11), Color(Ui.CYAN, e))
		Ui.text(c, Vector2(x, cy), l[0], 11, Color(Ui.CYAN, e))
		Ui.text(c, Vector2(sz.x - 36.0, cy), l[1], 11, Color(Ui.ICE, e), HORIZONTAL_ALIGNMENT_RIGHT, true)
		if l[2] != "":
			cy += 18.0
			Ui.text(c, Vector2(sz.x - 36.0, cy), l[2], 10, Color(Ui.STEEL.lightened(0.15), e), HORIZONTAL_ALIGNMENT_RIGHT)
		cy += 28.0
	var keys := "UP / DOWN : SELECT      " + ("LEFT / RIGHT : STAGE      " if many else "") + "%s : DECIDE" % Controls.label("confirm")
	Ui.text(c, Vector2(sz.x - 36.0, sz.y - 22.0), keys, 10, Color(Ui.ICE, 0.7 * k), HORIZONTAL_ALIGNMENT_RIGHT)
