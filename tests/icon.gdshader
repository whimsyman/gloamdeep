shader_type spatial;
render_mode unshaded;
// The miniature is lit in view space. Ochre key, cool reflected light,
// cut metal edges and a few fine hatch marks in the deepest half tones.
uniform vec4 enamel : source_color;
uniform float steel=0.;
varying vec3 local;
void vertex() {
	local=VERTEX;
}
void fragment(){
	vec3 c=COLOR.rgb;
	float v=dot(c,vec3(.27,.61,.12));
	vec3 lit=vec3(1.,.934,.79);
	vec3 n=normalize(NORMAL);
	float key=dot(n,normalize(vec3(-.42,.76,.69)));
	float back=pow(max(0.,dot(n,normalize(vec3(.96,.46,-.28)))),2.);
	float band=floor(5.*smoothstep(-.69,.9,key)+.4)/5.;
	float glint=pow(max(0.,dot(n,normalize(vec3(-.31,.4,.92)))),9.);
	float etch=sin((FRAGCOORD.y+FRAGCOORD.x*.54)*1.85);
	float rim=pow(1.-clamp(n.z,.0,1.),2.0);
	float alloy=steel*smoothstep(.09,.43,v);
	c=mix(c,mix(vec3(v),enamel.rgb,.38),alloy*.58);
	c=c*(.36+.72*band)+lit*.047;
	c+=vec3(.6,.76,.95)*back*.42+lit*rim*.19;
	c+=lit*glint*(.032+.21*alloy);
	c+=COLOR.a*enamel.rgb*.24;
	float grain=fract(sin(dot(floor(FRAGCOORD.xy*.54),vec2(11.18,7.31)))*4293.31);
	c*=.89+.18*grain;
	c=mix(c,c*vec3(1.02,.91,.77),.36);
	c=mix(c,vec3(dot(c,vec3(.3,.59,.11))),.115);
	c*=1.-.108*step(.26,etch)*(1.-band);
	if(!OUTPUT_IS_SRGB) c=pow(c,vec3(2.2));
	ALBEDO=c;
}
