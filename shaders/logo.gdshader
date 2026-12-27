shader_type canvas_item;
// The title's letters (TitleScreen): steel to ice from top to bottom with a
// dark horizon through the middle, hairline scan cuts in the lower half, and
// a light that crosses them on the slant every few seconds.

uniform float top_y = 0.0;
uniform float bottom_y = 100.0;
uniform float shine = -1000.0; // where the light is, in pixels along x
uniform float open = 1.0; // 0 to 1: the letters wipe in on the slant
uniform float width = 960.0;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float a = COLOR.a;
	float v = clamp((at.y - top_y) / (bottom_y - top_y), 0.0, 1.0);
	vec3 upper = mix(vec3(1.0), vec3(0.45, 0.78, 1.0), smoothstep(0.0, 0.52, v));
	vec3 lower = mix(vec3(0.1, 0.24, 0.5), vec3(0.95, 0.99, 1.0), smoothstep(0.52, 1.0, v));
	vec3 c = v < 0.52 ? upper : lower;
	float cut = step(0.62, v) * step(0.72, fract((at.y - top_y) / 5.0));
	c *= 1.0 - 0.45 * cut;
	float x = at.x + (at.y - top_y) * 0.5;
	c += vec3(1.0, 0.86, 0.55) * exp(-pow((x - shine) / 26.0, 2.0)) * 0.9;
	float edge = open * (width + 260.0) - x;
	a *= smoothstep(0.0, 40.0, edge);
	c += vec3(0.4, 0.9, 1.0) * exp(-abs(edge) / 30.0) * (1.0 - open);
	COLOR = vec4(c, a);
}
