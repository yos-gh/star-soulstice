class_name Backdrop
extends Node3D
## The scenery far below the ground: a nebula, a ringed planet, star layers
## and a deep layer of colossal structures (blurred by depth of field).
## Perspective gives the parallax for free. Built from a stage's `backdrop`
## dictionary (every entry optional):
##   nebula  {y, size}                              shaders/space.gdshader
##   planet  {x, y, screen_y, radius, rotation, ring}  ring = ring plane size (0 = none)
##   stars   [[height, count, size], ...]
##   deep    {y, meshes: [model names], count}       far-below blocks, cycling
##   rocks   {y: [near, far], count, meshes, size: [min, max], seed}  rocks of
##           an asteroid belt tumbling between the ground and the deep
##           layer, at depths spread from near to far (stage 3)
##   tunnel  {styles: {area: style}, first, seed}    a tunnel close below
##           (see Tunnel); its style follows the stage's area (set_area)
##   sky     {y, size, from: {area: level}, to: {area: level}, rate, rates,
##           clouds: {count, meshes, far: [y, y], near: [y, y], seed}}
##           a planet's atmosphere below (stage 4 diving into it): a plane at
##           y (shaders/sky.gdshader) and cloud banks above it. `level` says
##           how far down the stage is: 0 in space (the plane is clear and
##           the stars show), the haze and a cloud sea far below, from 0.7
##           the deck breaking up over the surface, 1.4 low over it. Each
##           area eases the level toward its `to` at `rate` a second (or its
##           own in `rates`; starting an area at once, as a stage start or
##           the viewer does, puts it at its `from`); the plane's features
##           grow and quicken and the cloud banks rise from `far` to `near`
##           as it comes down (out from level 0.22 to 1.02, not in an area
##           that goes lower than that, nor in a base)
##   globe   {radius, top: [near, far], shift, from: {area: p}, to: {area: p},
##           rate, rates}  a rocky planet right under the stage (stage 5),
##           shaders/moon.gdshader. `p` says how far the ship has climbed
##           away from it: 0 = its surface just under the ground (the
##           stage's surface segments cover it), 1 = gone below the bottom
##           edge. As p goes up its top sinks from `near` to `far` under the
##           plane and it slides back `shift` (down the screen): its far
##           edge (the horizon, the planet's limb) comes in at the top of the
##           screen and passes down and out at the bottom, space behind it.
##           It turns with the scroll (its surface keeps pace with the
##           ground it takes over from). Each area eases p toward its `to`.
##           Keep `far` shallow enough that the limb stays above the star
##           layers (they must stay behind it).
##   warp    {y, from: {area: w}, to: {area: w}, rate, speed,
##           streaks: [[height, count, width], ...]}  warp space (stage 5's
##           last boss): `w` 0 = normal space, 1 = full warp. A plane at y
##           over the nebula (shaders/warp.gdshader: space bent into a
##           funnel toward a point past the top of the screen, streaks of
##           light and coloured clouds running out of it) fades in with w,
##           and layers of stars streak down the screen (shaders/streak:
##           trails behind their heads), faster and longer as w grows,
##           while the ordinary stars fade out. Each area eases w toward
##           its `to` (an area started at once takes its `from`).
##   giant   {radius, y, at: {area: [screen x, screen y]}, light: {area:
##           Vector3}, ease}  a gas giant right below (stage 1),
##           shaders/giant.gdshader: a sphere whose centre lies at height y
##           under that point of the 960 x 720 screen. Its cloud bands run
##           past with the scroll (as fast as something at that depth
##           would), and from area to area it glides to its next place
##           (`ease` = about how many seconds that takes) while the light
##           comes round to the area's, so its edge sweeps over the screen
##   strata  [layers of structures and debris streaming past, each at its
##           own depth and in its own areas]: see Strata
##   veils   [[height, amount, grain, rate], ...]  sheets of drifting dust
##           between the layers (shaders/veil.gdshader), running at `rate`
##           times the scroll
##   dust    [[height, count, width, length, rate, light], ...]  specks
##           rushing past (shaders/streak.gdshader), `rate` times as fast as
##           the scroll, drawn out to `length` units at the normal scroll
##   ground  {untint, dim, desat, contrast, haze_amt, t_dim, t_contrast, t_haze_amt}
##           how the stage's ground (and, with t_, its tiles) differs from
##           the palette's: factors on the palette's own values;
##           `untint` (0 to 1) takes that share of the palette's tint away
## Palette sets the colours of the nebula, planet, ring, giant, sky and warp.

