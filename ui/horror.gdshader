shader_type canvas_item;
render_mode unshaded;
uniform sampler2D world : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 resolution = vec2(640.,360.);
uniform bool distortion = true;
uniform bool grain = true;
uniform bool preview = false;
uniform float strength = 0.85;

float dust(vec2 p){
	vec3 q=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	vec2 uv=preview ? UV : SCREEN_UV;
	vec2 center=uv*2.0-1.0;
	float radius=dot(center,center);
	if(distortion) {
		uv=.5+.5*center*(.947+.026*radius);
		uv.x+=.00065*sin(uv.y*27.+TIME*1.9);
	}
	vec2 res=resolution;
	vec2 cell=floor(uv*res);
	uv=(cell+.5)/res;
	vec3 raw=preview ? texture(TEXTURE,uv).rgb : texture(world,uv).rgb;
	vec3 rgb=raw;
	if(distortion){
		vec2 shift=center*radius*.00135;
		rgb.r=preview ? texture(TEXTURE,uv+shift).r : texture(world,uv+shift).r;
		rgb.b=preview ? texture(TEXTURE,uv-shift).b : texture(world,uv-shift).b;
	}
	float l=dot(rgb,vec3(.27,.61,.12));
	rgb=mix(vec3(l),rgb,.63);
	rgb*=vec3(1.045,.973,.89);
	rgb=pow(max(rgb,vec3(0.)),vec3(1.23));
	rgb+=vec3(.013,.014,.019)*(1.-l);
	float grit=dust(cell+mod(floor(TIME*15.),357.));
	float pattern=(mod(cell.x+mod(cell.y,2.),2.)-.5);
	float noise=.014*pattern;
	if (grain) noise+=(grit-.5)*(.045+.046*l);
	rgb=floor((rgb+noise)*40.+.5)/40.;
	rgb*=1.0-.58*smoothstep(.28,2.1,radius);
	COLOR=vec4(mix(raw,rgb,strength),1.0);
}
