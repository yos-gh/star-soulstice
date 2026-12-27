shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, alpha_to_coverage;
// Enemy bullet, a flat sprite just above the play plane, drawn whole from
// distance shapes: nothing here is a still disc, every kind spins, ripples or
// burns (after the bullets of Cave's and Treasure's arcade shooters: a white
// heart, one strong colour, a dark edge, and a motion of its own).
// It is cut out with an alpha scissor so it renders in the opaque pass and
// writes depth; otherwise the background depth-of-field blurs it over empty
// space.
// INSTANCE_CUSTOM.x = style:
//   breakable (blue, hollow: a dark inside showing through moving parts)
//     1 rotor   a saw-edged ring of three blades, turning
//     3 lens    a thin ellipse, tumbling end over end
//     7 dart    a barbed head, rolling along its flight
//   unbreakable (pink to violet, solid: a white-hot heart)
//     0 pearl   a ball trailing a flame, a crescent circling in it
//     4 needle  a spindle that swells and thins, a stripe screwing down it
//     5 bloom   (HEAVY) a flower of flame, a ring of beads turning against it
//     2 drill   (IRON) a rifled steel slug, turning about its flight
//     6 hoop    (tethered: it will come back) a hollow toothed ring, a bead
// INSTANCE_CUSTOM.y = length / width of the quad.
// INSTANCE_CUSTOM.z = fuse (0 none; how far it has burned toward its burst):
//   a dial round the heart running out, and a cross blinking ever faster.
// INSTANCE_CUSTOM.w = phase: how far it has turned (rad; wraps at TAU, so it
//   is only ever multiplied by whole numbers).
// COLOR.a = flash: 1 as it leaves the gun (all white), 0 from then on.
// UV.y = 1 is the way it flies (styles 0, 2, 4, 7).

varying flat vec4 cust;
varying flat vec4 tint;

void vertex() {
	cust = INSTANCE_CUSTOM;
	tint = COLOR;
}

// 1 inside `edge`, falling off over `w`
float in_(float x, float edge, float w) {
	return smoothstep(edge, edge - w, x);
}

float line(float x, float at, float w) {
	return smoothstep(w, w * 0.4, abs(x - at));
}