var game: Game
var config := {}
var built := false

var nebula_mat: ShaderMaterial
var planet_mat: ShaderMaterial
var ring_mat: ShaderMaterial
var planet: Node3D
var star_layers: Array = []  # {mm: MultiMesh, pos: PackedVector3Array, rect: Rect2, size}
var star_rng := RandomNumberGenerator.new()  # (never the global one: the scenery must not shift the game's own random draws)
var deep: Array[MeshInstance3D] = []
var deep_rect := Rect2()
var belt: Array = []  # {m, a, b, spin}: the rocks layer
var belt_rng := RandomNumberGenerator.new()
var tunnel: Tunnel
var scroll_total := 0.0
var sky_mat: ShaderMaterial
var sky := {}  # the sky config (see above)
var level := 0.0
var level_to := 0.0
var level_rate := 0.02  # the area's (sky.rates, else sky.rate)
var sky_off := Vector2.ZERO
var clouds: Array = []  # {m, far, near}
var cloud_rng := RandomNumberGenerator.new()
var globe: MeshInstance3D
var globe_cfg := {}
var globe_p := 0.0
var globe_to := 0.0
var globe_rate := 0.05
var globe_spin := 0.0
var warp_mat: ShaderMaterial
var warp_cfg := {}
var warp_w := 0.0
var warp_to := 0.0
var warp_rate := 0.4
var warp_flow := 0.0
var streaks: Array = []  # {mm, pos: PackedVector3Array, rect: Rect2, width}
var warp_rng := RandomNumberGenerator.new()
var giant: Node3D
var giant_cfg := {}
var giant_mat: ShaderMaterial
var air_mat: ShaderMaterial
var giant_at := Vector2.ZERO  # its centre on the screen, now
var giant_vel := Vector2.ZERO
var giant_to := Vector2.ZERO
var giant_light := Vector3.UP
var giant_light_to := Vector3.UP
var giant_flow := 0.0
var strata: Strata
var veils: Array = []  # {mat, rate, off}
var dust: Array = []  # {mm, pos: PackedVector3Array, rect: Rect2, width, len, rate}
var clock := 0.0  # seconds the scenery has run
var lamp_run := 0.0  # how far the guide lights have run


## Builds the scenery for `cfg` (does nothing if it is already showing).
func use(cfg: Dictionary) -> void:
	if built and cfg == config:
		return
	for c in get_children():
		c.queue_free()
	nebula_mat = null
	planet_mat = null
	ring_mat = null
	planet = null
	star_layers.clear()
	star_rng.seed = 11
	deep.clear()
	belt.clear()
	tunnel = null
	sky_mat = null
	sky = {}
	clouds.clear()
	globe = null
	globe_cfg = {}
	globe_p = 0.0
	globe_to = 0.0
	globe_spin = 0.0
	warp_mat = null
	warp_cfg = {}
	warp_w = 0.0
	warp_to = 0.0
	warp_flow = 0.0
	streaks.clear()
	giant = null
	giant_cfg = {}
	giant_mat = null
	air_mat = null
	giant_flow = 0.0
	strata = null
	veils.clear()
	dust.clear()
	level = 0.0
	level_to = 0.0
	sky_off = Vector2.ZERO
	config = cfg
	built = true
	build(cfg)
	if game.env != null:
		Palette.apply(game, Palette.current)


