shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;
// Billboard actor from an 8-frame strip (0 down, 1 up, 2 left, 3 right,
// 4-7 the same walking).

uniform sampler2D tex : source_color, filter_nearest;
uniform int frame = 0;
uniform float flip = 0.0;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 world = base + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = mix(UV.x, 1.0 - UV.x, flip);
	vec4 c = texture(tex, vec2((float(frame) + u) / 8.0, UV.y));
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
