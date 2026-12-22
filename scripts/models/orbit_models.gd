class_name OrbitModels
extends Models
## What hangs in orbit under stage 1 (streamed by Strata): the fortress's
## lower decks, towers, docks, habitat wheels and guide rails, and the ice
## and wreckage of the debris belt. Big voxels, seen far below and blurred,
## so they are built for their silhouette and their depth: stacked decks at
## very different heights (the perspective slides the tall parts over the
## low ones as they pass), lit windows down the sides. They use their own
## materials: grey steel sinking into the dark with depth
## (cloud.gdshader), and lamps that run and blink (orbit_glow.gdshader).

const NAMES := ["orbit_rail", "orbit_deck_a", "orbit_deck_b", "orbit_dock", "orbit_wheel", "orbit_wreck_a", "orbit_wreck_b", "orbit_ice_a", "orbit_ice_b", "orbit_ice_c"]

const PLATE := Color(0.46, 0.46, 0.45)
const PLATE_L := Color(0.55, 0.545, 0.53)
const PLATE_D := Color(0.36, 0.36, 0.36)
const SHADE := Color(0.26, 0.26, 0.26)
const PIT := Color(0.17, 0.17, 0.17)
const BRASS := Color(0.48, 0.42, 0.32)
const ICE := Color(0.5, 0.5, 0.49)
const ICE_D := Color(0.36, 0.36, 0.36)
# lamps: alpha is the kind (see orbit_glow.gdshader)
const WINDOW := Color(0.74, 0.74, 0.52)
const GUIDE := Color(0.48, 0.66, 0.4, 0.5)
const BEACON := Color(0.75, 0.55, 1.0, 0.25)

static var _mat: ShaderMaterial
static var _glow: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/cloud.gdshader")
		_mat.set_shader_parameter("near_y", -6.0)
		_mat.set_shader_parameter("far_y", -56.0)
		_mat.set_shader_parameter("haze_max", 0.8)
		_mat.set_shader_parameter("dim", 0.44)
	return _mat


static func glow_material() -> ShaderMaterial:
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = load("res://shaders/orbit_glow.gdshader")
	return _glow


static func make(name: String) -> ArrayMesh:
	match name:
		"orbit_rail":
			return _rail()
		"orbit_deck_a":
			return _deck(31, 46, 34, 13)
		"orbit_deck_b":
			return _deck(58, 30, 44, 11)
		"orbit_dock":
			return _dock()
		"orbit_wheel":
			return _wheel()
		"orbit_wreck_a":
			return _wreck(5, 20, 14)
		"orbit_wreck_b":
			return _wreck(12, 14, 18)
		"orbit_ice_a":
			return _ice(3, 5.0, 3.6, 4.2)
		"orbit_ice_b":
			return _ice(8, 3.6, 3.0, 5.0)
		"orbit_ice_c":
			return _ice(14, 6.5, 4.4, 5.6)
	return null


static func _finish(v: Vox, unit: float, origin: Vector3) -> ArrayMesh:
	var m := v.mesh(unit, origin)
	for i in m.get_surface_count():
		m.surface_set_material(i, glow_material() if m.surface_get_material(i) == Vox.glow_mat else material())
	return m


## One length of guide rail (32 units, laid end to end down the screen):
## two girders on cross ties, a lit slot between them.
static func _rail() -> ArrayMesh:
	var v := Vox.new(12, 6, 40)
	v.fill(-5, 2, -20, -4, 4, 19, PLATE)
	v.fill(3, 2, -20, 4, 4, 19, PLATE)
	for z in range(-20, 20):
		if posmod(z, 5) == 0:
			v.fill(-5, 0, z, 4, 1, z, SHADE)
		if posmod(z, 10) == 5:
			v.fill(-6, 1, z, -6, 3, z + 1, BRASS)
			v.fill(5, 1, z, 5, 3, z + 1, BRASS)
	v.fill(-1, 1, -20, 0, 1, 19, PIT)
	v.fill(-1, 2, -20, 0, 2, 19, GUIDE, true)
	return _finish(v, 0.8, Vector3(0, 4, 0))