func build(cfg: Dictionary) -> void:
	if cfg.has("nebula"):
		var nb: Dictionary = cfg["nebula"]
		var ny: float = nb.get("y", -240.0)
		var neb := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		var ns: float = nb.get("size", 760.0)
		pm.size = Vector2(ns, ns)
		nebula_mat = ShaderMaterial.new()
		nebula_mat.shader = load("res://shaders/space.gdshader")
		nebula_mat.render_priority = -10
		pm.material = nebula_mat
		neb.mesh = pm
		neb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		neb.position = Vector3(0, ny, game.screen_to_y(Vector2(480, 360), ny).z)
		add_child(neb)
	if cfg.has("planet"):
		var pc: Dictionary = cfg["planet"]
		planet = Node3D.new()
		var body := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var r: float = pc.get("radius", 30.0)
		sp.radius = r
		sp.height = r * 2.0
		sp.radial_segments = 96
		sp.rings = 48
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/planet.gdshader")
		planet_mat = mat
		sp.material = mat
		body.mesh = sp
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		planet.add_child(body)
		var rs: float = pc.get("ring", 0.0)
		if rs > 0.0:
			var ring := MeshInstance3D.new()
			var rp := PlaneMesh.new()
			rp.size = Vector2(rs, rs)
			var rmat := ShaderMaterial.new()
			rmat.shader = load("res://shaders/ring.gdshader")
			ring_mat = rmat
			rp.material = rmat
			ring.mesh = rp
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			planet.add_child(ring)
		var py: float = pc.get("y", -150.0)
		planet.position = Vector3(pc.get("x", 0.0), py, game.screen_to_y(Vector2(480, pc.get("screen_y", 220.0)), py).z)
		planet.rotation = pc.get("rotation", Vector3.ZERO)
		add_child(planet)
	if cfg.has("stars"):
		var amat := ShaderMaterial.new()
		amat.shader = load("res://shaders/additive.gdshader")
		amat.render_priority = -5
		for layer: Array in cfg["stars"]:
			var y: float = layer[0]
			var count: int = layer[1]
			var size: float = layer[2]
			var a := game.screen_to_y(Vector2(-40, -40), y)
			var b := game.screen_to_y(Vector2(1000, 760), y)
			var rect := Rect2(a.x, a.z, b.x - a.x, b.z - a.z)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			var q := QuadMesh.new()
			q.material = amat
			mm.mesh = q
			mm.instance_count = count
			var pos := PackedVector3Array()
			for i in count:
				var p := Vector3(rect.position.x + star_rng.randf() * rect.size.x, y, rect.position.y + star_rng.randf() * rect.size.y)
				pos.push_back(p)
				var s := size * (star_rng.randf_range(0.6, 1.2) if star_rng.randf() < 0.92 else 2.2)
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))
				var tint := Color(0.75, 0.85, 1.0) if star_rng.randf() < 0.7 else Color(1.0, 0.85, 0.7)
				mm.set_instance_color(i, tint * star_rng.randf_range(0.4, 1.0))
				mm.set_instance_custom_data(i, Color(0, 0, star_rng.randf(), 0))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(rect.position.x - 5, y - 5, rect.position.y - 5), Vector3(rect.size.x + 10, 10, rect.size.y + 10))
			add_child(mi)
			star_layers.append({"mm": mm, "pos": pos, "rect": rect, "size": size})
	if cfg.has("deep"):
		var dc: Dictionary = cfg["deep"]
		var dy: float = dc.get("y", -55.0)
		var meshes: Array = dc.get("meshes", [])
		var a2 := game.screen_to_y(Vector2(-100, -160), dy)
		var b2 := game.screen_to_y(Vector2(1060, 880), dy)
		deep_rect = Rect2(a2.x, a2.z, b2.x - a2.x, b2.z - a2.z)
		var count: int = dc.get("count", 4)
		for i in count:
			if meshes.is_empty():
				break
			var m := MeshInstance3D.new()
			m.mesh = Vox.get_mesh(meshes[i % meshes.size()])
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = Vector3(deep_rect.position.x + deep_rect.size.x * (0.25 + 0.5 * (i % 2)), dy - (i % 2) * 8.0, deep_rect.position.y + deep_rect.size.y * i / float(count))
			add_child(m)
			deep.append(m)
	if cfg.has("rocks"):
		var rc: Dictionary = cfg["rocks"]
		belt_rng.seed = int(rc.get("seed", 3))
		var ys: Array = rc.get("y", [-12.0, -36.0])
		var meshes: Array = rc.get("meshes", [])
		var sz: Array = rc.get("size", [0.7, 1.4])
		var count: int = rc.get("count", 16)
		for i in count:
			if meshes.is_empty():
				break
			var y := lerpf(float(ys[0]), float(ys[1]), float(i) / maxf(count - 1.0, 1.0))
			var a := game.screen_to_y(Vector2(-160, -220), y)
			var b := game.screen_to_y(Vector2(1120, 940), y)
			var m := MeshInstance3D.new()
			m.mesh = Vox.get_mesh(meshes[i % meshes.size()])
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.scale = Vector3.ONE * belt_rng.randf_range(float(sz[0]), float(sz[1]))
			m.position = Vector3(belt_rng.randf_range(a.x, b.x), y, belt_rng.randf_range(a.z, b.z))
			m.rotation = Vector3(belt_rng.randf() * TAU, belt_rng.randf() * TAU, 0)
			add_child(m)
			belt.append({"m": m, "a": a, "b": b, "spin": Vector3(belt_rng.randf_range(-0.25, 0.25), belt_rng.randf_range(-0.3, 0.3), 0)})
	if cfg.has("giant"):
		_build_giant(cfg["giant"])
	if cfg.has("strata"):
		strata = Strata.new()
		strata.game = game
		add_child(strata)
		strata.build(cfg["strata"])
	for vc: Array in cfg.get("veils", []):
		_build_veil(vc)
	for dc: Array in cfg.get("dust", []):
		_build_dust(dc)
	if cfg.has("globe"):
		_build_globe(cfg["globe"])
	if cfg.has("warp"):
		_build_warp(cfg["warp"])
	if cfg.has("sky"):
		_build_sky(cfg["sky"])
	if cfg.has("tunnel"):
		tunnel = Tunnel.new()
		tunnel.game = game
		add_child(tunnel)
		tunnel.build(cfg["tunnel"])


