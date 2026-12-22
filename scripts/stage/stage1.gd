extends StageDef
## STAGE 1 ORBITAL FORTRESS: three areas of an orbital fortress, then the
## boss.
##   AREA 1 DEBRIS BELT  wreckage and asteroids around the fortress
##   AREA 2 OUTER HULL   armoured decks, trenches and solar arrays
##   (open space)        Lazaro
##   AREA 3 CORE BLOCK   dense machinery and reactors
##   STAR CORTEX         over the reactor field


func _init() -> void:
	title = "STAGE 1"
	subtitle = "ORBITAL FORTRESS"
	boss = "star_cortex"
	boss_warning = ["WARNING", "A HUGE ENERGY SOURCE IS APPROACHING"]
	first_area = "debris"
	title_area = "hull"
	areas = {
		"debris": {
			"label": ["AREA 1", "DEBRIS BELT"],
			"sections": [["fragment", 6, 4, 0], ["asteroid", 6, 5, 1], ["fragment", 8, 5, 1], ["asteroid", 9, 6, 1], ["fragment", 4, 4, 0]],
			"gap": [3.0, 10.0],
			# asteroids drift through on their own timer
			"stream": {"every": 1.3, "first": 1.0, "spawn": _rock},
		},
		"hull": {
			"label": ["AREA 2", "OUTER HULL"],
			"sections": [["hull", 15, 6, 2], ["trench", 16, 7, 2], ["hull", 13, 8, 3], ["solar", 14, 5, 0], ["trench", 14, 9, 3]],
			"gap": [0.5, 3.0],
		},
		"open": {
			"sections": [["solar", 12, 5, 0], ["fragment", 6, 4, 0], ["solar", 16, 4, 0]],
			"gap": [8.0, 16.0],
		},
		"core": {
			"label": ["AREA 3", "CORE BLOCK"],
			"sections": [["hull", 16, 7, 3], ["reactor", 10, 10, 3], ["trench", 17, 8, 3], ["hull", 14, 9, 3], ["reactor", 8, 8, 2]],
			"gap": [0.0, 2.0],
		},
		# islands keep coming during the boss (tiles refill energy), minus turrets
		"boss": {
			"sections": [["solar", 15, 5, 0], ["fragment", 7, 5, 0], ["solar", 12, 4, 0]],
			"gap": [10.0, 18.0],
		},
	}
	ground_theme = "orbital"
	backdrop = {
		"nebula": {"y": -240.0, "size": 760.0},
		"stars": [[-205.0, 420, 0.75], [-225.0, 260, 1.1]],
		# in low orbit of a gas giant: its edge crosses the screen at first,
		# it fills the view under Lazaro, and the boss waits on its night side
		"giant": {
			"radius": 92.0, "y": -152.0, "ease": 16.0,
			"at": {"debris": [130.0, 560.0], "hull": [250.0, 250.0], "open": [560.0, 470.0], "core": [760.0, 260.0], "boss": [690.0, 620.0]},
			"light": {"debris": Vector3(0.5, 0.75, -0.35), "hull": Vector3(0.3, 0.9, 0.1), "open": Vector3(-0.35, 0.85, -0.3), "core": Vector3(-0.8, 0.45, -0.4), "boss": Vector3(-0.8, -0.05, -0.6)},
		},
		"strata": [
			# the debris belt: ice and wreckage, near to far
			{"y": [-13.0, -20.0], "meshes": ["orbit_ice_a", "orbit_ice_b", "orbit_wreck_a"], "gap": [2.0, 7.0], "loose": true, "x": [-1.0, 1.0], "scale": [0.5, 1.0], "tumble": 0.5, "areas": ["debris"]},
			{"y": [-24.0, -48.0], "meshes": ["orbit_ice_a", "orbit_ice_b", "orbit_ice_c", "orbit_wreck_a", "orbit_wreck_b"], "gap": [1.0, 4.0], "loose": true, "x": [-1.1, 1.1], "scale": [0.8, 1.8], "tumble": 0.4, "areas": ["debris"]},
			{"y": [-14.0, -40.0], "meshes": ["orbit_ice_a", "orbit_ice_c", "orbit_wreck_b"], "gap": [6.0, 18.0], "loose": true, "x": [-1.1, 1.1], "scale": [0.6, 1.3], "tumble": 0.4, "areas": ["open", "boss"]},
			# the fortress under the hull: rails, then its lower decks
			{"y": [-15.0, -15.0], "meshes": ["orbit_rail"], "gap": [0.0, 0.0], "x": -15.0, "areas": ["hull", "core"]},
			{"y": [-24.0, -24.0], "meshes": ["orbit_rail"], "gap": [0.0, 0.0], "x": 21.0, "areas": ["hull", "core", "open"]},
			{"y": [-30.0, -36.0], "meshes": ["orbit_deck_a", "orbit_deck_b", "orbit_dock"], "gap": [4.0, 14.0], "x": [-0.95, -0.35], "quarter": true, "areas": ["hull", "core"]},
			{"y": [-30.0, -36.0], "meshes": ["orbit_deck_a", "orbit_deck_b", "orbit_dock"], "gap": [8.0, 20.0], "x": [-1.0, -0.75], "quarter": true, "areas": ["boss"]},
			{"y": [-42.0, -50.0], "meshes": ["orbit_deck_b", "orbit_dock", "orbit_deck_a"], "gap": [6.0, 18.0], "x": [0.3, 0.95], "quarter": true, "areas": ["hull", "core"]},
			# habitat wheels in the open, clear of the decks
			{"y": [-32.0, -44.0], "meshes": ["orbit_wheel"], "gap": [18.0, 34.0], "x": [-0.7, 0.3], "scale": [0.8, 1.15], "turn": 0.35, "tilt": 0.35, "areas": ["open"]},
			{"y": [-32.0, -44.0], "meshes": ["orbit_wheel"], "gap": [18.0, 34.0], "x": [0.6, 0.95], "scale": [0.8, 1.0], "turn": -0.35, "tilt": 0.35, "areas": ["boss"]},
		],
		"veils": [[-38.0, 0.3, 0.035, 1.0], [-9.0, 0.16, 0.07, 1.25]],
		"dust": [[-30.0, 110, 0.12, 2.2, 1.3, 0.4], [-12.0, 60, 0.08, 3.4, 1.8, 0.4], [-4.5, 26, 0.06, 5.0, 2.6, 0.3]],
		"ground": {"untint": 0.5, "dim": 1.1, "desat": 0.5, "contrast": 1.3, "haze_amt": 0.4, "t_dim": 1.45, "t_contrast": 1.4, "t_haze_amt": 0.25},
	}


