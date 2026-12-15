shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int element=0;
float rnd(vec2 cell){
	vec3 p=fract(cell.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
void fragment(){
	vec2 uv=UV*2.-1.;
	float r=length(uv);
	float v=rnd(floor(uv*83.));
	float f=rnd(floor(uv*25.));
	float fade=1.-smoothstep(.64,1.,r+.12*f-.07*v);
	vec3 color=vec3(.104,.042,.018);
	float a=.74;
	if(element==0){
		float heat=smoothstep(.61,.93,v*.44+f*.54+.12*sin(f*16.+TIME*6.))*(1.-r*.4);
		color+=vec3(1.,.29,.021)*heat;
	}else{
		vec2 cell=uv*4.9;
		float dd=20.,sd=20.;
		for(int i=-1;i<=1;i++){
			for(int j=-1;j<=1;j++){
				vec2 n=floor(cell)+vec2(float(i),float(j));
				vec2 d=n+vec2(rnd(n),rnd(n.yx+28.))-cell;
				float m=dot(d,d);
				sd=min(sd,max(dd,m));
				dd=min(dd,m);
			}
		}
		float veins=1.-smoothstep(.0,.08,sd-dd);
		float sheen=.5+.5*sin(TIME*1.7+uv.x*8.+uv.y*5.);
		if(element==1){
			color=mix(vec3(.2,.47,.61),vec3(.81,1.,1.),.21*sheen+.17*v+.58*veins);
			a=.45+.35*veins+.14*f;
		}else{
			color=vec3(.61,.54,1.);
			a=.18+veins*abs(sin(TIME*23.+r*4.))*.86;
		}
	}
	ALBEDO=color;
	ALPHA=a*fade;
}