func _build_sky(sc: Dictionary) -> void:
	sky = sc
	var y: float = sc.get("y", -60.0)
	var sz: float = sc.get("size", 900.0)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(sz, sz)
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.render_priority = -4  # over the stars (-5)
	sky_mat.set_shader_parameter("size", sz)
	pm.material = sky_mat
	plane.mesh = pm
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plane.position = Vector3(0, y, game.screen_to_y(Vector2(480, 360), y).z)
	add_child(plane)
	var cc: Dictionary = sc.get("clouds", {})
	cloud_rng.seed = int(cc.get("seed", 5))
	var meshes: Array = cc.get("meshes", [])
	var count: int = cc.get("count", 0)
	var far: Array = cc.get("far", [-48.0, -62.0])
	var near: Array = cc.get("near", [-8.0, -30.0])
	for i in count:
		if meshes.is_empty():
			break
		var f := float(i) / maxf(count - 1.0, 1.0)
		var c := {"far": lerpf(float(far[0]), float(far[1]), f), "near": lerpf(float(near[0]), float(near[1]), f)}
		var m := MeshInstance3D.new()
		m.mesh = Vox.get_mesh(meshes[i % meshes.size()])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.y = cloud_rng.randf() * TAU
		m.scale = Vector3.ONE * cloud_rng.randf_range(0.8, 1.25)
		m.visible = false
		add_child(m)
		c["m"] = m
		c["on"] = false
		clouds.append(c)
	_place_clouds()
	_sky_view(0.0, 0.0)


## The gas giant (see the comment at the top): the sphere and, a little
## larger round it, the glow of its air.
const AIR := 1.06


func _build_giant(gc: Dictionary) -> void:
	giant_cfg = gc
	var r: float = gc.get("radius", 90.0)
	giant = Node3D.new()
	add_child(giant)
	giant_mat = ShaderMaterial.new()
	giant_mat.shader = load("res://shaders/giant.gdshader")
	air_mat = ShaderMaterial.new()
	air_mat.shader = load("res://shaders/atmosphere.gdshader")
	air_mat.set_shader_parameter("edge", sqrt(1.0 - 1.0 / (AIR * AIR)))
	for k in 2:
		var sp := SphereMesh.new()
		sp.radius = r * (1.0 if k == 0 else AIR)
		sp.height = sp.radius * 2.0
		sp.radial_segments = 160
		sp.rings = 80
		sp.material = giant_mat if k == 0 else air_mat
		var m := MeshInstance3D.new()
		m.mesh = sp
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		giant.add_child(m)
	_giant_area(gc.get("at", {}).keys()[0], true)


func _giant_area(a: String, now: bool) -> void:
	var at: Dictionary = giant_cfg.get("at", {})
	if at.has(a):
		giant_to = Vector2(at[a][0], at[a][1])
	giant_light_to = ((giant_cfg.get("light", {}) as Dictionary).get(a, giant_light_to) as Vector3).normalized()
	if now:
		giant_at = giant_to
		giant_vel = Vector2.ZERO
		giant_light = giant_light_to
		_giant_view(0.0, 0.0)