## A drifting asteroid chunk (a quarter of them big).
func _rock(g: Game) -> void:
	var big := randf() < 0.25
	g.spawn_enemy("rock", {"x": randf_range(-0.9, 0.9) * g.field_hw, "z": g.field_top - 2.5, "vx": randf_range(-1.2, 1.2), "vz": randf_range(2.5, 4.5) + Game.SCROLL * 0.3, "spin": randf_range(-1.2, 1.2), "big": big})


func build_waves(f: Formations) -> void:
	# AREA 1: debris belt
	wave("debris", f.col(0.5, -0.75, 6, 0.2, 1))
	wave("debris", f.col(0.0, 0.75, 6, 0.2, -1) + f.rammers(1.6, [-0.3], 0.2))
	wave("debris", f.swirls(0.0, -1, 5, 0.25) + f.swirls(1.2, 1, 5, 0.25), 8.0)
	wave("debris", f.vform(0.0, 1) + f.rammers(1.2, [-0.5, 0.5], 0.4) + f.vform(2.2, -1))
	# a loop round the whole screen (after GG Aleste 2)
	wave("debris", f.racers(0.0, "tl", 1, 8), 12.0)
	# side strikers: one edge, then both at once
	wave("debris", f.flankers(0.0, -1, 3) + f.pincer(1.6, 1), 7.0)
	# AREA 2: outer hull
	wave("hull", f.bulwark(0.0, 0.0) + f.col(2.0, -0.8, 4, 0.2, 1) + f.col(4.0, 0.8, 4, 0.2, -1), 12.0)
	wave("hull", f.sweep(0.0, -1, 6, 0.22) + f.sweep(1.0, 1, 6, 0.22))
	# then a train from behind
	wave("hull", f.vform(0.0, -1) + f.vform(0.8, 1) + f.vform(1.6, -1) + f.chasers(2.6, 3))
	wave("hull", f.bulwark(0.0, -0.5) + f.bulwark(1.5, 0.5), 12.0)
	wave("hull", f.racers(0.0, "tr", 1, 8), 12.0)
	wave("hull", f.swirls(0.0, -1, 5, 0.22) + f.rammers(1.0, [-0.4, 0.4], 0.3) + f.swirls(1.5, 1, 5, 0.22), 8.0)
	# open space between the hull and the core: Lazaro
	wave("open", [[0.0, "lazaro", {}]], 60.0, true)
	# AREA 3: core block
	wave("core", f.col(0.0, -0.75, 5, 0.18, 1) + f.col(0.6, 0.75, 5, 0.18, -1) + f.col(1.2, -0.55, 5, 0.18, 1) + f.col(1.8, 0.55, 5, 0.18, -1))
	wave("core", f.bulwark(0.0, 0.0) + f.rammers(2.0, [-0.6, 0.6], 0.2) + f.rammers(4.0, [0.0], 0.2), 12.0)
	wave("core", f.vform(0.0, -1) + f.vform(0.5, 1) + f.vform(1.2, -1) + f.vform(2.0, 1) + f.vform(2.5, -1))
	wave("core", f.bulwark(0.0, -0.55) + f.bulwark(1.0, 0.55) + f.swirls(3.0, -1, 4, 0.25) + f.swirls(3.5, 1, 4, 0.25), 12.0)
	# from behind and both sides
	wave("core", f.chasers(0.0, 3) + f.pincer(1.2, 2) + f.chasers(3.0, 3, -1), 8.0)
	# two trains round the loop from both top corners
	wave("core", f.racers(0.0, "tl", 1, 8) + f.racers(1.5, "tr", 1, 8), 14.0)
	wave("core", f.sweep(0.0, -1, 8, 0.18) + f.sweep(0.4, 1, 8, 0.18) + f.col(1.5, -0.7, 6, 0.2, 1), 8.0)
