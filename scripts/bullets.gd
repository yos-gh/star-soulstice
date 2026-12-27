class_name Bullets
extends Node3D
## Enemy bullets on the play plane (y = 0), in packed arrays.
## Angles: 0 = +x (right), PI/2 = +z (down-screen).
##
## Kinds, told apart at a glance (shaders/ebullet.gdshader draws them; all of
## them move in flight: spin, tumble, swell, burn):
##   blue and hollow, dark inside = your shots break it
##   pink to violet, a solid white-hot heart = they do not
##   SHELL  physical: shootable (blocks your shots, breaks after `hp`),
##          low threat: the curtains of mid-size enemies and bosses. A rotor
##          (saw-edged ring, turning), or, the smaller ones, a lens tumbling
##          end over end the other way; a needle is a barbed dart.
##   ORB    energy: cannot be shot; only the Spear aura or killing its
##          shooter removes it. The small fighters' and turrets' aimed shots,
##          always announced (Game.warn). A pearl with a rippling edge, rings
##          running out of its heart, or a blunt rod with pulses running down
##          it from nose to tail.
##   HEAVY  big energy ball (boss): not even the Spear erases it. A flower
##          of crimson flame, beads turning against it.
##   IRON   big armoured slug (boss): cannot be shot or erased by the Spear,
##          and it stops your shots (after the big bullets of the NES Star
##          Soldier). Always announced. A violet steel drill, turning.
## What a bullet will do shows too (yos: one look for three ways of flying was
## a trap):
##   - IRON always flies straight, fast: long along its flight
##   - anything that will `split` carries a fuse: a dial running out round a
##     cross that blinks faster and faster till it bursts
##   - a `tether`ed bullet will come back (OMEGA CORTEX's NOVA): a hollow
##     toothed hoop, a thin line of light tying it to where it will return
## The drawing is larger than what hits (RADIUS): the hit is its heart.
## A bullet can also `split` (burst into a ring of shells after a while), or
## `snake` (weave across its line of flight; no enemy uses it now: yos found
## weaving iron balls more stress than fun).
## Every bullet remembers its shooter so a kill can turn them into energy.
## Ground guns `launch` theirs: for LIFT seconds the bullet climbs from the
## gun up to the flight level (drawn small and dim, rising along the view
## ray) and cannot hit the ship yet.

enum { SHELL, ORB, HEAVY, IRON }
enum { ROUND, NEEDLE }

const MAX := 1200
const RADIUS := [0.27, 0.23, 0.5, 0.62]  # round hit radius per kind
const NEEDLE_RADIUS := 0.2
const BIG := 1.22  # curtains mix rotors (big) and lenses (small) side by side
const SMALL := 0.82
## The looks (the shader's styles): width of the drawing, length / width, and
## how fast it turns (rad/s).
enum { PEARL, ROTOR, DRILL, LENS, SPINDLE, BLOOM, HOOP, DART }
const WIDTH := [1.02, 1.12, 2.1, 1.45, 0.82, 1.95, 1.85, 0.85]
const LONG := [1.0, 1.0, 1.5, 1.0, 2.45, 1.0, 1.0, 2.1]
const SPIN := [5.0, 5.5, 9.0, -8.0, 7.0, 2.2, 2.6, 9.0]
## How high each is drawn over the plane: small and fast over big and slow.
const LAYER := [0.36, 0.32, 0.31, 0.33, 0.37, 0.3, 0.3, 0.34]
const COLOR := [Color(0.22, 0.6, 1.0), Color(1.0, 0.22, 0.58), Color(1.0, 0.2, 0.24), Color(0.68, 0.42, 1.0)]
const FLASH := 0.1  # seconds a bullet flares as it leaves the gun
const LIFT := 0.4  # seconds a launched bullet takes to climb to the flight level

