shader_type canvas_item;
float fibre(vec2 p) {
	vec3 m=fract(floor(p).xyx*vec3(.1031,.1030,.0973));
	m+=dot(m,m.yzx+33.33);
	return fract((m.x+m.y)*m.z);
}
void fragment(){
	vec2 p=FRAGCOORD.xy;
	float n=.55*fibre(p)+.28*fibre(p*vec2(.45,.73))+.17*fibre(p*vec2(.083,.39));
	float border=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float wear=smoothstep(.07,.0,border)*smoothstep(.65,1.0,n);
	float glow=.5+.5*sin(2.13*UV.x+2.91*UV.y);
	vec3 paper=vec3(.043,.039,.034)+vec3(1.,.83,.59)*(.053*n+.033*glow+wear*.12);
	COLOR=vec4(paper,.982);
}
