shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A sprite lying flat (lily pads on the water).
uniform sampler2D tex : source_color, filter_nearest;
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
