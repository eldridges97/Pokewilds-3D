shader_type spatial;
render_mode cull_disabled, unshaded;
// Lava in the painted build's colours: crusted dark stones at the edge with
// red-hot gaps, a bright line inside, flowing melt with yellow veins, dark
// plates with glowing seams, and bubbles.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;

// Bilinear by hand: float textures aren't filtered on every GPU, which drew
// the depth bands as 1 m squares.
float ground_h(vec2 w) {
	vec2 c = clamp(w, vec2(0.0), vec2(size - 1.001));
	ivec2 i = ivec2(floor(c));
	vec2 t = c - vec2(i);
	float a = texelFetch(ground, i, 0).r;
	float b = texelFetch(ground, i + ivec2(1, 0), 0).r;
	float d = texelFetch(ground, i + ivec2(0, 1), 0).r;
	float e = texelFetch(ground, i + ivec2(1, 1), 0).r;
	return mix(mix(a, b, t.x), mix(d, e, t.x), t.y);
}
varying vec3 wpos;
const vec3 MELT[8] = vec3[](vec3(0.478,0.094,0.063), vec3(0.659,0.141,0.102), vec3(0.816,0.227,0.102),
	vec3(0.925,0.376,0.094), vec3(0.973,0.549,0.125), vec3(0.988,0.722,0.220), vec3(1.0,0.878,0.478), vec3(1.0,0.965,0.784));
const vec3 CRUST[4] = vec3[](vec3(0.094,0.078,0.102), vec3(0.165,0.133,0.157), vec3(0.243,0.204,0.227), vec3(0.329,0.282,0.306));
// No sin(): it loses precision on phone GPUs at large coordinates.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec2 vor(vec2 p) {
	vec2 g = floor(p); float b = 9.0; float s = 9.0; float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = g + vec2(float(x), float(y));
		vec2 q = c + 0.15 + 0.7 * vec2(hash(c), hash(c + 7.3));
		float d = distance(p, q);
		if (d < b) { s = b; b = d; id = hash(c + 3.1); } else if (d < s) { s = d; }
	}
	return vec2(s - b, id);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 px = floor(wpos.xz * 16.0);
	float g = ground_h(px / 16.0);
	float dist = (wpos.y - g) * 4.0 + (vnoise(px / 6.0) - 0.5) * 0.3;
	vec3 col;
	if (dist < 0.5) {
		float gap = vor(px / vec2(11.0, 8.0)).x * 9.0;
		col = gap < 1.0 ? MELT[2] : (gap > 3.0 ? CRUST[2] : CRUST[1]);
	} else if (dist < 0.75) {
		col = MELT[5];
	} else {
		vec2 w = px * vec2(0.35, 1.1) + (vec2(vnoise(px / 50.0 + TIME * 0.05), vnoise(px / 50.0 + 3.0)) - 0.5) * 32.0;
		float n = vnoise(w / 30.0 + vec2(TIME * 0.08, 0.0));
		float heat = clamp((dist - 0.8) / 3.0, 0.0, 1.0) * 0.6 + n * 0.4;
		col = MELT[clamp(int(heat * 5.0) + 1, 2, 5)];
		if (abs(n - 0.6) < 0.011 || abs(n - 0.42) < 0.009) col = MELT[6];
		vec2 pl = vor(px / vec2(26.0, 18.0) + vec2(TIME * 0.02, 0.0));
		if (dist > 2.0 && pl.y > 0.6) col = pl.x * 20.0 < 1.2 ? MELT[5] : (pl.x * 20.0 < 3.0 ? MELT[1] : CRUST[2]);
		vec2 bc = floor(px / vec2(24.0, 18.0));
		if (hash(bc + 41.0) < 0.22) {
			vec2 c = bc * vec2(24.0, 18.0) + vec2(5.0 + floor(hash(bc + 2.0) * 14.0), 5.0 + floor(hash(bc + 9.0) * 8.0));
			float r = 1.5 + step(0.5, fract(TIME * 0.5 + hash(bc)));
			float l = distance(px, c);
			if (l <= r - 0.6) col = MELT[6]; else if (l <= r + 0.5) col = MELT[3];
		}
	}
	ALBEDO = col;
	EMISSION = col * 0.6;
}
