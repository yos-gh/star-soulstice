class_name Ui
extends RefCounted
## The look every overlay shares (HUD, title, attack guides, warnings): one
## wide typeface, a small set of colours, and drawing parts built on one
## slant. Everything is static and draws on the CanvasItem passed in, from
## inside its _draw().
##
## Structure is horizontal: blocks are held together by one level line
## (rule()) and a soft shade (fade()), never by a frame around them.
## The slant is kept for what builds up (the cells of a gauge) and for the
## title: it leans like "/" by LEAN (x per y). Slabs are given as the Rect2
## of their foot: the top edge sits LEAN * height further right.
##
## Lines that must read over the field (guides, markers) go through
## stroke(): a dark casing, a soft halo of their own colour, then the line.

const LEAN := 0.5

# structure
const INK := Color(0.01, 0.03, 0.07)  # panels (use with alpha)
const ICE := Color(0.82, 0.95, 1.0)  # text, main lines, attack guides
const STEEL := Color(0.42, 0.58, 0.7)  # labels, frames, whatever is idle
# state
const CYAN := Color(0.35, 0.88, 1.0)  # ready, selected
const GREEN := Color(0.4, 1.0, 0.62)  # energy
const GOLD := Color(1.0, 0.82, 0.3)  # full, best
# danger
const AMBER := Color(1.0, 0.68, 0.12)
const RED := Color(1.0, 0.22, 0.2)

static var _fonts := {}


## The typeface: Michroma (fonts/OFL.txt). `bold` for headings and numbers.
static func font(bold := false) -> Font:
	if not _fonts.has(bold):
		var f := FontVariation.new()
		f.base_font = load("res://fonts/Michroma-Regular.ttf")
		f.variation_embolden = 0.85 if bold else 0.3
		f.fallbacks = [ThemeDB.fallback_font]
		_fonts[bold] = f
	return _fonts[bold]


static func text_w(s: String, size: int, bold := false) -> float:
	return font(bold).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Text with its baseline at `p`. `align` puts p at the left end, the middle
## or the right end; `slant` leans the letters with the gauges.
static func text(ci: CanvasItem, p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false, slant := false) -> void:
	var f := font(bold)
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		p.x -= text_w(s, size, bold) * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	if slant:
		ci.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-LEAN * 0.5, 1), p))
		p = Vector2.ZERO
	ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(4, size / 5), Color(INK, 0.75 * c.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	if slant:
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## A number in cells of equal width, so it does not jitter as it counts;
## its leading zeros are dim. Returns the width drawn.
static func digits(ci: CanvasItem, p: Vector2, s: String, size: int, c: Color) -> float:
	var f := font(true)
	var w := size * 0.92
	var lead := true
	for i in s.length():
		var ch := s[i]
		if ch != "0" or i == s.length() - 1:
			lead = false
		var at := p + Vector2(w * i + (w - text_w(ch, size, true)) * 0.5, 0)
		ci.draw_string_outline(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(INK, 0.75 * c.a))
		ci.draw_string(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(STEEL, c.a * 0.55) if lead else c)
	return w * s.length()


## The four corners of a slab (see the top): top left, top right, bottom
## right, bottom left.
static func slab_pts(r: Rect2, lean := LEAN) -> PackedVector2Array:
	var k := r.size.y * lean
	return PackedVector2Array([
		r.position + Vector2(k, 0), r.position + Vector2(r.size.x + k, 0),
		r.end, Vector2(r.position.x, r.end.y)])


static func slab(ci: CanvasItem, r: Rect2, c: Color, lean := LEAN) -> void:
	if r.size.x > 0.3 and r.size.y > 0.3:
		ci.draw_colored_polygon(slab_pts(r, lean), c)


static func slab_line(ci: CanvasItem, r: Rect2, c: Color, w := 1.0, lean := LEAN) -> void:
	var p := slab_pts(r, lean)
	p.append(p[0])
	ci.draw_polyline(p, c, w, true)


## Diagonal stripes running through a slab; `phase` in pixels moves them.
static func hatch(ci: CanvasItem, r: Rect2, c: Color, phase := 0.0, gap := 10.0, band := 4.0, lean := LEAN) -> void:
	var x := fposmod(phase, gap) - gap
	while x < r.size.x:
		var a := maxf(x, 0.0)
		var b := minf(x + band, r.size.x)
		if b > a:
			slab(ci, Rect2(r.position.x + a, r.position.y, b - a, r.size.y), c, lean)
		x += gap


## A level line from `p`, `w` long (negative: to the left), solid where it
## starts and fading out toward its end.
static func rule(ci: CanvasItem, p: Vector2, w: float, c: Color, thick := 1.0) -> void:
	var m := p + Vector2(w * 0.55, 0)
	var e := p + Vector2(w, 0)
	var d := Vector2(0, thick)
	var o := Color(c, 0.0)
	ci.draw_polygon(PackedVector2Array([p, m, m + d, p + d]), PackedColorArray([c, c, c, c]))
	ci.draw_polygon(PackedVector2Array([m, e, e + d, m + d]), PackedColorArray([c, o, o, c]))


## A shade over a rectangle, from colour a to colour b: top to bottom, or
## left to right.
static func fade(ci: CanvasItem, r: Rect2, a: Color, b: Color, across := false) -> void:
	var p := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(p, PackedColorArray([a, b, b, a] if across else [a, a, b, b]))


## A line over the field: dark casing, halo in its own colour, core.
static func stroke(ci: CanvasItem, pts: PackedVector2Array, c: Color, w := 2.0, halo := 1.0) -> void:
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, Color(INK, 0.55 * c.a), w + 3.0, true)
	if halo > 0.0:
		ci.draw_polyline(pts, Color(c, 0.16 * c.a * halo), w + 7.0, true)
	ci.draw_polyline(pts, c, w, true)


## Corner brackets with cut corners around a box centred at `at` (`half` =
## half size), turned by `ang`; `l` = the length of their arms.
static func brackets(ci: CanvasItem, at: Vector2, half: Vector2, l: float, c: Color, w := 2.0, ang := 0.0) -> void:
	var cut := l * 0.35
	for k in 4:
		var s := Vector2(1.0 if k % 2 == 0 else -1.0, 1.0 if k < 2 else -1.0)
		var o := half * s
		stroke(ci, PackedVector2Array([
			at + (o - Vector2(s.x * l, 0)).rotated(ang), at + (o - Vector2(s.x * cut, 0)).rotated(ang),
			at + (o - Vector2(0, s.y * cut)).rotated(ang), at + (o - Vector2(0, s.y * l)).rotated(ang)]), c, w)


## One filled chevron with its tip at `tip`, pointing along `dir`.
static func chevron(ci: CanvasItem, tip: Vector2, dir: Vector2, size: float, c: Color, thick := 0.45) -> void:
	var n := Vector2(-dir.y, dir.x) * size
	var b := dir * size
	var t := dir * size * thick * 2.0
	for s: float in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([tip, tip - b + n * s, tip - b + n * s - t, tip - t]), c)
