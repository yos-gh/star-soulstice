class_name GroundModels
extends Models
## Ground pieces: the destructible tiles on the sections (IslandGen builds
## the sections themselves).

const NAMES := [
	"tile0", "tile1", "tile2",
	"tile0_orbital0", "tile0_orbital1", "tile0_orbital2", "tile0_orbital3",
	"tile1_orbital0", "tile1_orbital1", "tile1_orbital2",
	"tile2_orbital0", "tile2_orbital1", "tile2_orbital2",
]


static func make(name: String) -> ArrayMesh:
	var t := int(name.substr(4, 1))
	if name.length() == 5:
		return _tile(t, "", 0)
	return _tile(t, name.substr(6, name.length() - 7), int(name.right(1)))


## Tile colours. A paint per ground theme (IslandGen.THEMES): for each of
## the three tiles its liveries, [body, second colour] (without a second
## colour the plain parts stay as they are), then foot, pale parts, wall
## and lamp (energy inside: dim lime, never red or orange, which are bullets).
## A tile's livery is drawn by its place (Island.setup).
##   ""       one each: green, greyed blue (so the cyan shells still stand
##            out over it), violet
##   orbital  stage 1's: a busy, many-coloured freight yard on the grey
##            deck, so what can be broken is plain at a glance. No red,
##            orange, cyan or blue: those are bullets and the ship
const TILE_PAINT := {
	"": {
		"body": [[[Color(0.24, 0.5, 0.42)]], [[Color(0.34, 0.42, 0.56)]], [[Color(0.44, 0.34, 0.64)]]],
		"foot": Color(0.16, 0.17, 0.19), "pale": Color(0.68, 0.7, 0.72), "wall": Color(0.5, 0.51, 0.53), "led": Color(0.5, 0.86, 0.32),
	},
	"orbital": {
		"body": [
			[[Color(0.14, 0.46, 0.29), Color(0.66, 0.6, 0.34)], [Color(0.64, 0.5, 0.14), Color(0.27, 0.25, 0.23)], [Color(0.38, 0.27, 0.6), Color(0.6, 0.54, 0.68)], [Color(0.54, 0.2, 0.36), Color(0.68, 0.6, 0.54)]],
			[[Color(0.44, 0.56, 0.18), Color(0.2, 0.38, 0.2)], [Color(0.66, 0.62, 0.5), Color(0.52, 0.2, 0.38)], [Color(0.12, 0.42, 0.38), Color(0.66, 0.53, 0.2)]],
			[[Color(0.5, 0.19, 0.42), Color(0.68, 0.56, 0.22)], [Color(0.32, 0.25, 0.56), Color(0.46, 0.58, 0.25)], [Color(0.62, 0.47, 0.15), Color(0.38, 0.25, 0.5)]],
		],
		"foot": Color(0.2, 0.2, 0.2), "pale": Color(0.72, 0.7, 0.64), "wall": Color(0.56, 0.54, 0.5), "led": Color(0.66, 0.9, 0.36),
	},
}


## How many liveries tile type t has in a theme.
static func liveries(t: int, theme: String) -> int:
	return (_paint(theme)["body"][t] as Array).size()


## The model of tile type t in livery k of a theme.
static func tile_name(t: int, theme: String, k: int) -> String:
	return "tile%d" % t if theme == "" or not TILE_PAINT.has(theme) else "tile%d_%s%d" % [t, theme, k]


## Its colour (the shards when it breaks).
static func tile_col(t: int, theme: String, k: int) -> Color:
	return _paint(theme)["body"][t][k][0]


static func _paint(theme: String) -> Dictionary:
	return TILE_PAINT.get(theme, TILE_PAINT[""])


## A destructible storehouse on one Island cell (16 x 16 voxels, a little
## raised so it reads as a box, not a painted hatch), drawn in the tile
## material (Vox.tile: the ground's soft contrast, more of its colour).
## By hardness:
##   0 cargo container (soft): green, ribbed sides, a lid with ribs and an
##     energy lamp
##   1 energy tank: a blue tank with bevelled corners on a pad, a white
##     band, a domed top and a lit gauge on the near side
##   2 warehouse (hard, hides stars more often): pale walls under a violet
##     gabled roof, lit skylights on the ridge, a door with a lamp
static func _tile(kind: int, theme: String, k: int) -> ArrayMesh:
	var paint := _paint(theme)
	var livery: Array = paint["body"][kind][k]
	var foot: Color = paint["foot"]
	var pale: Color = paint["pale"]
	var wall: Color = paint["wall"]
	var led: Color = paint["led"]
	var v := Vox.new(16, 8, 16)
	v.ground = true
	v.tile = true
	var c: Color = livery[0]
	var two := livery.size() > 1
	var c2: Color = livery[1] if two else c
	v.fill(-8, 0, -8, 7, 1, 7, foot)
	match kind:
		0:
			v.fill(-7, 2, -7, 6, 3, 6, c)
			# ribbed sides
			for q in range(-7, 7, 2):
				v.fill(q, 2, -7, q, 3, -7, c.darkened(0.3))
				v.fill(q, 2, 6, q, 3, 6, c.darkened(0.3))
				v.fill(-7, 2, q, -7, 3, q, c.darkened(0.3))
				v.fill(6, 2, q, 6, 3, q, c.darkened(0.3))
			# lid: a light frame, ribs across, an energy lamp
			v.fill(-7, 4, -7, 6, 4, 6, c.lightened(0.18))
			v.fill(-6, 4, -6, 5, 4, 5, c)
			for z in [-4, -1, 2]:
				v.fill(-6, 4, z, 5, 4, z, c.darkened(0.18))
			if two:  # a broad stripe down the lid
				v.fill(-4, 4, -7, -2, 4, 6, c2)
			v.fill(-6, 4, 4, -3, 4, 4, pale)
			v.put(4, 4, 4, led, true)
		1:
			# a pad with bolts at the corners
			for b: Vector2i in [Vector2i(-7, -7), Vector2i(6, -7), Vector2i(-7, 6), Vector2i(6, 6)]:
				v.put(b.x, 2, b.y, pale.darkened(0.25))
			for z in range(-6, 6):
				for x in range(-6, 6):
					var ax := absf(x + 0.5)
					var az := absf(z + 0.5)
					if ax + az > 9.0:
						continue
					v.fill(x, 2, z, x, 5, z, c)
					v.put(x, 4, z, pale)
					if ax < 4.5 and az < 4.5 and ax + az < 7.0:
						v.put(x, 6, z, c2 if two else c.lightened(0.14))
			v.fill(-1, 7, -1, 0, 7, 0, pale)
			# the gauge on the side toward the camera
			v.fill(-1, 2, 5, 0, 4, 5, led, true)
		2:
			v.fill(-7, 2, -7, 6, 4, 6, wall)
			v.fill(-7, 2, -7, 6, 2, 6, wall.darkened(0.2))
			# the door and its lamp, on the side toward the camera
			v.fill(-2, 2, 6, 1, 3, 6, foot)
			v.fill(-1, 4, 6, 0, 4, 6, led, true)
			# gabled roof along x: eaves, slope, ridge
			v.fill(-7, 5, -7, 6, 5, 6, c2 if two else c.darkened(0.12))
			v.fill(-7, 6, -5, 6, 6, 4, c)
			v.fill(-7, 7, -2, 6, 7, 1, c.lightened(0.16))
			for x in [-4, 3]:
				v.fill(x, 7, -1, x, 7, 0, led, true)
	return v.mesh(0.125)
