class_name BossAlert
extends Control
## The alert before a boss comes, over the whole screen and under the HUD:
## the edges burn red with the siren, a dark slab opens between two hazard
## tapes, WARNING slams in letter by letter and one short sentence built
## around the boss's name (INFO.alert: the words before and after it) types
## itself below. A mid-boss gets the short form: CAUTION on a thin slab in
## amber, as it is already on its way in. The wash is shaders/alert.gdshader,
## the words are drawn here in the HUD's font. It never pauses play and
## leaves the lower part of the screen, where the ship is, in view.

const MID_T := 2.4  # how long the short form lasts
const OUT := 0.28  # folding away
## the siren (Sfx "warning"): three beats of high and low, then a rest
const BEAT := 0.44
const BEATS := 3
const REST := 0.44

const RED := Color(1.0, 0.16, 0.08)
const AMBER := Color(1.0, 0.62, 0.08)
const YELLOW := Color(1.0, 0.86, 0.22)
const PALE := Color(1.0, 0.95, 0.78)
const INK := Color(0.1, 0.0, 0.0)
const LEAN := 0.2

var game: Game
var on := false
var kind := ""
var mid := false
var t := 0.0
var dur := 5.0
var rounds := 0  # of the siren, sounded
var wash: ColorRect
var mat: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash = ColorRect.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.show_behind_parent = true
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/alert.gdshader")
	wash.material = mat
	add_child(wash)
	visible = false


## Starts the alert for boss `k` (a Bosses kind); it is gone after `secs`.
func open(k: String, secs: float) -> void:
	kind = k
	mid = Bosses.info(k).get("role", "") == "mid"
	dur = secs
	t = 0.0
	rounds = 0
	on = true
	visible = true
	size = get_viewport_rect().size
	wash.size = size
	mat.set_shader_parameter("size", size)
	game.msg_t = 0.0  # (the area's name does not show under it)
	mat.set_shader_parameter("edge", 0.45 if mid else 1.0)
	mat.set_shader_parameter("mid_y", _mid_y())
	mat.set_shader_parameter("half_h", 56.0 if mid else 158.0)
	mat.set_shader_parameter("tape_h", 12.0 if mid else 26.0)
	mat.set_shader_parameter("slab_a", 0.55 if mid else 0.74)  # (a mid-boss comes into a fight going on)
	mat.set_shader_parameter("deep", Color(0.16, 0.06, 0.0) if mid else Color(0.17, 0.0, 0.01))
	mat.set_shader_parameter("hot", Color(1.0, 0.42, 0.05) if mid else RED)
	mat.set_shader_parameter("lit", YELLOW)


func stop() -> void:
	on = false
	visible = false


func tick(dt: float) -> void:
	if not on:
		return
	# the siren sounds at the start of each round of beats that still fits
	var bar := BEAT * BEATS + REST
	if t >= rounds * bar and rounds * bar + BEAT * BEATS <= dur + 0.1:
		rounds += 1
		game.sfx.play("warning")
	t += dt
	if t >= dur:
		stop()
		return
	mat.set_shader_parameter("t", t)
	mat.set_shader_parameter("since", _since())
	mat.set_shader_parameter("beat", _beat())
	mat.set_shader_parameter("slab", _open())
	mat.set_shader_parameter("tape", _ease((t - 0.08) / 0.4))
	wash.color = Color(1, 1, 1, clampf((dur - t) / OUT, 0.0, 1.0))
	queue_redraw()


## Seconds since the last beat of the siren.
func _since() -> float:
	var u := fmod(t, BEAT * BEATS + REST)
	return u - BEAT * mini(int(u / BEAT), BEATS - 1)


func _beat() -> float:
	return exp(-_since() * 5.0)


func _open() -> float:
	return _ease(t / 0.3) * (1.0 - pow(clampf((t - dur + OUT) / OUT, 0.0, 1.0), 2.0))


func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _mid_y() -> float:
	return size.y * (0.3 if mid else 0.42)


# ------------------------------------------------------------ drawing

func _draw() -> void:
	if not on:
		return
	var words: Array = Bosses.info(kind).get("alert", ["", "IS APPROACHING"])
	var who := Bosses.title(kind)
	var y := _mid_y()
	# (the words go just before the slab folds)
	var a := clampf((dur - OUT * 0.5 - t) / 0.15, 0.0, 1.0)
	if mid:
		_word("CAUTION", Vector2(size.x * 0.5, y - 12.0), 50, 400.0, AMBER, a)
		_typed(["%s " % words[0], who, " %s" % words[1]], y + 34.0, 17, 0.2, a, 80.0)
		return
	_rows(y, a)
	_word("WARNING", Vector2(size.x * 0.5, y - 54.0), 128, 800.0, RED, a)
	_typed([words[0]], y + 28.0, 20, 0.7, a)
	_name(who, y + 80.0, 1.15, a)
	_typed([words[1]], y + 131.0, 20, 1.65, a)


## What is drawn next is centred on `c`, stretched sideways by `sx`
## and leaning: sets the transform for it (the caller resets it).
func _lean(c: Vector2, sx: float, k := 1.0) -> void:
	draw_set_transform_matrix(Transform2D(Vector2(sx * k, 0), Vector2(-LEAN * k, k), c))


func _width(s: String, fs: int) -> float:
	return game.hud.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Half the height of a capital: from the middle of a line to its baseline.
