shader_type canvas_item;
float fleck(vec2 p) { return fract(52.982*fract(dot(floor(p),vec2(.06711056,.00583715)))); }
void fragment(){
	float ink = fleck(FRAGCOORD.xy);
	float smear=fleck(FRAGCOORD.xy*vec2(.36,.92));
	float cut=step(.999,ink*smear);
	vec3 bone=mix(vec3(.64,.51,.36),vec3(.957,.875,.738),.51+.49*smear);
	COLOR = vec4(bone*(.86+.16*ink)-.38*step(.981,ink),texture(TEXTURE,UV).a*(1.-cut));
}