## The giant after `dt` of the scroll at `speed`: it glides toward its place
## (a critically damped spring: it never starts or stops short), the light
## comes round, the clouds run past.
func _giant_view(dt: float, speed: float) -> void:
	if giant == null:
		return
	var w := 4.0 / float(giant_cfg.get("ease", 14.0))
	giant_vel += ((giant_to - giant_at) * w * w - giant_vel * 2.0 * w) * dt
	giant_at += giant_vel * dt
	giant_light = giant_light.lerp(giant_light_to, 1.0 - exp(-dt * w)).normalized()
	var r: float = giant_cfg.get("radius", 90.0)
	var y: float = giant_cfg.get("y", -150.0)
	# (from the resting camera, not through screen_to_y: the camera shakes,
	# and the viewer's moves about)
	var f := (giant_at - Vector2(480, 360)) / 360.0 * tan(deg_to_rad(Game.CAM_FOV * 0.5))
	var pitch := deg_to_rad(Game.CAM_PITCH)
	var fwd := Vector3(0, -sin(pitch), -cos(pitch))
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var d := fwd + Vector3.RIGHT * f.x - up * f.y
	giant.position = game.cam_pos + d * ((y - game.cam_pos.y) / d.y)
	var scale := 7.0
	giant_flow += speed * dt / r * scale
	giant_mat.set_shader_parameter("scale", scale)
	giant_mat.set_shader_parameter("flow", giant_flow)
	giant_mat.set_shader_parameter("t", clock)
	giant_mat.set_shader_parameter("light", giant_light)
	air_mat.set_shader_parameter("light", giant_light)


func _build_veil(vc: Array) -> void:
	var y: float = vc[0]
	var a := game.from_plane(Vector3(0, 0, game.field_top - 3.0), y)
	var b := game.from_plane(Vector3(0, 0, game.field_bottom + 3.0), y)
	var hw := absf(game.from_plane(Vector3(game.hw_top + 3.0, 0, game.field_top), y).x)
	var pm := PlaneMesh.new()
	pm.size = Vector2(hw * 2.0, b.z - a.z)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/veil.gdshader")
	mat.render_priority = -4
	mat.set_shader_parameter("amount", float(vc[1]))
	mat.set_shader_parameter("grain", float(vc[2]))
	pm.material = mat
	var m := MeshInstance3D.new()
	m.mesh = pm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(0, y, (a.z + b.z) * 0.5)
	add_child(m)
	veils.append({"mat": mat, "rate": float(vc[3]), "off": 0.0})


func _build_dust(dc: Array) -> void:
	var y: float = dc[0]
	var count: int = dc[1]
	var a := game.from_plane(Vector3(-game.hw_top - 1.0, 0, game.field_top - 1.0), y)
	var b := game.from_plane(Vector3(game.hw_top + 1.0, 0, game.field_bottom + 1.0), y)
	b.x = -a.x
	var rect := Rect2(a.x, a.z, b.x - a.x, b.z - a.z)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/streak.gdshader")
	mat.render_priority = -3
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	q.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = count
	var pos := PackedVector3Array()
	for i in count:
		pos.push_back(Vector3(rect.position.x + star_rng.randf() * rect.size.x, y, rect.position.y + star_rng.randf() * rect.size.y))
		var tint: Color = DUST_TINTS[star_rng.randi() % DUST_TINTS.size()]
		tint.a = float(dc[5]) * star_rng.randf_range(0.35, 1.0)
		mm.set_instance_color(i, tint)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(rect.position.x - 5, y - 5, rect.position.y - 40), Vector3(rect.size.x + 10, 10, rect.size.y + 80))
	add_child(mi)
	dust.append({"mm": mm, "pos": pos, "rect": rect, "width": float(dc[2]), "len": float(dc[3]), "rate": float(dc[4])})


## Ice dust: pale violet, grey and sand, never a bullet's colour.
const DUST_TINTS := [Color(0.8, 0.8, 0.95), Color(0.75, 0.7, 0.92), Color(0.85, 0.82, 0.8)]


## The veils and the dust after `dt` of the scroll at `speed`: the faster
## it goes the longer the specks are drawn out.
func _dust_view(dt: float, speed: float) -> void:
	for V: Dictionary in veils:
		V["off"] = float(V["off"]) + speed * dt * float(V["rate"])
		(V["mat"] as ShaderMaterial).set_shader_parameter("off", V["off"])
	for L: Dictionary in dust:
		var mm: MultiMesh = L["mm"]
		var pos: PackedVector3Array = L["pos"]
		var rect: Rect2 = L["rect"]
		var len: float = float(L["len"]) * maxf(0.15, speed / Game.SCROLL)
		for i in pos.size():
			var k := fmod(i * 0.618, 1.0)
			var l := len * (0.6 + 0.8 * k)
			var p := pos[i]
			p.z += speed * dt * float(L["rate"]) * (0.85 + 0.3 * k)
			if p.z - l > rect.end.y:
				p.z -= rect.size.y + l
				p.x = rect.position.x + star_rng.randf() * rect.size.x
			pos[i] = p
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(L["width"], 1.0, l)), p - Vector3(0, 0, l * 0.5)))
		L["pos"] = pos