var game: Game
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var acc := PackedFloat32Array()
var tspd := PackedFloat32Array()
var kind := PackedInt32Array()
var shape := PackedInt32Array()
var hp := PackedFloat32Array()
var owner_id := PackedInt64Array()
var lift := PackedFloat32Array()  # seconds left climbing (launched bullets)
var lift_y := PackedFloat32Array()  # height it was launched from
var size := PackedFloat32Array()  # x the kind's size (curtains vary it a little)
var age := PackedFloat32Array()
var wamp := PackedFloat32Array()  # snaking: how far it weaves either side of its line
var wfreq := PackedFloat32Array()  # snaking: rad/s
var split_t := PackedFloat32Array()  # seconds until it splits (0 = never)
var split_n := PackedInt32Array()  # shells in the ring it splits into
var look := PackedInt32Array()  # 1: tethered (drawn as a ring, drawn back by the well)
var n := 0
## A gravity well (OMEGA CORTEX's vortex): while `well_pull` > 0 the tethered
## bullets of `well_owner` slower than WELL_MAX are drawn toward `well`
## (u/s²) and swallowed there. Their tethers run to `tether_at` while
## `tether_owner` lives.
const WELL_MAX := 14.0
var well := Vector3.ZERO
var well_pull := 0.0
var well_owner := 0
var tether_at := Vector3.ZERO
var tether_owner := 0
var tethers: MeshInstance3D
var tether_mesh: ImmediateMesh
var bounds := Rect2(-30, -30, 60, 60)  # x, z

var sprites: MultiMeshInstance3D


func _ready() -> void:
	pos.resize(MAX)
	vel.resize(MAX)
	acc.resize(MAX)
	tspd.resize(MAX)
	kind.resize(MAX)
	shape.resize(MAX)
	hp.resize(MAX)
	owner_id.resize(MAX)
	lift.resize(MAX)
	lift_y.resize(MAX)
	size.resize(MAX)
	age.resize(MAX)
	wamp.resize(MAX)
	wfreq.resize(MAX)
	split_t.resize(MAX)
	split_n.resize(MAX)
	look.resize(MAX)
	sprites = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ebullet.gdshader")
	mat.render_priority = 3
	q.material = mat
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	sprites.multimesh = mm
	sprites.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprites.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 20, 120))
	add_child(sprites)
	tether_mesh = ImmediateMesh.new()
	tethers = MeshInstance3D.new()
	tethers.mesh = tether_mesh
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/beam.gdshader")
	tm.render_priority = 2
	tethers.material_override = tm
	tethers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tethers.custom_aabb = sprites.custom_aabb
	add_child(tethers)


func fire(p: Vector3, ang: float, speed: float, k: int, owner: Object, shp := ROUND, accel := 0.0, to_speed := 0.0, sz := 1.0) -> void:
	if n >= MAX:
		return
	pos[n] = Vector3(p.x, 0.0, p.z)
	vel[n] = Vector3(cos(ang), 0.0, sin(ang)) * speed
	acc[n] = accel
	tspd[n] = to_speed
	kind[n] = k
	shape[n] = NEEDLE if (shp == NEEDLE and k != HEAVY and k != IRON) else ROUND
	hp[n] = 1.0
	owner_id[n] = owner.get_instance_id() if owner != null else 0
	lift[n] = 0.0
	size[n] = sz
	age[n] = 0.0
	wamp[n] = 0.0
	wfreq[n] = 0.0
	split_t[n] = 0.0
	split_n[n] = 0
	look[n] = 0
	n += 1


## Fires from a ground gun at `muzzle` (a point below the play plane): the
## bullet starts on the plane where the muzzle is seen and climbs for LIFT.
func launch(muzzle: Vector3, ang: float, speed: float, k: int, owner: Object, shp := ROUND) -> void:
	if n >= MAX:
		return
	fire(game.to_plane(muzzle), ang, speed, k, owner, shp)
	lift[n - 1] = LIFT
	lift_y[n - 1] = muzzle.y


