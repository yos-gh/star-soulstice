shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
// The air glowing past the edge of the gas giant (Backdrop "giant"): the
// far side of a slightly larger sphere, brightest at the planet's limb,
// gone at its own edge, and only on the day side.

uniform vec3 rim_col : source_color = vec3(0.45, 0.6, 0.95);
uniform vec3 light = vec3(0.4, 0.8, 0.3);
uniform float edge = 0.33;  // the facing at the planet's limb: sqrt(1 - 1 / size^2)
uniform float gain = 0.3;

varying vec3 n;

void vertex() {
	n = normalize(VERTEX);
}

void fragment() {
	float f = clamp(abs(dot(normalize(NORMAL), VIEW)) / edge, 0.0, 1.0);
	float day = smoothstep(-0.25, 0.6, dot(normalize(n), normalize(light)));
	ALBEDO = rim_col * f * f * f * day * gain;
}
