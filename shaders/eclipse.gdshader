shader_type canvas_item;
render_mode blend_premul_alpha;
// The sun behind the title: a black disc with a corona, its light breaking
// out at one point of the rim, and a ray through that point on the slant.

uniform float t = 0.0;
uniform float open = 1.0;
const float R = 0.26; // the disc, of the square

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

float ring_noise(float a, float n) {
	// noise around the circle, seamless (n cells)
	float x = a / TAU * n;
	float i = floor(x);
	float f = smoothstep(0.0, 1.0, x - i);
	return mix(hash(mod(i, n)), hash(mod(i + 1.0, n)), f);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float a = atan(p.y, p.x) + PI;
	float d = r - R;
	float rays = 0.45 + 0.55 * ring_noise(mod(a + t * 0.03, TAU), 26.0);
	rays *= 0.6 + 0.4 * ring_noise(mod(a - t * 0.05, TAU), 61.0);
	float fade = smoothstep(0.5, 0.36, r);
	float corona = d > 0.0 ? exp(-d * 15.0) * rays * fade : 0.0;
	float rim = exp(-abs(d) * 170.0);
	// the break of light, up on the slant
	vec2 dir = normalize(vec2(0.447, -0.894));
	vec2 q = p - dir * R;
	float side = 0.5 + 0.5 * dot(normalize(p + 1e-5), dir);
	float spark = exp(-length(q) * 26.0) * 1.3;
	float along = dot(q, dir);
	float across = abs(dot(q, vec2(-dir.y, dir.x)));
	float ray = exp(-across * 260.0) * exp(-abs(along) * 9.0) * fade;
	float flare = exp(-abs(q.y) * 300.0) * exp(-abs(q.x) * 11.0);
	vec3 c = mix(vec3(0.25, 0.5, 1.0), vec3(1.0, 0.82, 0.5), side) * corona * (0.35 + 0.9 * side);
	c += mix(vec3(0.3, 0.6, 1.0), vec3(1.0, 0.95, 0.85), side) * rim * (0.25 + 0.9 * side * side);
	c += vec3(1.0, 0.94, 0.82) * (spark + ray * 0.8 + flare * 0.7);
	float disc = smoothstep(0.004, -0.004, d) * 0.97;
	COLOR = vec4(c * open, disc * open);
}