void fragment() {
	int style = int(cust.x + 0.5);
	float ph = cust.w;
	vec2 d = (UV - 0.5) * 2.0;
	vec2 p = vec2(d.x, d.y * cust.y);  // in half-widths
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 c = pow(max(tint.rgb, vec3(0.0)), vec3(2.2));
	vec3 white = vec3(1.7);
	vec3 pale = c * 1.7 + vec3(0.28);
	vec3 deep = c * 0.1 + vec3(0.004, 0.004, 0.012);
	vec3 col = deep;
	float e;  // how far out it is: 1 on the outline
	if (style == 1) {
		// three blades: the edge steps in where one ends and the next begins
		float s = fract((a + ph) / TAU * 3.0);
		e = r / mix(0.7, 0.97, s);
		float ring = line(e, 0.72, 0.24);
		col = mix(col, mix(c * 0.6, pale, s * s), ring);
		// spokes curling in to the heart
		float sp = fract((a + ph) / TAU * 3.0 + r * 0.7);
		col = mix(col, c * 1.2, in_(abs(sp - 0.5), 0.17, 0.1) * in_(e, 0.62, 0.1));
		col = mix(col, white, in_(r, 0.27 + 0.04 * sin(ph * 6.0), 0.12));
	} else if (style == 3) {
		vec2 q = vec2(cos(ph) * p.x + sin(ph) * p.y, cos(ph) * p.y - sin(ph) * p.x);
		e = length(vec2(q.x / 0.97, q.y / 0.64));
		// the light runs round its rim, out to one tip and then the other
		float tip = smoothstep(0.15, 0.85, abs(q.x));
		col = mix(col, mix(c * 0.9, white, tip * tip), line(e, 0.68, 0.24));
		col = mix(col, white, in_(length(q), 0.27, 0.1));
	} else if (style == 7) {
		float w = 0.62 + 0.3 * abs(cos(ph));
		float y = d.y;
		// a barbed head over a thin tail
		float prof = y > -0.15 ? (1.0 - y) / 1.15 : mix(0.22, 0.4, (y + 1.0) / 0.85);
		e = max(abs(p.x) / max(w * prof, 0.001), abs(y));
		col = mix(col, pale, in_(e, 0.8, 0.2));
		col = mix(col, deep, in_(e, 0.5, 0.15) * step(-0.1, y));
		col = mix(col, white, in_(abs(p.x), 0.12, 0.08) * smoothstep(-0.8, 0.5, y));
	} else if (style == 4) {
		// a spindle: it swells and thins as it goes
		float w = 0.84 + 0.14 * sin(ph * 2.0);
		float y = d.y - 0.22;  // the thickest part, a little toward the head
		float prof = y > 0.0 ? sqrt(max(1.0 - y * y / 0.61, 0.0)) : pow(max(1.0 + y / 1.22, 0.0), 0.55);
		float x = p.x / max(w * prof, 0.001);
		e = abs(x);
		float stripe = fract(d.y * 1.8 + x * 0.28 + ph / TAU * 2.0);
		vec3 body = mix(c * 0.45, c * 1.5, smoothstep(-1.0, 0.2, d.y));
		body = mix(body, c * 0.22, in_(abs(stripe - 0.5), 0.17, 0.08));
		col = mix(col, body, in_(e, 0.86, 0.2));
		col = mix(col, white, in_(abs(x), 0.56, 0.2) * smoothstep(-0.6, 0.1, d.y));
	} else if (style == 5) {
		// tongues of flame swept round one way, a broken ring the other
		float s = fract((a + ph) / TAU * 7.0 - r * 0.8);
		float tongue = s < 0.75 ? s / 0.75 : (1.0 - s) / 0.25;
		e = r / mix(0.72, 0.99, tongue * tongue);
		col = mix(col, mix(c * 0.4, c * 1.8, smoothstep(0.95, 0.6, r)), in_(e, 0.92, 0.08));
		float gap = smoothstep(0.5, 0.42, abs(fract((a - ph * 2.0) / TAU * 4.0) - 0.5) + 0.12);
		col = mix(col, deep, line(r, 0.6, 0.12));
		col = mix(col, pale, line(r, 0.6, 0.07) * gap);
		// ripples running out of the heart
		float rip = fract(r * 4.0 - ph / TAU * 5.0);
		col = mix(col, mix(c * 1.2, vec3(1.7, 0.9, 0.5), rip), in_(r, 0.46, 0.05));
		col = mix(col, white, in_(r, 0.24 + 0.05 * sin(ph * 5.0), 0.12));
	} else if (style == 2) {
		// a slug seen side on: the rifling slides across it as it turns
		float nose = smoothstep(0.25, 1.0, d.y);
		float w = 0.62 * sqrt(max(1.0 - nose * nose, 0.0));
		float tail = smoothstep(-0.62, -0.7, d.y);
		w *= 0.86 + 0.14 * smoothstep(-0.7, 0.2, d.y);
		w = mix(w, 0.54 * pow((1.0 + d.y) / 0.38, 0.7) * (1.0 + 0.2 * sin(ph * 5.0 + d.y * 16.0)), tail);
		float x = clamp(p.x / max(w, 0.001), -1.0, 1.0);
		e = abs(p.x) / max(w, 0.001);
		float turn = asin(x) / PI;
		float groove = fract(turn * 1.5 + d.y * 1.3 - ph / TAU * 3.0);
		float lit = 0.25 + 0.75 * sqrt(max(1.0 - (x + 0.35) * (x + 0.35) * 0.55, 0.0));
		vec3 steel = (c * 0.07 + vec3(0.025, 0.02, 0.035)) * lit;
		// (the grooves glow hotter toward the nose)
		vec3 glow = mix(c * 0.8, c * 2.0 + vec3(0.25), smoothstep(-0.7, 0.6, d.y));
		steel = mix(steel, glow, in_(abs(groove - 0.5), 0.09, 0.06));
		steel = mix(steel, c * 0.9, smoothstep(0.62, 0.8, abs(x)) * lit);
		steel = mix(steel, white, smoothstep(0.55, 0.85, d.y));
		vec3 fire = mix(vec3(1.2, 0.16, 0.5), vec3(1.7, 1.0, 0.8), in_(abs(x), 0.55, 0.4) * smoothstep(-0.95, -0.65, d.y));
		col = mix(col, mix(steel, fire, tail), in_(e, 0.9, 0.14));
	} else if (style == 6) {
		float tooth = smoothstep(-0.2, 0.2, cos(a * 8.0 + ph * 2.0));
		e = r / mix(0.84, 0.97, tooth);
		float run = fract((a - ph * 2.0) / TAU * 2.0);
		col = mix(col, mix(c * 0.7, pale, run * run), line(r, 0.68, 0.17));
		col = mix(col, white, in_(r, 0.2, 0.1));
		if (r > 0.24 && r < 0.48) {
			e = 2.0;
		}
	} else {
		// the ball in the middle of the quad (where it hits); behind it a
		// flame of three tongues, the middle one leaping and falling back
		float back = max(-p.y, 0.0);
		float reach = 0.86 + 0.12 * sin(ph * 3.0);
		float w = 0.58 * pow(max(1.0 - back / reach, 0.0), 0.8);
		float lick = 0.5 + 0.5 * cos(p.x * 14.0 + sin(ph * 2.0) * 0.8);
		float flame = abs(p.x) / max(w, 0.001) + (1.0 - lick) * smoothstep(0.35, 0.8, back) * 0.9;
		e = r / 0.58;
		if (back > 0.0) {
			e = min(e, flame);
		}
		col = mix(col, mix(c * 1.6, c * 0.5, back), in_(e, 0.92, 0.2));
		// inside, two arms of light wound round the heart, turning
		float arm = fract((a - ph * 2.0) / TAU * 2.0 + r * 1.3);
		vec3 inner = mix(c * 0.25, white, smoothstep(0.35, 0.95, arm));
		col = mix(col, inner, in_(r, 0.49, 0.05));
		col = mix(col, white, in_(r, 0.31, 0.08));
	}
	if (cust.z > 0.0) {
		// the fuse: a dial running out round the heart, and a cross in it
		// blinking ever faster as it burns down to the burst
		float rate = mix(2.0, 11.0, cust.z * cust.z);
		float on = 0.3 + 0.7 * step(0.5, fract(TIME * rate));
		vec3 hot = vec3(2.0, 1.35, 0.55);
		col = mix(col, vec3(0.03, 0.012, 0.01), in_(r, 0.66, 0.06));
		float left = step(cust.z, fract(a / TAU + 0.25));
		col = mix(col, mix(c * 0.5, hot, left), line(r, 0.54, 0.1));
		vec2 q = vec2(cos(ph) * p.x + sin(ph) * p.y, cos(ph) * p.y - sin(ph) * p.x);
		float cross_ = max(in_(abs(q.x), 0.11, 0.06), in_(abs(q.y), 0.11, 0.06));
		col = mix(col, hot, cross_ * in_(r, 0.4, 0.08) * on);
		col = mix(col, white, in_(r, 0.17, 0.08));
	}
	col = mix(col, white, tint.a);
	ALBEDO = col;
	// a soft step one pixel wide, for the multisampling to smooth
	float px = max(fwidth(e), 0.0001);
	ALPHA = clamp((1.0 - e) / px + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * 64.0;
}
