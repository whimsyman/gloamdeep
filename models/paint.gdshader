shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool foreground = false;
uniform float hurt = 0.0;
uniform vec4 dye : source_color = vec4(1.0);
uniform vec3 pigment = vec3(-1.0);
uniform float bleeding = 0.0;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Keep the camera rig self-occluding without clipping it on nearby walls.
	if (foreground) {
		POSITION.xy *= 1.37638 / abs(PROJECTION_MATRIX[1][1]);
		POSITION.z = mix(POSITION.z, POSITION.w, 0.96);
	}
}

float grit(vec3 cell) {
	vec3 p = fract(cell * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	// Stable object-space texels keep the grime pinned to animated bones.
	vec3 p = floor(local_pos * (foreground ? 3.2 : 6.5));
	float fine = grit(p);
	float fleck = grit(floor(p * 0.48));
	float stain = grit(floor(p * vec3(0.24,0.12,0.2)));
	float streak = grit(floor(p * vec3(0.92,0.078,0.8)));
	float wear = 0.69 + fine*0.26 + fleck*0.19 + streak*0.12;
	wear -= 0.22 * step(fine + fleck * 0.61 + stain * 0.37,0.48);
	wear *= 0.81 + 0.21*stain + 0.08*local_normal.y;
	float glow = COLOR.a;
	vec3 color = COLOR.rgb * dye.rgb;
	float luma = dot(color,vec3(0.27,0.65,0.08));
	float metal = smoothstep(-0.08,0.09,color.b-color.r) * smoothstep(0.24,0.69,luma);
	float thread = 1.0 - smoothstep(0.015,0.13,distance(color,pigment));
	color = mix(vec3(luma),color,0.48+glow*0.48+thread*0.68);
	color *= mix(vec3(1.08,0.95,0.75),vec3(1.0),clamp(stain+glow,0.,1.));
	color *= floor(mix(wear,1.0,glow)*32.0)/32.0;
	color *= 1.0 + thread*0.32;
	float wet = 0.0;
	if (bleeding > 0.0) {
		float patches = grit(floor(p*vec3(0.075,0.054,0.075)));
		float pool = 0.56*patches + 0.18*stain + streak*0.21 + 0.05*fine;
		wet = smoothstep(1.04 - bleeding*0.47,1.08 - bleeding*0.47,pool)*(1.0 - glow);
		color = mix(color,vec3(0.26+0.31*fleck,0.045,0.046)*wear,wet);
	}
	if (!OUTPUT_IS_SRGB) color = pow(color,vec3(2.2));
	vec3 base = vec3(0.044,0.04,0.042);
	if (foreground) {
		float directional = max(0.0,dot(NORMAL,normalize(vec3(-0.68,0.68,0.75))));
		base = vec3(0.26,0.24,0.25) + directional * vec3(0.61,0.5,0.37);
		base += metal * vec3(0.11,0.14,0.17);
	}
	ALBEDO = color * (1.0 - glow) * (foreground ? 0.32 : 1.0);
	ROUGHNESS = clamp(0.96 - metal*0.53 + (fine - 0.5)*0.25,0.2,1.0);
	SPECULAR = 0.28 + metal*0.39;
	ROUGHNESS = mix(ROUGHNESS,0.29,wet);
	SPECULAR += wet*0.29;
	EMISSION = color * mix(base, vec3(1.09), glow) + vec3(0.43,0.14,0.064) * hurt * (0.41 + 0.57 * wear) * (0.42 + 0.58 * abs(dot(NORMAL,VIEW)));
}
