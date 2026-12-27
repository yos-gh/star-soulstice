extends MeshInstance3D
## Beam guides drawn on the field, in the overlay's look (Ui, guides.gd):
## the warning of anything that runs along a line, for whoever is about to
## fire it. World coordinates, whatever node it hangs on. Each frame:
##   begin(), then any of track / lock / fan / diamond, then finish().
## Light on the field, never a solid line (see guides.gd).
##   track  still following the ship: a fine row of dashes, a glow running
##          along it
##   lock   held still: a lane exactly as wide as what is coming, dashed
##          edges and faint arrowheads, filling from its source as the wait runs out; amber
##          turning red, all white the moment before
##   fan    the sector a beam will sweep, bands running round it
##   diamond  a spot something will come up at, a second one closing on it
## Not a global class: preload it (see marked_strikes.gd).

const Guides := preload("res://scripts/guides.gd")
const HEIGHT := 0.36
const SIGHT_HW := 0.3
const LAST := 0.15  # seconds of white blinking before it goes

static var _mat: ShaderMaterial

var _im := ImmediateMesh.new()
var _open := false


func _init() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/sight.gdshader")
		_mat.render_priority = 2
	mesh = _im
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	top_level = true


func begin() -> void:
	_im.clear_surfaces()
	_open = false


func finish() -> void:
	if _open:
		_im.surface_end()
	_open = false


func track(a: Vector3, b: Vector3, alpha := 0.9) -> void:
	_strip(a, b, SIGHT_HW, Color(Ui.ICE, alpha), 0.0, 0.0)


## `f` of the wait has gone, `left` seconds remain.
func lock(a: Vector3, b: Vector3, hw: float, f: float, left: float, alpha := 1.0) -> void:
	var c := Guides.heat(0.4 + 0.6 * f)
	if left < LAST and int(left * 40.0) % 2 == 0:
		c = Color(1, 1, 1)
	# (the edges sit at 0.9 of the strip's half width)
	_strip(a, b, hw / 0.9, Color(c, alpha), 1.0, Vector2(b.x - a.x, b.z - a.z).length() * ease_out(f))


## The sector from o out to `rim` (points round its far side, the way the
## beam will sweep).
func fan(o: Vector3, rim: PackedVector3Array, f: float, alpha := 1.0) -> void:
	var c := Color(Guides.heat(0.4 + 0.6 * f), alpha)
	var n := rim.size() - 1
	for k in n:
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		_v(o, Vector2(0, (u0 + u1) * 0.5), c, Vector2(2, f))
		_v(rim[k], Vector2(o.distance_to(rim[k]), u0), c, Vector2(2, f))
		_v(rim[k + 1], Vector2(o.distance_to(rim[k + 1]), u1), c, Vector2(2, f))


func diamond(at: Vector3, r: float, f: float) -> void:
	var c := Guides.heat(f)
	_ring(at, r, 0.045, Color(c, 0.45))
	_ring(at, r * lerpf(1.7, 1.0, f * f), 0.035, Color(c, 0.08 + 0.25 * f))


static func ease_out(f: float) -> float:
	return 1.0 - (1.0 - f) * (1.0 - f)


func _ring(at: Vector3, r: float, w: float, c: Color) -> void:
	var p := [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	for i in 4:
		# the corners left open
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % 4]
		_strip(at + a.lerp(b, 0.12), at + a.lerp(b, 0.88), w * 2.0, c, 3.0, 0.0)


func _strip(a: Vector3, b: Vector3, hw: float, c: Color, part: float, filled: float) -> void:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var l := d.length()
	if l < 0.01:
		return
	var s := Vector3(-d.z, 0, d.x) / l * hw
	var u := Vector2(part, filled)
	for q: Array in [[a - s, 0.0, 0.0], [a + s, 0.0, 1.0], [b + s, l, 1.0], [a - s, 0.0, 0.0], [b + s, l, 1.0], [b - s, l, 0.0]]:
		_v(q[0], Vector2(q[1], q[2]), c, u)


func _v(p: Vector3, uv: Vector2, c: Color, uv2: Vector2) -> void:
	if not _open:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_open = true
	_im.surface_set_color(c)
	_im.surface_set_uv(uv)
	_im.surface_set_uv2(uv2)
	_im.surface_add_vertex(Vector3(p.x, HEIGHT, p.z))
