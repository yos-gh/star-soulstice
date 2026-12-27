shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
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

const float LEAN = 0.5;  // the overlay's one slant (Ui.LEAN)

float near(float x, float at, float w, float px) {
	return 1.0 - smoothstep(w, w + px, abs(x - at));
}

void fragment() {
	float part = UV2.x;
	float along = UV.x;
	float v = (UV.y - 0.5) * 2.0;
	float pv = max(fwidth(v), 0.0001);
	float pa = max(fwidth(along), 0.0001);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = c * 1.5;
	float a = 0.0;
	if (part < 0.5) {
		// dashes running out along it, a tick across every two units
		float run = fract(along / 1.5 - TIME * 3.0);
		float dash = 0.3 + 0.7 * smoothstep(0.75, 0.68, run);
		a = near(v, 0.0, 0.13, pv) * dash;
		float at = (fract(along / 2.0 + 0.5) - 0.5) * 2.0;
		a = max(a, near(at, 0.0, 0.03, pa) * step(abs(v), 0.75) * 0.65);
		float dark = near(v, 0.0, 0.36, pv) * 0.4;
		col = mix(vec3(0.0), col, a / max(max(a, dark), 0.001));
		a = max(a, dark);
	} else if (part < 1.5) {
		float edge = near(abs(v), 0.9, 0.05, pv);
		float inside = step(abs(v), 0.9);
		float full = smoothstep(pa, -pa, along - UV2.y);  // the filled part
		float stripe = fract((along + v * LEAN) / 1.1 - TIME * 2.2);
		float hatch = smoothstep(0.42, 0.36, abs(stripe - 0.5) * 2.0);
		a = inside * mix(0.07 + 0.1 * hatch, 0.2 + 0.26 * hatch, full);
		// the front of the filling, and a fine line down the middle
		float front = near(along, UV2.y, 0.07, pa) * inside;
		a = max(a, near(v, 0.0, 0.03, pv) * 0.6);
		a = max(a, max(edge * mix(0.75, 1.0, full), front));
		col *= 1.0 + 0.6 * front;
	} else if (part < 2.5) {
		// range arcs, and bands sweeping round the way the beam will go
		float arc = (fract(along / 3.0) - 0.5) * 3.0;
		float band = fract(UV.y * 4.0 - TIME * 1.6);
		float sweep = band * band * step(UV.y, 1.0);
		a = 0.05 + 0.13 * sweep + 0.3 * near(arc, 0.0, 0.03, pa);
		a = max(a, 0.8 * near(UV.y, 1.0, 0.004, fwidth(UV.y)));
		a *= smoothstep(0.0, 2.5, along);
	} else {
		a = near(v, 0.0, 0.5, pv);
		col = mix(vec3(0.0), col, a);
		a = max(a, 0.45);
	}
	ALBEDO = col;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
