shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 dimensions;
uniform vec3 tint : source_color;
uniform int kind;
varying vec3 local;
varying vec3 axis;

float line(float x,float half_width) {
	float aa=clamp(fwidth(x)*0.5,0.004,0.025);
	return 1.0-smoothstep(half_width-aa,half_width+aa,abs(x));
}
void vertex() {
	local=VERTEX;
	axis=NORMAL;
}
void fragment() {
	vec3 iron=vec3(0.047,0.068,0.1);
	vec3 white=vec3(0.72,0.72,0.6);
	vec3 paint=kind==2 ? vec3(0.95,0.1,0.026) : tint;
	vec3 mat=iron;
	vec3 glow=vec3(0);
	float shade=1.0;
	if(axis.y>0.99) {
		vec2 uv=local.xz;
		vec2 rim=dimensions.xz*0.5-abs(uv);
		float edge=min(rim.x,rim.y);
		mat=mix(iron,vec3(0.22,0.27,0.31),step(0.16,edge));
		mat=mix(mat,paint,line(edge-0.11,0.046));
		glow=paint*line(edge-0.091,0.013)*0.92;
		if(kind==2) {
			float band=mod(uv.x+uv.y,0.84)-0.42;
			mat=mix(mat,paint,line(band,0.2)*step(0.22,edge));
		} else {
			float distance_to_center=length(uv);
			float r=kind==0 ? 0.57 : 1.14;
			float ring=line(distance_to_center-r,0.094);
			float theta=atan(uv.y,uv.x+0.0001);
			float vent=line(distance_to_center,r);
			float spokes=line(sin(theta*4.0+distance_to_center)*distance_to_center,0.047);
			float louvers=line(mod(uv.y,0.11)-0.055,0.017);
			mat=mix(mat,iron*(0.33+louvers),vent);
			mat=mix(mat,vec3(0.35,0.37,0.42),vent*spokes);
			mat=mix(mat,white,line(distance_to_center,0.12));
			mat=mix(mat,paint,ring);
			glow+=paint*line(distance_to_center-r,0.038)*1.6;
			float corner=step(0.24,min(rim.x,rim.y))*step(max(rim.x,rim.y),0.46);
			mat=mix(mat,white,corner);
			glow+=white*corner*0.52;
		}
	} else {
		vec2 p=vec2(abs(axis.x)>0.99 ? local.z : local.x,local.y);
		float span=abs(axis.x)>0.99 ? dimensions.z : dimensions.x;
		float rib=mod(p.x+0.5,1.0)-0.5;
		float band=line(abs(p.y)-0.98,0.18);
		float slat=line(mod(p.y+0.1,0.2)-0.1,0.032);
		mat=mix(vec3(0.102,0.135,0.156),iron,slat);
		mat=mix(mat,paint,band);
		mat=mix(mat,vec3(0.28,0.33,0.38),line(rib,0.055));
		mat=mix(mat,iron,line(abs(p.x)-span*0.5,0.1));
		float diagonal=line(mod(p.x+p.y,0.58)-0.29,0.135);
		if(kind==2) {
			mat=mix(iron,paint,diagonal);
		}
		mat=mix(mat,paint,line(p.y-1.37,0.083));
		float lamp=line(p.y-0.94,0.079)*line(p.x,0.34);
		glow=paint*lamp*2.78 + paint*line(p.y-1.37,0.047)*0.6;
		shade=0.45+0.55*smoothstep(-1.5,0.8,p.y);
	}
	ALBEDO=mat*shade;
	EMISSION=glow;
	ROUGHNESS=0.45;
	METALLIC=0.31;
}
