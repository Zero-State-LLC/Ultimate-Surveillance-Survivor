shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec2 p;

float ripple(vec2 uv) {
	float wave=sin(uv.x*0.84+1.15*sin(uv.y*0.52));
	return sin(uv.y*1.34+wave*0.5)+0.51*cos(uv.x*1.07+uv.y*1.66-wave);
}
void vertex() {
	p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
void fragment() {
	float w=ripple(p*0.74);
	float wave=ripple(p*2.4+0.18*w)+0.6*ripple(p*6.8+w*0.4);
	vec3 sea=mix(vec3(0.019,0.116,0.18),vec3(0.074,0.33,0.39),smoothstep(-1.8,2.2,w));
	vec3 foam=vec3(0.46,0.9,0.89)*smoothstep(1.51,2.29,wave+0.2*w);
	ALBEDO=sea+foam;
	EMISSION=foam*0.63;
	ROUGHNESS=0.21;
	METALLIC=0.1;
	NORMAL_MAP=vec3(0.50+wave*0.063,0.50+w*0.09,1.0);
}