func _build_globe(gc: Dictionary) -> void:
	globe_cfg = gc
	var r: float = gc.get("radius", 120.0)
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = 160
	sp.rings = 80
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/moon.gdshader")
	sp.material = mat
	globe = MeshInstance3D.new()
	globe.mesh = sp
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.extra_cull_margin = 16384.0
	add_child(globe)
	_globe_view(0.0, 0.0)


## The globe after `dt` of the scroll at `speed`: p eases toward the area's,
## the top sinks and the globe slides back (see the comment at the top),
## and it turns so its surface keeps pace with the scroll.
func _globe_view(dt: float, speed: float) -> void:
	if globe == null:
		return
	globe_p = move_toward(globe_p, globe_to, globe_rate * dt)
	var e := smoothstep(0.06, 1.0, globe_p)
	var r: float = globe_cfg.get("radius", 120.0)
	var tops: Array = globe_cfg.get("top", [16.0, 34.0])
	var d := lerpf(float(tops[0]), float(tops[1]), e)
	var z0 := game.from_plane(Vector3(0, 0, (game.field_top + game.field_bottom) * 0.5), -d).z
	globe.position = Vector3(0, -d - r, z0 + float(globe_cfg.get("shift", 150.0)) * e)
	globe_spin = fmod(globe_spin + speed * dt / r, TAU)
	globe.rotation.x = globe_spin
	globe.visible = globe_p < 0.999


## Star tints in warp space: mostly white and pale blue, some violet and rose.
const WARP_TINTS := [Color(0.9, 0.93, 1.0), Color(0.7, 0.85, 1.0), Color(0.8, 0.7, 1.0), Color(1.0, 0.72, 0.85), Color(0.75, 1.0, 0.95)]


## Warp space (see the comment at the top): the funnel plane and the
## layers of streaking stars, all out of sight while w is 0.
func _build_warp(wc: Dictionary) -> void:
	warp_cfg = wc
	warp_rng.seed = int(wc.get("seed", 7))
	var y: float = wc.get("y", -200.0)
	var a := game.screen_to_y(Vector2(-240, -360), y)
	var b := game.screen_to_y(Vector2(1200, 1080), y)
	var pm := PlaneMesh.new()
	pm.size = Vector2(b.x - a.x, b.z - a.z)
	warp_mat = ShaderMaterial.new()
	warp_mat.shader = load("res://shaders/warp.gdshader")
	warp_mat.render_priority = -8  # over the nebula (-10), under the stars (-5)
	# the funnel's mouth, past the top of the screen
	var vp := game.screen_to_y(Vector2(480, -480), y)
	warp_mat.set_shader_parameter("vp", Vector2(vp.x, vp.z))
	warp_mat.set_shader_parameter("span", b.z - a.z)
	pm.material = warp_mat
	var plane := MeshInstance3D.new()
	plane.mesh = pm
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plane.position = Vector3((a.x + b.x) * 0.5, y, (a.z + b.z) * 0.5)
	add_child(plane)
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/streak.gdshader")
	smat.render_priority = -6
	for layer: Array in wc.get("streaks", []):
		var ly: float = layer[0]
		var count: int = layer[1]
		var a2 := game.screen_to_y(Vector2(-60, -60), ly)
		var b2 := game.screen_to_y(Vector2(1020, 780), ly)
		var rect := Rect2(a2.x, a2.z, b2.x - a2.x, b2.z - a2.z)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		q.material = smat
		mm.mesh = q
		mm.instance_count = count
		var pos := PackedVector3Array()
		for i in count:
			pos.push_back(Vector3(rect.position.x + warp_rng.randf() * rect.size.x, ly, rect.position.y + warp_rng.randf() * rect.size.y))
			var tint: Color = WARP_TINTS[warp_rng.randi() % WARP_TINTS.size()]
			mm.set_instance_color(i, tint * warp_rng.randf_range(0.45, 1.0))
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(rect.position.x - 5, ly - 5, rect.position.y - 200), Vector3(rect.size.x + 10, 10, rect.size.y + 400))
		mi.visible = false
		add_child(mi)
		streaks.append({"mm": mm, "mi": mi, "pos": pos, "rect": rect, "width": float(layer[2])})
	_warp_view(0.0)


