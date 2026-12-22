shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Lamps on the structures far under stage 1 (OrbitModels): sunk into the
// haze with depth like cloud.gdshader. The colour's alpha is the kind:
// 1 = a steady window, 0.5 = a guide light (pulses run along it down the
// screen, ahead of the scroll), 0.25 = a slow beacon.

uniform float energy = 0.75;
uniform float run = 0.0;  // how far the pulses have run (world units)
uniform float t = 0.0;
uniform vec3 haze : source_color = vec3(0.07, 0.08, 0.2);
uniform float near_y = -6.0;
uniform float far_y = -56.0;
uniform float haze_max = 0.75;

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * energy;
	if (COLOR.a < 0.35) {
		c *= 0.15 + 1.1 * smoothstep(0.75, 1.0, sin(t * 2.6 + floor(w.x * 0.2) * 1.7));
	} else if (COLOR.a < 0.75) {
		float k = fract((w.z - run) / 26.0);
		c *= 0.1 + 0.6 * pow(k, 6.0) * smoothstep(1.0, 0.985, k);
	}
	float k2 = clamp((near_y - w.y) / (near_y - far_y), 0.0, 1.0) * haze_max;
	ALBEDO = mix(c, haze, k2);
}
