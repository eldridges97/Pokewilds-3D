shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Lakes and rivers in the painted build's river colours: clear teal-blue,
// deeper in the middle, a caustic net near the banks, drifting light
// dashes; falls stream white down steep faces.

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
global uniform float daylight;

const vec3 RIVER[6] = vec3[](vec3(0.604,0.847,0.839), vec3(0.455,0.769,0.816), vec3(0.345,0.659,0.784),
	vec3(0.275,0.549,0.737), vec3(0.227,0.455,0.667), vec3(0.180,0.369,0.588));
const float BAYER[16] = float[](0.,8.,2.,10.,12.,4.,14.,6.,3.,11.,1.,9.,15.,7.,13.,5.);
// No sin(): it loses precision on phone GPUs at large coordinates.
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Two rotated octaves, so the depth bands don't follow a square grid.
float soft_noise(vec2 p) {
	vec2 a = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec2 b = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * p * 2.3 + 7.1;
	return vnoise(a) * 0.65 + vnoise(b) * 0.35;
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = floor(wpos.xz * 16.0);
	float g = ground_h(px / 16.0);
	float depth = wpos.y - g;
	float bay = BAYER[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))] / 16.0;
	float d = clamp(depth / 2.5 + (soft_noise(px / 50.0) - 0.5) * 0.3, 0.0, 1.0);
	vec3 col = RIVER[clamp(int(floor(d * 5.0 + 0.3 + (bay - 0.5) * 0.5)), 0, 5)];
	float k = 1.0 - smoothstep(0.0, 1.2, depth);
	if (k > 0.05) {
		vec2 q = px / 9.0 + vec2(TIME * 0.4, TIME * 0.2);
		float c = abs(sin(q.x + sin(q.y * 1.3) * 1.7) + sin(q.y * 0.9 + sin(q.x * 1.1) * 1.9));
		if (c < 0.18 * k + 0.03) col = mix(col, vec3(0.94, 1.0, 0.97), 0.35);
	}
	// Drifting light dashes.
	float row = floor(px.y / 5.0);
	float dash = floor((px.x + TIME * 6.0) / 22.0);
	if (mod(px.y, 5.0) == 0.0 && hash(vec2(dash, row)) < 0.45 && fract((px.x + TIME * 6.0) / 22.0) < 0.2) col = mix(col, vec3(0.95, 1.0, 0.98), 0.35);
	float a = mix(0.7, 0.92, d);
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	float steep = 1.0 - smoothstep(0.55, 0.85, abs(fn.y));
	// Falls: pixel columns across the face, each with its own streaks of
	// white sliding down at its own pace; a white lip at the crest.
	vec2 tang = normalize(vec2(-fn.z, fn.x) + vec2(1e-4));
	float cid = floor(dot(wpos.xz, tang) * 16.0);
	float ch = hash(vec2(cid, 3.0));
	float flow = fract(wpos.y * (0.6 + 0.5 * ch) + TIME * (1.4 + 0.8 * ch) + ch * 7.0);
	vec3 fall = mix(vec3(0.62, 0.84, 0.93), vec3(0.95, 0.99, 1.0), step(0.45 + 0.25 * hash(vec2(cid, 9.0)), flow));
	if (hash(vec2(cid, 5.0)) < 0.18) fall = mix(fall, vec3(0.45, 0.70, 0.85), 0.5);
	col = mix(col, fall, steep);
	float crest = smoothstep(0.2, 0.5, steep) * (1.0 - smoothstep(0.6, 0.9, steep));
	col = mix(col, vec3(0.96, 1.0, 1.0), crest * 0.7);
	a = mix(a, 0.93, steep);
	if (depth < 0.05) col = mix(col, vec3(0.85, 0.97, 0.95), 0.5);
	ALBEDO = col * daylight;
	ALPHA = a;
}