## Warp space after `dt`: w eases toward the area's; the funnel fades in
## and runs faster, the stars of the streak layers speed up and stretch
## out behind their heads (in world units the same speed on every layer,
## so the deep ones cross the screen slower).
func _warp_view(dt: float) -> void:
	if warp_mat == null:
		return
	warp_w = move_toward(warp_w, warp_to, warp_rate * dt)
	var e := smoothstep(0.0, 1.0, warp_w)
	var speed: float = float(warp_cfg.get("speed", 240.0)) * e * e
	warp_flow += dt * (0.2 + 1.5 * e)
	warp_mat.set_shader_parameter("amount", e)
	warp_mat.set_shader_parameter("flow", warp_flow)
	for L: Dictionary in streaks:
		var mi: MultiMeshInstance3D = L["mi"]
		mi.visible = e > 0.01
		if not mi.visible:
			continue
		var mm: MultiMesh = L["mm"]
		var pos: PackedVector3Array = L["pos"]
		var rect: Rect2 = L["rect"]
		var len := 0.6 + speed * 0.3
		var w: float = float(L["width"]) * (0.6 + 0.4 * e)
		for i in pos.size():
			var p := pos[i]
			p.z += speed * dt
			if p.z - len > rect.end.y:
				p.z -= rect.size.y + len
				p.x = rect.position.x + warp_rng.randf() * rect.size.x
			pos[i] = p
			var l := len * (0.7 + 0.6 * fmod(i * 0.618, 1.0))
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, 1.0, l)), p - Vector3(0, 0, l * 0.5)))
		L["pos"] = pos


## Out of warp (the last boss is gone): w eases back to 0 at `rate`.
func warp_out(rate := 0.3) -> void:
	warp_to = 0.0
	warp_rate = rate


## The stage's area changed (a tunnel takes on its style, the sky comes
## down toward the area's level, the globe falls away toward the area's);
## `now` = at once.
func set_area(a: String, now := false) -> void:
	if tunnel != null:
		tunnel.set_area(a, now)
	if giant != null:
		_giant_area(a, now)
	if strata != null:
		strata.set_area(a, now)
	if globe != null:
		globe_to = float((globe_cfg.get("to", {}) as Dictionary).get(a, globe_to))
		globe_rate = float((globe_cfg.get("rates", {}) as Dictionary).get(a, globe_cfg.get("rate", 0.05)))
		if now:
			globe_p = float((globe_cfg.get("from", {}) as Dictionary).get(a, globe_to))
			_globe_view(0.0, 0.0)
	if warp_mat != null:
		warp_to = float((warp_cfg.get("to", {}) as Dictionary).get(a, warp_to))
		warp_rate = float(warp_cfg.get("rate", 0.4))
		if now:
			warp_w = float((warp_cfg.get("from", {}) as Dictionary).get(a, warp_to))
			_warp_view(0.0)
	if not sky.is_empty():
		var to: Dictionary = sky.get("to", {})
		var from: Dictionary = sky.get("from", {})
		level_to = float(to.get(a, level_to))
		level_rate = float((sky.get("rates", {}) as Dictionary).get(a, sky.get("rate", 0.02)))
		if now:
			level = float(from.get(a, level_to))
			_place_clouds()
			_sky_view(0.0, 0.0)


## The cloud banks are out between these levels, and not inside a base.
const CLOUDS_FROM := 0.22
const CLOUDS_TO := 1.02


func _clouds_out() -> bool:
	return level >= CLOUDS_FROM and level < CLOUDS_TO and level_to <= CLOUDS_TO + 0.1 and (tunnel == null or not tunnel.walled())


## The depth band of the screen at height y, as seen from the resting
## camera: where a cloud bank comes in (top) and goes (bottom), and the
## half width it may come in across.
func _band(y: float) -> Vector3:
	var top := game.from_plane(Vector3(0, 0, game.field_top - 4.0), y).z - 16.0
	var bottom := game.from_plane(Vector3(0, 0, game.field_bottom + 4.0), y).z + 16.0
	var hw := absf(game.from_plane(Vector3(game.hw_top, 0, game.field_top), y).x) + 6.0
	return Vector3(top, bottom, hw)


