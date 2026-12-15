shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Vertical wisps of hot gas. Anchor the quad to the contact patch while
// turning it about its vertical axis so it never becomes edge-on.
varying float phase;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	phase=dot(p.xz,vec2(19.3,5.7));
	vec3 across=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
	vec3 pos=p+across*VERTEX.x*length(MODEL_MATRIX[0].xyz)+vec3(0.,VERTEX.y*length(MODEL_MATRIX[1].xyz),0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(pos,1.);
}
float random2(vec2 cell){
	vec3 p=fract(cell.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise2(vec2 p){
	vec2 a=floor(p),t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(random2(a),random2(a+vec2(1,0)),t.x),mix(random2(a+vec2(0,1)),random2(a+1.),t.x),t.y);
}
void fragment(){
	float t=TIME*2.6+phase;
	float y=1.-UV.y;
	float x=(UV.x-.5)*2.;
	vec2 uv=vec2(x*2.1+phase,y*2.9-t*1.9);
	float sway=(noise2(uv*.62)-.5)*.77+sin(t*2.4+y*8.)*.09;
	x+=sway*y;
	uv.x+=x+sway*.6;
	float f=noise2(uv)*.59+noise2(uv*2.13-t*.61)*.28+noise2(uv*4.3)*.13;
	float temp=1.-abs(x)*1.14-y*1.32+(f-.48)*(.88+1.35*y)+.11*sin(t*3.+x*7.);
	float opacity=smoothstep(-.08,.14,temp)*smoothstep(0.,.085,y)*(1.-smoothstep(.78,1.,y))*(1.-smoothstep(.72,1.,abs(x)));
	vec3 c=mix(vec3(.68,.095,.028),vec3(1.,.49,.058),smoothstep(.0,.43,temp));
	c=mix(c,vec3(1.,.94,.57),smoothstep(.39,.84,temp));
	float soot=smoothstep(.5,.92,y)*(1.-smoothstep(.86,1.,y))*smoothstep(.49,.8,f)*(1.-smoothstep(.18,.83,abs(x)))*.28;
	ALBEDO=mix(vec3(.15,.123,.11),c,smoothstep(0.,.19,opacity));
	ALPHA=opacity+soot;
}
