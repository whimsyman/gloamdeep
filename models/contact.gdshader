shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

void vertex() {
	// The parent can pitch during a wind-up. Keep the shadow horizontal.
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world.y = MODEL_MATRIX[3].y + 0.022;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float radial = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.011,0.007,0.009);
	ALPHA = (1.0 - smoothstep(0.07,1.0,radial)) * 0.62;
}