## Cloud banks spread over the view (at a level where they are out), or
## waiting off the top in a queue.
func _place_clouds() -> void:
	var out := _clouds_out()
	var rise := smoothstep(0.25, 1.15, level)
	for i in clouds.size():
		var c: Dictionary = clouds[i]
		var m: MeshInstance3D = c["m"]
		var y := lerpf(c["far"], c["near"], rise)
		var b := _band(y)
		c["on"] = out
		m.visible = out
		m.position = Vector3(cloud_rng.randf_range(-b.z, b.z), y, lerpf(b.x, b.y, (i + cloud_rng.randf()) / clouds.size()) if out else b.x)


## The sky after `dt` of the scroll at `speed`: the level eases toward the
## area's, the plane's features grow (zoom) and run past faster the lower
## it is (the offset moves the same in noise cells whatever the zoom: a
## cell is bigger, so it crosses the screen sooner). The cloud banks come
## in once the level reaches CLOUDS_FROM, a queue of them from the top,
## rise as it comes down, and stop coming at CLOUDS_TO (below the deck) or
## inside a base: the ones out scroll away off the bottom.
func _sky_view(dt: float, speed: float) -> void:
	if sky_mat == null:
		return
	level = move_toward(level, level_to, level_rate * dt)
	sky_off.y -= speed * dt / float(sky.get("cell", 26.0))
	sky_mat.set_shader_parameter("level", level)
	sky_mat.set_shader_parameter("zoom", 0.38 * exp(level))
	sky_mat.set_shader_parameter("off", sky_off)
	var rise := smoothstep(0.25, 1.15, level)
	var out := _clouds_out()
	for i in clouds.size():
		var c: Dictionary = clouds[i]
		var m: MeshInstance3D = c["m"]
		var y := lerpf(c["far"], c["near"], rise)
		var b := _band(y)
		m.position.y = y
		if not c["on"]:
			if not out:
				continue
			# out of the haze: the queue comes in from the top
			c["on"] = true
			m.visible = true
			m.position = Vector3(cloud_rng.randf_range(-b.z, b.z), y, b.x - (b.y - b.x) * i / clouds.size())
		m.position.z += speed * dt
		if m.position.z > b.y:
			if out:
				m.position.z -= b.y - b.x
				m.position.x = cloud_rng.randf_range(-b.z, b.z)
			else:
				c["on"] = false
				m.visible = false


func tick(dt: float, speed: float) -> void:
	scroll_total += speed * dt
	_sky_view(dt, speed)
	_globe_view(dt, speed)
	_warp_view(dt)
	clock += dt
	_giant_view(dt, speed)
	_dust_view(dt, speed)
	if strata != null:
		strata.tick(dt, speed)
		lamp_run += (speed + 26.0) * dt
		OrbitModels.glow_material().set_shader_parameter("run", lamp_run)
		OrbitModels.glow_material().set_shader_parameter("t", clock)
	if tunnel != null:
		tunnel.tick(dt, speed)
	if nebula_mat != null:
		nebula_mat.set_shader_parameter("scroll", scroll_total * 0.0035)
	if planet != null:
		planet.position.z += speed * dt * 0.02
		planet.rotation.y += dt * 0.01
	for L: Dictionary in star_layers:
		var mm: MultiMesh = L["mm"]
		var pos: PackedVector3Array = L["pos"]
		var rect: Rect2 = L["rect"]
		var size: float = L["size"]
		for i in pos.size():
			var p := pos[i]
			p.z += speed * dt
			if p.z > rect.end.y:
				p.z -= rect.size.y
				p.x = rect.position.x + star_rng.randf() * rect.size.x
			pos[i] = p
			# (in warp space the streaks take over from them)
			var s := size * (0.8 + 0.4 * fmod(i * 0.618, 1.0)) * (1.0 - warp_w * 0.999)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), p))
		L["pos"] = pos
	for r: Dictionary in belt:
		var m: MeshInstance3D = r["m"]
		var a: Vector3 = r["a"]
		var b: Vector3 = r["b"]
		m.position.z += speed * dt
		m.rotation += (r["spin"] as Vector3) * dt
		if m.position.z > b.z:
			m.position.z -= b.z - a.z
			m.position.x = belt_rng.randf_range(a.x, b.x)
	for m in deep:
		m.position.z += speed * dt
		if m.position.z > deep_rect.end.y + 20.0:
			m.position.z -= deep_rect.size.y + 40.0
