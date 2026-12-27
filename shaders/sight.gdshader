shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Beam guides lying just over the play plane (scripts/sight.gd): where a
// laser, a bolt or a chain of arcs is about to run.
// UV.x = distance along it (units), UV.y = across it (0 to 1; on a fan, how
// far round from its first heading to its last).
// UV2.x = part: 0 sight (following: a fine line with range ticks)
//               1 lane  (held still: as wide as what is coming, filling)
//               2 fan   (the sector a beam will sweep)
//               3 line  (a plain thin line: the marks round a spot)
// UV2.y = how much of the wait has gone (0 to 1), as the distance filled on
//   a lane. COLOR.a fades the whole.


float near(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w, w + px, abs(x - at));
}

void fragment() {
	float part = UV2.x;
	float along = UV.x;
	float v = (UV.y - 0.5) * 2.0;
	float pv = max(fwidth(v), 0.0001);
	float pa = max(fwidth(along), 0.0001);
	// light on the field, not a thing lying there: added to the picture, no
	// dark casing, edges in dashes, fills that fade away from them
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float a = 0.0;
	if (part < 0.5) {
		// short dashes standing still, a glow running out along them
		float dash = near(fract(along / 0.8) - 0.5, 0.0, 0.2, pa / 0.8);
		float run = fract(TIME * 1.6 - along / 9.0);
		float glow = 0.4 + 0.6 * pow(1.0 - run, 3.0);
		a = near(v, 0.0, 0.1, pv) * dash * glow;
		a += 0.1 * smoothstep(0.6, 0.0, abs(v)) * glow;
	} else if (part < 1.5) {
		float inside = step(abs(v), 0.9);
		float full = smoothstep(pa, -pa, along - UV2.y);  // the filled part
		// open arrowheads across it, lit by a glow running out
		float head = fract((along + abs(v) * 0.4) / 2.8);
		float mark = near(head, 0.5, 0.012, pa / 2.8) * step(abs(v), 0.62);
		float run = fract(TIME * 1.6 - along / 9.0);
		float glow = 0.3 + 0.7 * pow(1.0 - run, 3.0);
		a = inside * mix(0.03, 0.15, full) * smoothstep(0.2, 0.9, abs(v));
		a += mark * glow * mix(0.3, 0.6, full);
		float dash = near(fract(along / 1.0) - 0.5, 0.0, 0.28, pa);
		a += near(abs(v), 0.9, 0.02, pv) * dash * mix(0.4, 0.75, full);
		a += 0.4 * inside * smoothstep(0.5, 0.0, abs(along - UV2.y));  // the front
	} else if (part < 2.5) {
		// range arcs in dashes, and bands sweeping round the way the beam will go
		float arc = (fract(along / 3.0) - 0.5) * 3.0;
		float dash = step(0.5, fract(UV.y * 24.0));
		float band = fract(UV.y * 4.0 - TIME * 1.6);
		a = 0.03 + 0.16 * band * band + 0.4 * near(arc, 0.0, 0.03, pa) * dash;
		a = max(a, 0.7 * near(UV.y, 1.0, 0.004, fwidth(UV.y)) * step(0.45, fract(along)));
		a *= smoothstep(0.0, 2.5, along);
	} else {
		a = near(v, 0.0, 0.4, pv) * 0.9;
	}
	ALBEDO = c * 1.15;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
