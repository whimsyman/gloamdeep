shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2DArray stone_tiles : source_color, filter_nearest_mipmap, repeat_enable;

void vertex() {
	// Flame tips dance independently even inside one static chunk.
	if (UV2.y > 1.5 && UV2.y < 2.0) {
		float phase = TIME * 9.0 + VERTEX.x * 2.2 + VERTEX.z;
		VERTEX.y += 0.035 * sin(phase) + 0.02 * sin(phase * 2.37);
		VERTEX.x += 0.025 * cos(phase);
	}
	if (UV2.y >= 2.0 && UV2.y < 4.0) {
		float age = fract(TIME * 0.65 + UV2.y);
		VERTEX.y += age * 1.1;
		VERTEX.xz += vec2(sin(UV2.y * 10.0 + TIME * 3.0), cos(UV2.y * 23.0)) * age * 0.22;
	}
}

void fragment() {
	vec4 t = texture(stone_tiles, vec3(UV, UV2.x));
	if (t.a < 0.45) { discard; }
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) { tint = pow(tint, vec3(2.2)); }
	float emission = UV2.y;
	// Bits encode wall adjacency. Darkened seams ground the wall trim.
	if (emission > 15.0) {
		int mask = int(emission + 0.5) - 16;
		vec4 sides = vec4(UV.x, 1.0 - UV.x, UV.y, 1.0 - UV.y);
		vec4 open = vec4(ivec4(mask & 1, mask & 2, mask & 4, mask & 8));
		float occlusion = dot(step(vec4(0.5), open), 1.0 - smoothstep(vec4(0.0), vec4(0.31), sides));
		tint *= max(0.28, 1.0 - occlusion * 0.48);
		emission = 0.0;
	}
	if (UV2.y > 1.95 && UV2.y < 4.0) {
		float fade = 1.0 - fract(TIME * 0.65 + UV2.y);
		if (fade < 0.45) { discard; }
		tint *= fade;
		emission = 1.5 * fade;
	}
	// Shallow water and magma use individual pixel glints.
	if (UV2.x > 8.5 && UV2.x < 9.5) {
		vec2 grid = floor(UV * 64.0);
		float ripple = sin(grid.y * 0.47 + TIME * 1.6 + sin(grid.x * 0.098 + TIME)) + cos(grid.y * 1.67 + grid.x * 0.20 - TIME);
		t.rgb *= (ripple > 1.87) ? 1.9 : (ripple > 1.3) ? 1.31 : 0.97;
		emission = 0.21;
	}
	if (UV2.x > 6.5 && UV2.x < 7.5) {
		emission = 0.64 + 0.1 * sin(TIME * 2.1);
	}
	ALBEDO = tint * t.rgb;
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * emission;
}
