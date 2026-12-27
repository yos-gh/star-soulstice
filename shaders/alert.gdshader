shader_type canvas_item;
render_mode blend_mix, unshaded;
// The wash behind a boss's alert (BossAlert), over the whole screen: edges
// that burn red on every beat of the siren, a fine slanted mesh in them, a
// scan line that falls with the beat, the dark slab behind the words with
// slanted ends of light, and a hazard tape along each side of the slab.

uniform vec2 size = vec2(960.0, 720.0);
uniform float t = 0.0;
uniform float beat = 0.0;  // 1 on a beat of the siren, falling to 0
uniform float since = 0.0;  // seconds since that beat
uniform float slab = 0.0;  // how far the slab is open, 0 to 1
uniform float slab_a = 0.74;
uniform float tape = 0.0;  // how far the tapes have run in, 0 to 1
uniform float edge = 1.0;  // strength of the edges
uniform float mid_y = 330.0;
uniform float half_h = 150.0;
uniform float tape_h = 26.0;
uniform vec4 deep : source_color = vec4(0.16, 0.0, 0.01, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.13, 0.05, 1.0);
uniform vec4 tint : source_color = vec4(0.86, 0.05, 0.04, 1.0);  // the tapes
uniform vec4 lit : source_color = vec4(1.0, 0.86, 0.8, 1.0);  // white-hot
uniform float lean = 0.0;  // of the mesh and the blades of light

const float LEAN = 0.5;  // of the tapes' stripes (Ui.LEAN)

// `c` (alpha `a`) laid over what is there
vec4 over(vec4 base, vec3 c, float a) {
	float o = a + base.a * (1.0 - a);
	return vec4(o > 0.0 ? (c * a + base.rgb * base.a * (1.0 - a)) / o : vec3(0.0), o);
}

void fragment() {
	vec2 p = UV * size;
	vec4 o = vec4(0.0);

	// the edges, over a screen a little darkened
	o = over(o, vec3(0.03, 0.0, 0.0), 0.3 * edge * slab);
	vec2 q = abs(UV - 0.5) * 2.0;
	float v = pow(clamp(length(pow(q, vec2(2.4))), 0.0, 1.4), 1.6);
	o = over(o, hot.rgb * (0.55 + 0.45 * beat), clamp(v * (0.22 + 0.5 * beat), 0.0, 0.8) * edge);
	float lean_x = p.x + p.y * lean;
	vec2 cell = abs(fract(vec2(lean_x, p.x * lean - p.y) / 22.0) - 0.5);
	float mesh = smoothstep(0.455, 0.49, max(cell.x, cell.y));
	o = over(o, mix(hot.rgb, lit.rgb, 0.2), mesh * v * (0.12 + 0.4 * beat) * edge);
	// the scan line, falling from the beat on
	float sy = since * size.y * 2.6;
	float tail = (sy - p.y) / 150.0;
	float scan = step(0.0, tail) * pow(clamp(1.0 - tail, 0.0, 1.0), 3.0);
	o = over(o, mix(hot.rgb, lit.rgb, 0.3), scan * 0.16 * edge * step(sy, size.y + 150.0));

	// the slab
	float h = half_h * slab;
	float d = abs(p.y - mid_y);
	if (d < h) {
		float k = d / half_h;
		vec3 c = mix(deep.rgb * (1.0 + 1.6 * beat), deep.rgb * 0.35, k);
		c += hot.rgb * 0.05 * step(0.5, fract(p.y / 4.0));
		// blades of light running through it both ways
		float run = fract((lean_x - t * 520.0 * sign(p.y - mid_y)) / 460.0);
		c += hot.rgb * 0.16 * smoothstep(0.62, 1.0, run) * smoothstep(0.1, 1.0, k);
		o = over(o, c, slab_a);
	}

	// the tapes, from opposite sides, along the slab's edges
	float up = step(p.y, mid_y);
	float ty = d - h - 5.0;
	float th = tape_h * slab;
	if (ty > 0.0 && ty < th) {
		float along = mix(size.x - p.x, p.x, up) + (up * 2.0 - 1.0) * ty * LEAN;
		float in_front = tape * (size.x + 60.0);
		if (along < in_front) {
			float s = fract((p.x + p.y * LEAN + t * 70.0 * (up * 2.0 - 1.0)) / 46.0);
			float stripe = smoothstep(0.0, 0.03, s) - smoothstep(0.5, 0.53, s);
			vec3 c = mix(vec3(0.03, 0.0, 0.0), mix(tint.rgb, lit.rgb, 0.3 * beat), stripe);
			// (white-hot where it is still running in)
			c = mix(c, lit.rgb, smoothstep(160.0, 0.0, in_front - along) * step(tape, 0.999));
			o = over(o, c, 0.86);
		}
	}
	// a hairline inside and outside
	float hair = 1.0 - smoothstep(0.6, 1.4, min(abs(d - h - 1.0), abs(d - h - th - 9.0)));
	o = over(o, mix(hot.rgb, lit.rgb, 0.7 * beat), hair * step(0.02, slab));

	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