## The bullet fired last will come back: tied to `tether_at`, drawn back by
## the well.
func tether() -> void:
	if n > 0:
		look[n - 1] = 1


## The bullet fired last weaves `amp` either side of its line, `freq` rad/s.
func snake(amp: float, freq: float) -> void:
	if n > 0:
		wamp[n - 1] = amp
		wfreq[n - 1] = freq


## The bullet fired last bursts into a ring of `count` shells after `after` s.
func split(after: float, count: int) -> void:
	if n > 0:
		split_t[n - 1] = after
		split_n[n - 1] = count


func aim(from: Vector3) -> float:
	var d := game.player.position - from
	return atan2(d.z, d.x)


## `count` bullets spread over `spread` degrees around `ang`. Big and small
## bullets take turns across it (the middle one big), so the curtain is
## never uniform; `sz` > 0 makes the whole volley that size instead (to
## pair a volley of BIG with one of SMALL fired just after it).
func fan(p: Vector3, ang: float, count: int, spread: float, speed: float, k: int, owner: Object, shp := ROUND, sz := 0.0) -> void:
	if count == 1:
		fire(p, ang, speed, k, owner, shp, 0.0, 0.0, sz if sz > 0.0 else 1.0)
		return
	var s := deg_to_rad(spread)
	var mid := (count - 1) / 2
	for i in count:
		var f := float(i) / (count - 1)
		var big := (i - mid) % 2 == 0
		fire(p, ang - s * 0.5 + s * f, speed, k, owner, shp, 0.0, 0.0, sz if sz > 0.0 else (BIG if big else SMALL))


## A ring with a gap of `gap` bullets centred on `gap_ang` (gap 0 = full);
## big and small bullets take turns round it.
func ring(p: Vector3, count: int, speed: float, k: int, owner: Object, offset := 0.0, gap := 0, gap_ang := 0.0, shp := ROUND) -> void:
	for i in count:
		var a := offset + TAU * i / count
		if gap > 0:
			var d := absf(wrapf(a - gap_ang, -PI, PI))
			if d < TAU / count * (gap * 0.5):
				continue
		fire(p, a, speed, k, owner, shp, 0.0, 0.0, BIG if i % 2 == 0 else SMALL)


func radius(i: int) -> float:
	return (NEEDLE_RADIUS if shape[i] == NEEDLE else RADIUS[kind[i]]) * size[i]


func _remove(i: int) -> void:
	n -= 1
	pos[i] = pos[n]
	vel[i] = vel[n]
	acc[i] = acc[n]
	tspd[i] = tspd[n]
	kind[i] = kind[n]
	shape[i] = shape[n]
	hp[i] = hp[n]
	owner_id[i] = owner_id[n]
	lift[i] = lift[n]
	lift_y[i] = lift_y[n]
	size[i] = size[n]
	age[i] = age[n]
	wamp[i] = wamp[n]
	wfreq[i] = wfreq[n]
	split_t[i] = split_t[n]
	split_n[i] = split_n[n]
	look[i] = look[n]


## Removes the bullets fired by `owner`; returns where they were.
func cancel_owner(owner: Object) -> PackedVector3Array:
	var out := PackedVector3Array()
	var id := owner.get_instance_id()
	var i := 0
	while i < n:
		if owner_id[i] == id:
			out.push_back(pos[i])
			_remove(i)
			continue
		i += 1
	return out


func cancel_all() -> PackedVector3Array:
	var out := pos.slice(0, n)
	n = 0
	return out


