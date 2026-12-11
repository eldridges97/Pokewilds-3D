shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// The sea in the painted build's colours: depth bands from the shore out,
// dithered; sand showing through the first shallows; a caustic net in the
// shallows; lace foam at the waterline that comes and goes with the tide.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;
uniform float tide = 0.0;
varying vec3 wpos;
global uniform float daylight;

const vec3 DEEP[9] = vec3[](vec3(0.769,0.910,0.824), vec3(0.604,0.863,0.792), vec3(0.455,0.808,0.776),
	vec3(0.322,0.722,0.761), vec3(0.235,0.596,0.729), vec3(0.184,0.478,0.682), vec3(0.149,0.369,0.612),
	vec3(0.118,0.290,0.525), vec3(0.094,0.235,0.439));
const float BAYER[16] = float[](0.,8.,2.,10.,12.,4.,14.,6.,3.,11.,1.,9.,15.,7.,13.,5.);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = floor(wpos.xz * 16.0);
	vec2 uv = (px / 16.0 + 0.5) / size;
	float g = texture(ground, uv).r;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) g = -12.0;
	float depth = tide - g;
	if (depth < -0.02) discard;
	float bay = BAYER[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))] / 16.0;
	float d = clamp(depth / 7.0 + (vnoise(px / 40.0) - 0.5) * 0.25, 0.0, 1.0);
	int idx = clamp(int(floor(d * 8.0 + 0.3 + (bay - 0.5) * 0.5)), 0, 8);
	vec3 col = DEEP[idx];
	float a = mix(0.55, 0.95, smoothstep(0.0, 3.0, depth));
	// Caustic net over the shallows, drifting.
	float k = 1.0 - smoothstep(0.0, 2.0, depth);
	if (k > 0.05) {
		vec2 q = px / 9.0 + vec2(TIME * 0.4, TIME * 0.2);
		float c = abs(sin(q.x + sin(q.y * 1.3) * 1.7) + sin(q.y * 0.9 + sin(q.x * 1.1) * 1.9));
		if (c < 0.18 * k + 0.04) col = mix(col, vec3(0.94, 1.0, 0.97), 0.35);
	}
	// Lace foam along the waterline.
	float edge = depth + (vnoise(px / 6.0 + TIME * 0.3) - 0.5) * 0.06;
	if (edge < 0.05) { col = vec3(0.97, 1.0, 0.99); a = 0.95; }
	else if (edge < 0.16) {
		float fade = 1.0 - (edge - 0.05) / 0.11;
		vec2 f = px / vec2(4.5, 3.2) + TIME * 0.2;
		float lace = abs(sin(f.x + sin(f.y * 1.7) * 1.3) * sin(f.y + sin(f.x * 1.3)));
		if (lace < 0.45 * fade) { col = fade > 0.4 ? vec3(0.95, 1.0, 0.98) : vec3(0.86, 0.96, 0.94); a = 0.9; }
	}
	ALBEDO = col * daylight;
	ALPHA = a;
}