func _drop(fs: int) -> float:
	return game.hud.font.get_ascent(fs) * 0.37


## The big word, `w` pixels wide: the letters slam in one after another from
## twice their size, then flare with the siren and throw off an echo.
func _word(s: String, c: Vector2, fs: int, w: float, col: Color, a: float) -> void:
	var font := game.hud.font
	var gap := fs * 0.06
	var natural := _width(s, fs) + gap * (s.length() - 1)
	var sx := w / natural
	var b := _beat()
	var x := -natural * 0.5
	var base := Vector2(0, _drop(fs))
	var line := maxi(4, int(fs * 0.1))
	for i in s.length():
		var cw := _width(s[i], fs)
		var u := (t - 0.12 - i * 0.05) / 0.2
		if u > 0.0:
			var k := 1.0 + 1.3 * (1.0 - _ease(u))
			var la := a * clampf(u * 2.0, 0.0, 1.0)
			var at := c + Vector2((x + cw * 0.5) * sx, 0)
			var p := base - Vector2(cw * 0.5, 0)
			_lean(at, sx, k)
			draw_string_outline(font, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, line * 3, Color(col, la * (0.16 + 0.3 * b)))
			draw_string_outline(font, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, line, Color(INK, la))
			draw_string(font, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lerp(YELLOW, 0.25 + 0.75 * b), la))
			# white while it lands
			if u < 1.6:
				draw_string(font, p, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 0.9, la * clampf(1.6 - u, 0.0, 1.0)))
		x += cw + gap
	# the echo: the whole word swelling and fading on each beat
	var e := _since() / 0.4
	if t > 0.7 and e < 1.0:
		_lean(c, sx * (1.0 + 0.1 * _ease(e)), 1.0 + 0.28 * _ease(e))
		x = -natural * 0.5
		for i in s.length():
			draw_string_outline(font, base + Vector2(x, 0), s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(YELLOW, a * 0.4 * (1.0 - e)))
			x += _width(s[i], fs) + gap
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Rows of the word running past above and below the slab, faint.
func _rows(y: float, a: float) -> void:
	var font := game.hud.font
	var fs := 44
	var s := "WARNING  //  "
	var sx := 1.5
	var w := _width(s, fs) * sx
	var f := a * _ease((t - 0.25) / 0.5) * (0.2 + 0.25 * _beat())
	for r: Array in [[y - 224.0, 1.0], [y + 224.0, -1.0]]:
		var x := fposmod(t * 130.0 * float(r[1]), w) - w
		while x < size.x:
			_lean(Vector2(x, float(r[0])), sx)
			draw_string_outline(font, Vector2(0, _drop(fs)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(RED.lerp(AMBER, 0.4), f))
			x += w
	draw_set_transform_matrix(Transform2D.IDENTITY)


## A line of words typed out from `t0`, the second part (a name) in yellow.
func _typed(parts: Array, y: float, fs: int, t0: float, a: float, rate := 48.0) -> void:
	var font := game.hud.font
	var sx := 1.2
	var all := "".join(parts)
	var n := int((t - t0) * rate)
	if n <= 0:
		return
	sx = minf(sx, (size.x - 60.0) / _width(all, fs))
	_lean(Vector2(size.x * 0.5, y), sx)
	var x := -_width(all, fs) * 0.5
	for i in parts.size():
		var s := str(parts[i]).left(n)
		var p := Vector2(x, _drop(fs))
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(INK, a * 0.9))
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(YELLOW if i == 1 else PALE, a))
		x += _width(s, fs)
		n -= str(parts[i]).length()
		if n < 0:
			break
	if n < 0:
		draw_rect(Rect2(x + 3.0, -fs * 0.4, fs * 0.5, fs * 0.8), Color(YELLOW, a))
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The boss's name: a leaning yellow plate runs out from the middle, the
## name in it dark; chevrons beside it point inward, stepping with the time.
func _name(s: String, y: float, t0: float, a: float) -> void:
	var u := _ease((t - t0) / 0.25)
	if u <= 0.0:
		return
	var font := game.hud.font
	var fs := 44
	var sx := minf(1.35, 620.0 / _width(s, fs))
	var hw := (_width(s, fs) * sx * 0.5 + 26.0) * u
	var c := Vector2(size.x * 0.5, y)
	var b := _beat()
	_lean(c, 1.0)
	draw_rect(Rect2(-hw, -25.0, hw * 2.0, 50.0), Color(YELLOW.lerp(Color(1, 1, 0.85), 0.5 * b), a))
	draw_rect(Rect2(-hw - 12.0, -25.0, 5.0, 50.0), Color(RED, a))
	draw_rect(Rect2(hw + 7.0, -25.0, 5.0, 50.0), Color(RED, a))
	for k in 3:
		var lit := 1.0 if int(t * 9.0) % 3 == 2 - k else 0.3
		var x := hw + 26.0 + k * 20.0
		for side: float in [-1.0, 1.0]:
			draw_polyline(PackedVector2Array([Vector2(side * (x + 11.0), -13.0), Vector2(side * x, 0), Vector2(side * (x + 11.0), 13.0)]), Color(AMBER, a * u * lit), 5.0)
	if u > 0.92:
		_lean(c, sx)
		draw_string(font, Vector2(-_width(s, fs) * 0.5, _drop(fs)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, a))
	draw_set_transform_matrix(Transform2D.IDENTITY)
