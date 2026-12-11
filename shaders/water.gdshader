shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// The sea: clear turquoise over the sand, deep blue further out, a line of
// foam that breathes along the shore. Depth comes from the island's ground
// height texture.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = floor(wpos.xz * 8.0) / 8.0;
	vec2 uv = (px + 0.5) / size;
	float g = texture(ground, uv).r;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) g = -8.0;
	float depth = -g;
	if (depth < -0.02) discard;
	vec3 shallow = vec3(0.45, 0.85, 0.85);
	vec3 deep = vec3(0.13, 0.36, 0.68);
	float t = smoothstep(0.0, 4.0, depth);
	vec3 col = mix(shallow, deep, t);
	float a = mix(0.45, 0.92, t);
	float wave = 0.07 + 0.05 * sin(TIME * 1.3 + hash(floor(px * 0.5)) * 0.6 + (px.x + px.y) * 0.15);
	float foam = step(depth, wave);
	float tick = floor(TIME * 3.0);
	float glint = step(0.988, hash(px * 8.0 + vec2(tick * 7.0, tick * 3.0))) * (1.0 - foam);
	ALBEDO = mix(col, vec3(1.0), max(foam * 0.85, glint * 0.4));
	ALPHA = max(a, foam * 0.9);
}
