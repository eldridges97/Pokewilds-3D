shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
// Lakes and rivers. Steep parts are falls: white water streaming down.
// Foam rings the banks where the water is shallow.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform float size = 320.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = floor(wpos.xz * 8.0) / 8.0;
	float g = texture(ground, (px + 0.5) / size).r;
	float depth = wpos.y - g;
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	float steep = 1.0 - smoothstep(0.55, 0.85, abs(fn.y));
	vec3 col = mix(vec3(0.30, 0.66, 0.86), vec3(0.15, 0.38, 0.68), smoothstep(0.2, 2.0, depth));
	float a = mix(0.7, 0.92, smoothstep(0.2, 2.0, depth));
	float tick = floor(TIME * 3.0);
	float glint = step(0.985, hash(px * 8.0 + vec2(tick * 5.0, tick * 9.0)));
	col = mix(col, vec3(1.0), glint * 0.35);
	// Falls: streaks running down the face.
	float column = hash(vec2(floor(wpos.x * 8.0 + wpos.z * 8.0), 1.0));
	float streak = step(0.55, fract(wpos.y * 1.5 + TIME * 2.2 + column));
	vec3 fall = mix(vec3(0.70, 0.88, 0.95), vec3(1.0), streak);
	col = mix(col, fall, steep);
	a = mix(a, 0.95, steep);
	// Foam where it meets the bank.
	float foam = step(depth, 0.06 + 0.03 * sin(TIME * 2.0 + px.x + px.y));
	col = mix(col, vec3(1.0), foam * 0.5);
	ALBEDO = col;
	ALPHA = a;
}
