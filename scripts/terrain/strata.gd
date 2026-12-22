class_name Strata
extends Node3D
## The layers of things passing far below the ground (Backdrop "strata"):
## each layer lets its models in at the top of the screen one after
## another, at its own depth, and drops them off the bottom, so the
## perspective gives every layer its own speed. A layer runs only in its
## areas: when the stage moves on, what is out scrolls away and nothing
## follows. A layer:
##   y       [near, far]  each piece takes a depth between them
##   meshes  [model names], taken at random (never the same twice running
##           if there is a choice)
##   gap     [min, max] distance between one piece and the next (0 = laid
##           end to end)
##   loose   true: the gap runs from middle to middle (pieces may pass over
##           one another: debris); else from edge to edge
##   x       [min, max] across, as a share of the half width visible at
##           that depth; or a number: every piece at that world x
##   scale   [min, max] (1)
##   tumble  how fast the pieces turn over (rad/s, 0); they start askew
##   turn    how fast they turn flat, like a wheel (rad/s, 0)
##   tilt    how far a turning piece leans (rad, 0)
##   quarter true: turned by a random quarter turn
##   areas   [area names]; left out = everywhere
## Has its own random numbers: the scenery never shifts the game's.

var game: Game
var layers: Array = []  # {cfg, live: [{m, hz, spin}], next, on, last}
var rng := RandomNumberGenerator.new()


func build(cfg: Array) -> void:
	rng.seed = 23
	for c: Dictionary in cfg:
		for n: String in c["meshes"]:
			Vox.get_mesh(n)  # built now, not in the middle of the stage
		layers.append({"cfg": c, "live": [], "next": 0.0, "on": not c.has("areas"), "last": ""})


## The stage's area changed; `now` = at once (a stage start, the viewer):
## the layers are laid out as if they had been running.
func set_area(a: String, now: bool) -> void:
	for L: Dictionary in layers:
		var c: Dictionary = L["cfg"]
		var was: bool = L["on"]
		L["on"] = not c.has("areas") or (c["areas"] as Array).has(a)
		if L["on"] and not was:
			L["next"] = 0.0
		if now:
			for e: Dictionary in L["live"]:
				(e["m"] as Node3D).queue_free()
			(L["live"] as Array).clear()
			L["next"] = 0.0
			if L["on"]:
				# run it in from the top until the first piece is at the bottom
				var span := _edge(float((c["y"] as Array)[1]), 1.0) - _edge(float((c["y"] as Array)[1]), -1.0)
				var step := 1.0
				for i in int(span / step) + 60:
					_run(L, step, 0.0)


## Where the top (-1) or bottom (1) edge of the screen lies at height y.
func _edge(y: float, side: float) -> float:
	return game.from_plane(Vector3(0, 0, game.field_top - 1.0 if side < 0.0 else game.field_bottom + 1.0), y).z


func tick(dt: float, speed: float) -> void:
	for L: Dictionary in layers:
		_run(L, speed * dt, dt)


func _run(L: Dictionary, dist: float, dt: float) -> void:
	var live: Array = L["live"]
	var i := 0
	while i < live.size():
		var e: Dictionary = live[i]
		var m: MeshInstance3D = e["m"]
		m.position.z += dist
		if e["spin"] != Vector3.ZERO:
			m.rotation += (e["spin"] as Vector3) * dt
		if m.position.z - e["hz"] > _edge(m.position.y, 1.0):
			m.queue_free()
			live.remove_at(i)
			continue
		i += 1
	if not L["on"]:
		return
	L["next"] -= dist
	while float(L["next"]) <= 0.0:
		_add(L)


func _add(L: Dictionary) -> void:
	var c: Dictionary = L["cfg"]
	var names: Array = c["meshes"]
	var k := rng.randi_range(0, names.size() - 1)
	if names.size() > 1 and names[k] == L["last"]:
		k = (k + 1) % names.size()
	L["last"] = names[k]
	var ys: Array = c["y"]
	var y := rng.randf_range(ys[0], ys[1])
	var m := MeshInstance3D.new()
	m.mesh = Vox.get_mesh(names[k])
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sc: Array = c.get("scale", [1.0, 1.0])
	m.scale = Vector3.ONE * rng.randf_range(sc[0], sc[1])
	var size := m.mesh.get_aabb().size * m.scale.x
	var hz := size.z * 0.5
	var spin := Vector3.ZERO
	var tumble: float = c.get("tumble", 0.0)
	if tumble > 0.0:
		m.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		spin = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0.0) * tumble
		hz = size.length() * 0.5
	elif float(c.get("turn", 0.0)) != 0.0:
		m.rotation = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * float(c.get("tilt", 0.0))
		spin = Vector3(0, c["turn"], 0)
		hz = size.length() * 0.5
	elif c.get("quarter", false):
		var q := rng.randi_range(0, 3)
		m.rotation.y = q * PI * 0.5
		if q % 2 == 1:
			hz = size.x * 0.5
	var x := 0.0
	if c["x"] is Array:
		var hw := absf(game.from_plane(Vector3(game.field_hw, 0, 0), y).x)
		x = rng.randf_range(c["x"][0], c["x"][1]) * hw
	else:
		x = float(c["x"])
	# its near end where the queue has got to, just past the top edge
	m.position = Vector3(x, y, _edge(y, -1.0) - hz - float(L["next"]))
	add_child(m)
	(L["live"] as Array).append({"m": m, "hz": hz, "spin": spin})
	var gap: Array = c["gap"]
	L["next"] += (hz * 2.0 if not c.get("loose", false) else 0.0) + rng.randf_range(gap[0], gap[1])
