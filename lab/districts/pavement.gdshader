shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform int district;
uniform vec3 accent : source_color;
varying vec2 local;

float noise_cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float grain(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(noise_cell(i),noise_cell(i+vec2(1,0)),f.x),
			   mix(noise_cell(i+vec2(0,1)),noise_cell(i+vec2(1)),f.x),f.y);
}
float line(float d,float radius) {
	float w=clamp(fwidth(d)*0.5,0.006,0.05);
	return 1.0-smoothstep(radius-w,radius+w,abs(d));
}
float stripe(float x,float spacing,float radius) {
	return line(mod(x+0.5*spacing,spacing)-0.5*spacing,radius);
}
void vertex() {
	local=VERTEX.xz;
}
void fragment() {
	vec2 p=local;
	vec2 a=abs(p);
	float lo=grain(p*0.36);
	float grit=grain(p*19.0);
	float patch=grain(p*2.8);
	float wear=smoothstep(0.115,0.39,grit*0.84+patch*0.16);
	float sand=0.70+grit*0.23+patch*0.11+lo*0.21;
	float lane=min(a.x,a.y);
	float longitudinal=max(a.x,a.y);
	vec3 paint=vec3(0.76,0.76,0.64);
	vec3 yellow=vec3(0.90,0.46,0.095);
	vec3 asphalt=vec3(0.097,0.119,0.146);
	vec3 walk=vec3(0.33,0.32,0.31);
	vec3 emit=vec3(0);
	float wet=0.0;
	float stone=1.0;
	vec3 base=asphalt;
	float white=0.0;
	float pigment=0.0;
	float border=0.0;

	float r=length(p);
	if (district==0 || district==1 || district==3) {
		float width=district==1 ? 7.0 : 5.0;
		if(district==3) {
			lane=abs(p.x);
			longitudinal=abs(p.y);
			width=8.0;
			wet=0.84;
			walk=vec3(0.15,0.19,0.22);
		}
		stone=smoothstep(width-0.025,width+0.025,lane);
		base=mix(asphalt*(1.0-line(lane-2.1,0.17)*0.16),
			walk*(1.0+0.26*noise_cell(floor(p*0.5))),stone);
		border=line(lane-width-0.15,0.16);
		base=mix(base,vec3(0.59,0.56,0.50),border);
		base*=1.0-0.48*line(lane-width+0.065,0.065);
		base*=1.0-0.65*line(lane-width-1.1,0.075)*stripe(longitudinal,2.0,0.41);
		white=line(lane-width+0.42,0.054)*step(width+4.0,longitudinal);
		pigment=line(lane-0.105,0.042)*step(width+4.0,longitudinal);
		if (district!=3) {
			white+=line(longitudinal-width-1.85,1.15)*stripe(lane,0.77,0.20)*step(lane,width-0.35);
			white+=line(longitudinal-width-3.72,0.15)*step(lane,width-0.4);
			white+=line(lane-width+1.86,0.047)*step(width+4.0,longitudinal)*stripe(longitudinal,5.0,1.5);
			pigment+=border*stripe(longitudinal,8.0,1.5);
		}
		if(district==1) {
			float track=abs(a.y-2.18);
			base=mix(base,vec3(0.27,0.105,0.069),line(track,1.80)*0.78);
			base*=1.0-line(track-0.82,0.143)*0.89;
			white=white*(1.0-line(track,1.25))+line(track-0.82,0.048);
			pigment+=line(a.y-5.5,0.23)*stripe(p.x,0.68,0.17);
			stone=max(stone,line(track,1.72));
		}
		if(district==3) {
			float stripes=stripe(p.y+lane,1.1,0.25);
			pigment+=line(lane-6.5,0.55)*stripes;
			pigment+=line(lane-6.5,0.6)-line(lane-6.5,0.52);
			pigment+=line(abs(mod(p.y,4.8)-2.4)-lane*0.35,0.18)*step(lane,1.4);
			white+=line(lane-2.2,0.08)*stripe(p.y,3.5,0.5);
			base*=1.0-0.37*line(lane-4.6,0.25);
		}
	} else if (district==2 || district==5) {
		bool court=district==5;
		float step_size=court ? 3.0 : 2.0;
		base=court ? vec3(0.135,0.118,0.138) : vec3(0.40,0.36,0.30);
		base*=1.0-0.27*mod(floor(p.x/step_size)+floor(p.y/step_size),2.0);
		float seal=court ? max(a.x,a.y) : r;
		float band=line(seal-10.8,0.77)+line(seal-19.1,1.75);
		base=mix(base,court ? vec3(0.058,0.044,0.062) : vec3(0.16,0.19,0.19),band);
		base*=1.0-0.42*line(seal-6.1,0.32);
		pigment=line(seal-10.8,0.065)+line(seal-6.1,0.071)+line(seal-19.1,0.12);
		white=line(lane-1.8,0.04)*step(10.0,seal);
		float rays=line(sin(atan(p.y,p.x+0.0001)*(court ? 4.0 : 8.0))*r,0.12);
		pigment+=rays*step(7.0,r)*step(r,10.6);
		pigment+=line(lane-0.45,0.05)*step(1.0,longitudinal)*step(longitudinal,5.4);
		if(court) {
			emit=accent*(line(seal-10.8,0.044)+line(seal-6.1,0.04))*1.5;
			wet=0.39;
		}
	} else if(district==4) {
		base=vec3(0.042,0.065,0.102)*(0.68+0.80*noise_cell(floor(p/4.0)));
		float wire=line(lane-3.9,0.056)+line(lane-4.34,0.034)+line(lane-12.0,0.073);
		float diode=stripe(longitudinal,3.0,0.78);
		float signal=line(r-8.0,0.032)+line(r-8.3,0.044);
		base*=1.0-0.53*line(lane-4.08,0.54);
		emit=accent*(wire*(0.26+1.9*diode)+signal);
		emit+=vec3(1.1,0.084,0.14)*stripe(longitudinal,8.0,0.6)*line(lane-0.44,0.052);
		white=stripe(longitudinal,2.1,0.45)*line(lane-1.2,0.035);
		wet=0.72;
	} else {
		vec2 pl=vec2(p.x+1.85*floor(p.y*3.5),p.y);
		base=mix(vec3(0.26,0.119,0.061),vec3(0.42,0.30,0.20),noise_cell(floor(pl*vec2(0.25,3.5))));
		base*=1.0-0.58*max(stripe(pl.x,4.0,0.017),stripe(pl.y,1.0/3.5,0.012));
		base=mix(base,asphalt,line(p.x,4.25)*0.90);
		white=line(a.x-3.85,0.08)+line(a.x-4.18,0.025);
		pigment=line(a.x-3.16,0.18)*stripe(p.y,1.54,0.38);
		stone=0.0;
	}
	float grout=max(stripe(p.x,2.0,0.014),stripe(p.y,2.0,0.014));
	float fine=max(stripe(p.x,0.5,0.004),stripe(p.y,0.5,0.004));
	base*=1.0-stone*(0.36*grout+0.15*fine);
	base=mix(base,paint,clamp(white*wear,0.0,0.93));
	base=mix(base,yellow,clamp(pigment*wear,0.0,0.98));
	float edge=line(longitudinal-23.81,0.093);
	base=mix(base,accent,edge*0.89);
	float pool=wet*smoothstep(0.30,0.65,lo+0.18*patch);
	base*=1.0-0.38*pool;
	ALBEDO=base*sand;
	EMISSION=emit;
	ROUGHNESS=mix(0.82,0.15,pool);
	METALLIC=0.18*wet;
	NORMAL_MAP=vec3(0.5+(grit-0.5)*0.08,0.5+(patch-0.5)*0.09,1.0);
	NORMAL_MAP_DEPTH=0.42;
}
