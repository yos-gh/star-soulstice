shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The gas giant under stage 1 (Backdrop "giant"): seen from low orbit, its
// cloud bands run past below with the scroll. The pattern lies on an
// endless flat map wrapped over the near side of the sphere (`flow` moves
// it down the screen), so no two stretches are alike: slanted bands of
// uneven width, frayed by turbulence, wound up round storms. It does its
// own lighting, so each area can turn the terminator (`light`): the night
// side is dark, with sheet lightning deep in the clouds. Kept dim and soft:
// it is scenery.

uniform vec3 deep : source_color = vec3(0.13, 0.13, 0.24);
uniform vec3 mid : source_color = vec3(0.27, 0.25, 0.38);
uniform vec3 pale : source_color = vec3(0.55, 0.46, 0.44);
uniform vec3 storm : source_color = vec3(0.6, 0.4, 0.36);
uniform vec3 rim_col : source_color = vec3(0.45, 0.6, 0.95);
uniform vec3 light = vec3(0.4, 0.8, 0.3);
uniform float flow = 0.0;  // how far the map has run (map units)
uniform float t = 0.0;  // seconds, for the slow boil and the lightning
uniform float scale = 7.0;  // map units per radian
uniform float gain = 0.36;

varying vec3 n;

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

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.03 + 7.1) * 0.28 + noise(p * 4.1 + 3.7) * 0.15 + noise(p * 8.3 + 1.9) * 0.07;
}

void vertex() {
	n = normalize(VERTEX);
}

void fragment() {
	vec3 nn = normalize(n);
	// the map: distance from the top of the sphere along its surface
	float th = acos(clamp(nn.y, -1.0, 1.0));
	vec2 q = nn.xz / max(length(nn.xz), 0.0001) * th * scale;
	q.y -= flow;
	// the bands slant across the flight
	const float CA = 0.94;
	const float SA = 0.342;
	vec2 p = vec2(q.x * CA + q.y * SA, -q.x * SA + q.y * CA);
	// storms: one in some of the cells, winding the bands up round it
	float eye = 0.0;
	float wall = 0.0;
	vec2 cell = floor(p / vec2(5.0, 3.6));
	for (int k = 0; k < 9; k++) {
		vec2 c = cell + vec2(float(k % 3), float(k / 3)) - 1.0;
		float h = hash(c + 17.3);
		if (h < 0.62) {
			continue;
		}
		vec2 at = (c + 0.3 + 0.4 * vec2(hash(c + 3.1), hash(c + 8.7))) * vec2(5.0, 3.6);
		float r = 0.45 + 1.1 * (h - 0.62) / 0.38;
		vec2 d = (p - at) / vec2(1.55, 1.0);
		float l = length(d) / r;
		if (l < 1.8) {
			float w = smoothstep(1.8, 0.0, l);
			float a = w * w * (3.2 + 0.4 * sin(t * 0.13 + h * 40.0));
			d = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d;
			p = at + d * vec2(1.55, 1.0);
			eye = max(eye, smoothstep(0.75, 0.25, l));
			wall = max(wall, smoothstep(0.5, 0.85, l) * smoothstep(1.25, 0.95, l));
		}
	}
	// bands, their edges frayed; the fraying creeps along them
	float b = p.y + (noise(vec2(p.x * 0.5 + t * 0.05, p.y * 1.1)) - 0.5) * 0.9 + (noise(vec2(p.x * 1.7 - t * 0.09, p.y * 3.1)) - 0.5) * 0.36;
	float h = noise(vec2(b * 0.95, 3.7)) * 0.62 + noise(vec2(b * 2.6, 9.1)) * 0.38;
	vec3 c = mix(deep, mid, smoothstep(0.24, 0.5, h));
	c = mix(c, pale, smoothstep(0.52, 0.78, h));
	// filaments drawn out along the bands, lost toward the limb
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fil = fbm(vec2(p.x * 0.8 + t * 0.03, b * 4.5));
	c *= mix(1.0, 0.25 + 1.5 * fil, smoothstep(0.1, 0.5, ndv));
	c = mix(c, storm * (0.7 + 0.6 * fil), eye * 0.75);
	c = mix(c, pale * 1.15, wall * 0.45);
	// day and night
	vec3 L = normalize(light);
	float ndl = dot(nn, L);
	float day = smoothstep(-0.12, 0.75, ndl);
	vec3 col = c * (0.05 + 0.95 * day) * gain;
	// the air: a bright lit edge, haze thickening toward it
	float air = pow(1.0 - ndv, 3.0);
	col = mix(col, rim_col * 0.3 * (0.05 + day), clamp(air, 0.0, 1.0) * 0.85);
	// sheet lightning under the night clouds
	vec2 lc = floor(p * 0.7);
	float beat = floor(t * 1.7 + hash(lc) * 9.0);
	float on = step(0.93, hash(lc + beat * 1.37));
	float ph = fract(t * 1.7 + hash(lc) * 9.0);
	float glow = on * exp(-ph * 5.0) * (0.6 + 0.4 * sin(ph * 60.0));
	float spot = smoothstep(0.75, 0.0, length(fract(p * 0.7) - 0.5) * 1.6);
	col += rim_col * vec3(0.9, 0.75, 1.0) * glow * spot * fil * (1.0 - day) * 0.5;
	ALBEDO = max(col, vec3(0.0));
}
