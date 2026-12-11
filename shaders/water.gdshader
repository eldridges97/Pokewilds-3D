shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix;
// Clear sea: tinted, see-through; pixel ripples drift slowly.

varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 px = floor(wpos.xz * 8.0);
	float t = floor(TIME * 3.0);
	float glint = step(0.985, hash(px + vec2(t * 7.0, t * 3.0)));
	ALBEDO = vec3(0.25, 0.55, 0.85) + glint * 0.35;
	ALPHA = 0.55 + glint * 0.3;
}
