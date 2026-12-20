shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 ink : source_color = vec4(1.);
uniform int rite=0;
uniform float age=0.;
uniform float life=1.;
float line(float d, float width) {
	float edge=max(.0015,fwidth(d)*.7);
	return 1.-smoothstep(width-edge,width+edge,abs(d));
}
float cell(vec2 p) {
	vec3 t=fract(p.xyx*vec3(.103,.105,.097));
	t+=dot(t,t.yzx+33.31);
	return fract((t.x+t.y)*t.z);
}
void fragment(){
	vec2 p=(UV*2.-1.)*1.08;
	float r=length(p);
	float a=atan(p.y,p.x);
	float wheel=a/6.283185;
	float rough=cell(floor(p*96.));
	float sigil=0.;
	float pool=0.;
	if(rite==0){
		// A woven thorn trap. Barbs run in opposing directions.
		float vine=sin(a*6.+age*.96);
		sigil=line(r-.55-.19*vine,.012)+line(r-.55+.19*vine,.012);
		sigil+=line(r-.78+.13*abs(sin(a*15.)),.016);
		pool=.19*(1.-r);
	}else if(rite==1){
		float rip=fract(r*3.4-age*.73+sin(a*4.+age*2.)*.04);
		sigil=line(rip-.9,.032)*smoothstep(.1,.32,r)*(1.-r*.65);
		sigil+=line(r-.88,.009)+line(r-.5-.09*cos(a*8.+age),.008);
		pool=(.29+.13*sin(rip*6.283))*(1.-r*.87);
	}else if(rite==2){
		float runes=abs(cos(a*5.+age*.49));
		sigil=line(r-.51-.25*runes,.015)+line(r-.82,.012);
		sigil+=line(r-.36,.018);
		pool=.17*(1.-r);
	}else if(rite==3){
		sigil=line(r-.96,.015)+line(r-life*.92,.023);
		sigil+=line(r-.58+.26*abs(cos(a*4.)),.016);
		pool=.12+.36*pow(1.-life,2.);
	}else if(rite==4){
		float minutes=abs(fract(wheel*60.+.5)-.5);
		float hours=abs(fract(wheel*12.+.5)-.5);
		sigil=line(r-.96,.006)+line(r-.77,.004);
		sigil+=line(minutes,.083)*step(.87,r)*step(r,.93);
		sigil+=line(hours,.041)*step(.8,r)*step(r,.98);
		float sweep=floor(age*4.)*.261799;
		sigil+=line(sin(a-sweep)*r,.009)*step(0.,cos(a-sweep))*step(r,.75);
		sigil+=line(sin(a*.999-age*.32)*r,.014)*step(0.,cos(a-age*.32))*step(r,.46);
		sigil+=line(r-.062,.012);
		pool=.07;
	}else if(rite==5){
		float m=sin(a*5.+age*2.2+r*12.)*.13;
		float spore=cell(floor(p*9.));
		pool=(1.-smoothstep(.32,.96,r+m+rough*.064))*(.2+.16*spore);
		sigil=line(r-.62-m,.01)*(.4+.6*spore);
		sigil+=line(r-.37+.05*sin(a*5.-age*3.),.02);
	}else{
		float q=fract(wheel*4.+r*1.44+age*1.46);
		sigil=line(q-.45,.024)*smoothstep(.18,.42,r)*(1.-.78*r);
		sigil+=line(r-.95,.006)+line(r-.18,.01)+line(r-.22,.007);
		pool=.32*(1.-smoothstep(.23,.96,r));
	}
	float force=clamp(sigil,0.,1.);
	ALBEDO=mix(ink.rgb*.55,ink.rgb*(1.18+.52*rough),force);
	ALPHA=(1.-smoothstep(.96,1.02,r))*clamp(force*(.75+.22*rough)+pool,0.,.95);
}
