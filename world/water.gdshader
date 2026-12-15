shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never;

varying vec2 world_xz;

void vertex(){
	world_xz=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

void fragment(){
	// World-space ripples remain continuous between flat tiles and cut stairs.
	vec2 p=floor(world_xz*36.0)/36.0;
	float a=sin(p.y*13.0+sin(p.x*3.2+TIME)*1.4+TIME*1.8);
	float b=cos(p.y*33.0+p.x*5.0-TIME*1.3+sin(p.x*4.0-p.y*2.0));
	float crest=step(1.55,a+b)+0.7*step(1.88,a+b);
	float horizon=pow(1.0-abs(dot(VIEW,NORMAL)),2.0);
	vec3 tint=COLOR.rgb*(0.87+0.11*a+0.08*b);
	ALBEDO=tint+vec3(0.23,0.34,0.39)*crest;
	EMISSION=tint*0.21+vec3(0.11,0.18,0.24)*crest;
	ROUGHNESS=0.48;
	ALPHA=clamp(0.37+0.27*horizon+0.16*crest+UV2.y*0.10,0.32,0.89);
}
