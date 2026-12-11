shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;
// Pokémon overworld sheet from the 2D build: 6 frames, 0-1 side (facing
// left), 2-3 back, 4-5 front. Right is the side frames flipped.
uniform sampler2D tex : source_color, filter_nearest;
uniform int frame = 4;
uniform float flip = 0.0;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	// Upright (not leaning back with the camera) so the head never sinks into a
	// cliff or slope behind; stretched so it looks the same height on screen,
	// and nudged toward the camera so uphill ground doesn't cut the feet.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float tall = 1.0 / max(INV_VIEW_MATRIX[1].y, 0.35);
	vec3 world = base + right * VERTEX.x + vec3(0.0, VERTEX.y * tall, 0.0);
	world += normalize(INV_VIEW_MATRIX[3].xyz - world) * 0.45;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float u = mix(UV.x, 1.0 - UV.x, flip);
	vec4 c = texture(tex, vec2((float(frame) + u) / 6.0, UV.y));
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
