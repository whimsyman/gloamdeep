shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 tint : source_color;

void vertex() {
	// Camera-facing halo centered at the sconce's mounting point.
	vec3 p = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	p.xy += VERTEX.xy;
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float d = max(0.0, 1.0 - length(UV - 0.5) * 2.0);
	float flicker = 0.9 + 0.06 * sin(TIME*9.0) + 0.04 * cos(TIME*15.7);
	ALBEDO = tint;
	ALPHA = d*d*d * flicker * 0.47;
}
