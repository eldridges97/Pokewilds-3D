shader_type spatial;
render_mode cull_back;
// Ground colour from the vertex; steep faces become layered rock. A coarse
// pixel grid (8 px per metre) gives the ground a pixel-art grain.

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	vec2 px = floor(wpos.xz * 8.0);
	float grain = hash(px) * 0.06 - 0.03;
	// Face normal of this triangle, so a cliff reads as rock right to its edge.
	vec3 fn = normalize(cross(dFdy(wpos), dFdx(wpos)));
	float steep = 1.0 - smoothstep(0.45, 0.65, abs(fn.y));
	if (steep > 0.0) {
		// Layered rock: bands every third of a metre, darker towards the foot
		// of each face (faces are 2 m tall).
		float band = floor(wpos.y * 3.0 + hash(vec2(floor(wpos.x * 4.0 + wpos.z * 4.0), 3.0)) * 0.5);
		float shade = 0.78 + 0.22 * fract(band * 0.37);
		float foot = fract(wpos.y / 2.0 - 0.18);
		vec3 rock = vec3(0.62, 0.52, 0.42) * shade * (0.72 + 0.28 * foot);
		rock = pow(rock, vec3(2.2));
		col = mix(col, rock, steep);
		grain *= 1.5;
	}
	// Bright lip along the top of each cliff.
	ALBEDO = col * (1.0 + grain * 2.5);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