## A lower deck: blocks of very different heights on one slab, the edges
## bevelled, a lit trench down the middle, windows down the sides, masts.
static func _deck(seed: int, w: int, d: int, blocks: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var sy := 26
	var v := Vox.new(w, sy, d)
	v.jitter = 0.05
	var hw := w / 2
	var hd := d / 2
	# the slab, its corners cut
	for z in range(-hd, hd):
		for x in range(-hw, hw):
			var ax := mini(x + hw, hw - 1 - x)
			var az := mini(z + hd, hd - 1 - z)
			if ax + az < 6:
				continue
			var edge := mini(ax, az) < 2 or ax + az < 8
			v.fill(x, 0 if not edge else 1, z, x, 3 if not edge else 2, z, SHADE)
			v.put(x, 3 if not edge else 2, z, PLATE_D if posmod(x, 7) != 0 and posmod(z, 7) != 0 else SHADE)
			if edge and (x + z) % 6 == 0:
				v.put(x, 1, z, WINDOW, true)
	# the blocks
	for i in blocks:
		var bw := r.randi_range(4, 9)
		var bd := r.randi_range(4, 10)
		var bh := r.randi_range(3, 8) if i % 4 != 0 else r.randi_range(11, 17)
		if bh > 8:
			bw = mini(bw, 6)
			bd = mini(bd, 6)
		var x0 := r.randi_range(-hw + 5, hw - 5 - bw)
		var z0 := r.randi_range(-hd + 5, hd - 5 - bd)
		if x0 < 3 and x0 + bw > -3:
			x0 = 3 if r.randf() < 0.5 else -3 - bw
		var c: Color = [PLATE, PLATE_L, PLATE_D][r.randi_range(0, 2)]
		v.fill(x0, 4, z0, x0 + bw - 1, 3 + bh, z0 + bd - 1, c)
		# floors of windows down the near and right sides
		for y in range(6, 3 + bh, 3):
			for x in range(x0, x0 + bw):
				if r.randf() < 0.45:
					v.put(x, y, z0 + bd - 1, WINDOW, true)
			for z in range(z0, z0 + bd):
				if r.randf() < 0.3:
					v.put(x0 if x0 > 0 else x0 + bw - 1, y, z, WINDOW, true)
		# a stepped top
		if bw > 5 and bd > 5:
			v.fill(x0 + 1, 4 + bh, z0 + 1, x0 + bw - 3, 4 + bh, z0 + bd - 3, PLATE_L)
		if bh > 8:
			v.fill(x0 + bw / 2, 4 + bh, z0 + bd / 2, x0 + bw / 2, 7 + bh, z0 + bd / 2, SHADE)
			v.put(x0 + bw / 2, 8 + bh, z0 + bd / 2, BEACON, true)
	# the trench
	v.clear_box(-2, 2, -hd, 1, 3, hd - 1)
	v.fill(-2, 1, -hd + 2, 1, 1, hd - 3, PIT)
	v.fill(-1, 2, -hd + 2, 0, 2, hd - 3, GUIDE, true)
	return _finish(v, 0.85, Vector3(0, 12, 0))


## A dock: a spine with arms out to both sides and a freighter in a berth.
static func _dock() -> ArrayMesh:
	var v := Vox.new(52, 12, 48)
	v.fill(-3, 1, -24, 2, 6, 23, PLATE_D)
	v.fill(-2, 7, -22, 1, 7, 21, PLATE)
	for z in range(-22, 22, 4):
		v.put(-4, 4, z, WINDOW, true)
		v.put(3, 4, z, WINDOW, true)
	v.fill(-1, 8, -22, 0, 8, 21, GUIDE, true)
	for z: int in [-20, -4, 12]:
		for s in [-1, 1]:
			var x1: int = 23 if s > 0 else -24
			v.fill(3 * s, 2, z, x1, 4, z + 3, PLATE)
			v.fill(3 * s, 5, z + 1, x1, 5, z + 2, SHADE)
			v.fill(x1 - 1, 1, z - 1, x1 + 1, 6, z + 4, BRASS)
			v.put(x1, 7, z + 1, BEACON, true)
	# the freighter: a bow, a row of holds, the engine block
	for k in 4:
		v.fill(9, 3, -15 + k * 3 - 1, 16, 8, -15 + k * 3, PLATE_L if k % 2 == 0 else BRASS)
	v.fill(10, 3, -16, 15, 6, -4, PLATE_D)
	# a second one half in its berth on the other side
	v.fill(-17, 2, 2, -11, 6, 10, PLATE_L)
	v.fill(-16, 7, 3, -12, 8, 6, PLATE)
	v.fill(-15, 5, 11, -13, 5, 11, WINDOW, true)
	return _finish(v, 0.85, Vector3(0, 6, 0))


## A habitat wheel: a rim of lit cabins on four spokes round a hub.
static func _wheel() -> ArrayMesh:
	var v := Vox.new(52, 10, 52)
	for z in range(-26, 26):
		for x in range(-26, 26):
			var d := Vector2(x + 0.5, z + 0.5)
			var l := d.length()
			if l > 19.5 and l < 25.0:
				var side := l < 20.5 or l > 24.0
				var a := posmod(int(floor(atan2(d.y, d.x) * 32.0 / PI)), 8)
				v.fill(x, 2, z, x, 5 if side else 6, z, PLATE if a < 4 else PLATE_L)
				if side and a % 2 == 1:
					v.put(x, 4, z, WINDOW, true)
				if not side and a == 0:
					v.put(x, 7, z, BRASS)
			elif l < 5.0:
				v.fill(x, 1, z, x, 7 if l < 3.4 else 5, z, PLATE_D if l > 3.4 else PLATE_L)
			elif l <= 19.5 and (absf(d.x) < 1.6 or absf(d.y) < 1.6):
				v.fill(x, 3, z, x, 4, z, SHADE)
	v.fill(-1, 8, -1, 0, 8, 0, BEACON, true)
	return _finish(v, 0.8, Vector3(0, 4, 0))


## A piece torn off a hull: broken plating over bare frames.
static func _wreck(seed: int, w: int, d: int) -> ArrayMesh:
	var v := Vox.new(w, 8, d)
	v.jitter = 0.07
	for z in range(-d / 2, d / 2):
		for x in range(-w / 2, w / 2):
			var e := Vector2((x + 0.5) / (w * 0.5), (z + 0.5) / (d * 0.5)).length()
			var n := Vox._hash(x >> 1, seed, z >> 1)
			if e + n * 0.55 > 1.15:
				continue
			var rib := posmod(x, 5) == 0 or posmod(z, 5) == 0
			if rib:
				v.fill(x, 1, z, x, 4, z, SHADE)
			if n > 0.22:
				v.put(x, 4, z, PLATE if n > 0.6 else PLATE_D)
				if n > 0.72:
					v.fill(x, 5, z, x, 6, z, PLATE_L if n < 0.9 else BRASS)
	return _finish(v, 0.42, Vector3(0, 3, 0))


## A chunk of dirty ice: an uneven lump with flat broken faces.
static func _ice(seed: int, rx: float, ry: float, rz: float) -> ArrayMesh:
	var X := int(ceil(rx)) + 1
	var Y := int(ceil(ry)) + 1
	var Z := int(ceil(rz)) + 1
	var v := Vox.new(X * 2, Y * 2, Z * 2)
	v.jitter = 0.08
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var cuts: Array = []
	for i in 5:
		var a := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized()
		cuts.append([a, r.randf_range(0.6, 0.85)])
	for z in range(-Z, Z):
		for y in Y * 2:
			for x in range(-X, X):
				var p := Vector3((x + 0.5) / rx, (y + 0.5 - Y) / ry, (z + 0.5) / rz)
				var inside := p.length() < 1.0
				for c: Array in cuts:
					inside = inside and p.dot(c[0]) < c[1]
				if inside:
					v.put(x, y, z, ICE if Vox._hash(x >> 1, y >> 1, z >> 1) > 0.35 else ICE_D)
	return _finish(v, 0.3, Vector3(0, Y, 0))
