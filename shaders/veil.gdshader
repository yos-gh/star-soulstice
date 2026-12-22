shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// A thin sheet of drifting dust between two depths of the scenery
// (Backdrop "veils"): wisps drawn out along the flight. It parts the
// layers (what is under it pales a little) and slides over them.

uniform vec3 col : source_color = vec3(0.3, 0.3, 0.45);
uniform float amount = 0.2;
uniform float off = 0.0;  // world units run so far
uniform float grain = 0.05;

varying vec2 w;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = vec2(w.x, (w.y - off) * 0.32) * grain;
	p.x += (noise(p * 0.7) - 0.5) * 1.2;
	float f = noise(p) * 0.5 + noise(p * vec2(2.7, 2.1) + 5.3) * 0.3 + noise(p * vec2(6.5, 4.3) + 1.7) * 0.2;
	ALBEDO = col;
	ALPHA = smoothstep(0.42, 0.85, f) * amount;
}
