shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;
// Billboard sprite standing on its base point (trees, actors). Faces the
// camera fully, like Gen 5's overworld sprites.

uniform sampler2D tex : source_color, filter_nearest;
uniform float sway = 0.0;
uniform bool seasonal = false;
global uniform float season;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = base + right * VERTEX.x * sx + up * VERTEX.y * sy;
	// Grass and reeds lean in the wind, tops only.
	world += right * sway * VERTEX.y * sin(TIME * 2.0 + base.x * 0.7 + base.z * 0.3);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.9) discard;
	vec3 col = c.rgb;
	if (seasonal && col.g > col.r && col.g > col.b) {
		if (season > 1.5 && season < 2.5) col = mix(col, vec3(col.g * 1.05, col.g * 0.62, col.b * 0.4), 0.75);
		else if (season > 2.5) col = mix(col, vec3(0.9, 0.94, 1.0) * (0.75 + col.g * 0.4), 0.6);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