## Spear: erases shells and orbs (not HEAVY or IRON) within r of p, and inside the
## lance rectangle; returns where they were.
func cancel_spear(p: Vector3, r: float, hw: float, length: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i := 0
	while i < n:
		if kind[i] != HEAVY and kind[i] != IRON:
			var d := pos[i] - p
			var in_ring := d.x * d.x + d.z * d.z < r * r
			var in_lance := absf(d.x) < hw and d.z < 0.0 and d.z > -length
			if in_ring or in_lance:
				out.push_back(pos[i])
				_remove(i)
				continue
		i += 1
	return out


## A solid thing (a giant rock) stops every bullet that flies into the circle
## (p, r), whatever its kind (launched ones still climbing pass under);
## returns where they were.
func cancel_in(p: Vector3, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i := 0
	while i < n:
		var d := pos[i] - p
		if lift[i] <= 0.0 and d.x * d.x + d.z * d.z < r * r:
			out.push_back(pos[i])
			_remove(i)
			continue
		i += 1
	return out


## A player shot at p hits a shell: the shell takes the damage. Returns
## Vector3(INF, ...) for no hit, else the shell's position with y = 1 if it
## broke, y = 0 if it held, y = 2 if the shot glanced off an IRON ball.
func shoot_shell(p: Vector3, r: float, dmg: float) -> Vector3:
	for i in n:
		if kind[i] != SHELL and kind[i] != IRON:
			continue
		var d := pos[i] - p
		var rr := r + radius(i) + 0.12
		if d.x * d.x + d.z * d.z < rr * rr:
			if kind[i] == IRON:
				return Vector3(pos[i].x, 2.0, pos[i].z)
			hp[i] -= dmg
			var at := pos[i]
			if hp[i] <= 0.0:
				_remove(i)
				return Vector3(at.x, 1.0, at.z)
			return Vector3(at.x, 0.0, at.z)
	return Vector3(INF, 0, 0)


func tick(dt: float) -> void:
	var i := 0
	if well_pull > 0.0 and not is_instance_id_valid(well_owner):
		well_pull = 0.0
	while i < n:
		var a := acc[i]
		if a != 0.0:
			var v := vel[i]
			var s := v.length()
			var ns := move_toward(s, tspd[i], absf(a) * dt)
			if s > 0.0001:
				vel[i] = v * (ns / s)
			if ns == tspd[i]:
				acc[i] = 0.0
		if well_pull > 0.0 and look[i] == 1 and owner_id[i] == well_owner:
			var to := well - pos[i]
			var dl := to.length()
			if dl < 1.5:
				_remove(i)
				continue
			if vel[i].length_squared() < WELL_MAX * WELL_MAX:
				vel[i] += to / dl * well_pull * dt
		if lift[i] > 0.0:
			lift[i] = maxf(0.0, lift[i] - dt)
		age[i] += dt
		var p := pos[i] + vel[i] * dt
		if wamp[i] != 0.0:
			# weave across the line of flight
			var dir := vel[i].normalized()
			p += Vector3(-dir.z, 0.0, dir.x) * (wamp[i] * wfreq[i] * cos(wfreq[i] * age[i]) * dt)
		if split_t[i] > 0.0:
			split_t[i] -= dt
			if split_t[i] <= 0.0:
				_split(i, p)
				continue
		pos[i] = p
		if p.x < bounds.position.x or p.x > bounds.end.x or p.z < bounds.position.y or p.z > bounds.end.y:
			_remove(i)
			continue
		i += 1


## Bullet i bursts at p into a ring of shells (they keep its shooter).
func _split(i: int, p: Vector3) -> void:
	var count := split_n[i]
	var who := owner_id[i]
	var off := age[i] * 1.7
	_remove(i)
	for k in count:
		if n >= MAX:
			return
		fire(p, off + TAU * k / count, 3.6, SHELL, null, ROUND, 0.0, 0.0, BIG if k % 2 == 0 else SMALL)
		owner_id[n - 1] = who


## True if a bullet touches the circle (p, r); that bullet is removed.
## Launched bullets still climbing pass under it.
func hit_test(p: Vector3, r: float) -> bool:
	for i in n:
		if lift[i] > 0.0:
			continue
		var d := pos[i] - p
		var rr := r + radius(i)
		if d.x * d.x + d.z * d.z < rr * rr:
			_remove(i)
			return true
	return false


func count_near(p: Vector3, r: float) -> int:
	var c := 0
	for i in n:
		var d := pos[i] - p
		if d.x * d.x + d.z * d.z < r * r:
			c += 1
	return c


func _look(i: int) -> int:
	if look[i] == 1:
		return HOOP
	match kind[i]:
		SHELL:
			if shape[i] == NEEDLE:
				return DART
			return ROTOR if size[i] >= 1.0 else LENS
		ORB:
			return SPINDLE if shape[i] == NEEDLE else PEARL
		HEAVY:
			return BLOOM
	return DRILL


func draw() -> void:
	var mm := sprites.multimesh
	mm.visible_instance_count = n
	for i in n:
		var k := kind[i]
		var st := _look(i)
		var w: float = WIDTH[st]
		if st == HOOP and k == SHELL:
			w = 1.15
		var sc := size[i]
		var c: Color = COLOR[k]
		# drawn just above the ships, on the view ray through its plane point so
		# what you see lines up with what hits
		var y: float = LAYER[st]
		var flash := 0.0
		if lift[i] > 0.0:
			# climbing from the gun: lower on the ray (so smaller), shrunk and
			# dim, easing up to full size at the flight level
			var f := 1.0 - lift[i] / LIFT
			f = f * f * (3.0 - 2.0 * f)
			y = lerpf(lift_y[i], y, f)
			sc *= lerpf(0.25, 1.0, f)
			c = c.darkened(0.55 * (1.0 - f))
		elif age[i] < FLASH:
			flash = 1.0 - age[i] / FLASH
			sc *= 1.0 + 0.5 * flash
		# the fuse: 0 none, else how far it has burned (0..1)
		var fuse := 0.0
		if split_n[i] > 0 and split_t[i] > 0.0:
			fuse = clampf(age[i] / (age[i] + split_t[i]), 0.001, 1.0)
			sc *= 1.2  # a bomb is drawn a size up, to show its dial
		w *= sc
		# along its flight (the round ones turn by themselves, in the shader)
		var dir := Vector3(0, 0, 1)
		if st == PEARL or st == SPINDLE or st == DRILL or st == DART:
			var v := vel[i]
			if v.length_squared() > 0.0001:
				dir = v.normalized()
		var b := Basis(Vector3(-dir.z, 0, dir.x) * w, Vector3.UP, dir * (w * LONG[st]))
		mm.set_instance_transform(i, Transform3D(b, game.from_plane(pos[i], y)))
		mm.set_instance_color(i, Color(c.r, c.g, c.b, flash))
		mm.set_instance_custom_data(i, Color(st, LONG[st], fuse, fposmod(age[i] * SPIN[st], TAU)))
	_draw_tethers()


## The tethered bullets' lines of light back to where they will return.
func _draw_tethers() -> void:
	tether_mesh.clear_surfaces()
	if tether_owner == 0 or not is_instance_id_valid(tether_owner):
		return
	var any := false
	var to := tether_at + Vector3(0, 0.3, 0)
	for i in n:
		if look[i] != 1 or owner_id[i] != tether_owner:
			continue
		if not any:
			tether_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			any = true
		var p := pos[i] + Vector3(0, 0.3, 0)
		var d := to - p
		var s := Vector3(-d.z, 0, d.x).normalized() * 0.07
		var c: Color = COLOR[kind[i]]
		var ca := Color(c.r, c.g, c.b, 0.55)
		var cb := Color(c.r, c.g, c.b, 0.1)
		for v: Array in [[p - s, 0.0, ca], [p + s, 1.0, ca], [to + s, 1.0, cb], [p - s, 0.0, ca], [to + s, 1.0, cb], [to - s, 0.0, cb]]:
			tether_mesh.surface_set_color(v[2])
			tether_mesh.surface_set_uv(Vector2(0, v[1]))
			tether_mesh.surface_add_vertex(v[0])
	if any:
		tether_mesh.surface_end()
