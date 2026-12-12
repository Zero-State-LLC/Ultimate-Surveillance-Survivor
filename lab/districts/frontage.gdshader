shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 feet;
uniform float luminous;
varying vec3 point;
varying vec3 dye;

void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	dye=COLOR.rgb;
}
void fragment() {
	// Open a sightline in decorative geometry only, aligned with the fixed camera.
	vec3 delta=point-feet;
	vec2 projected=delta.xz-delta.y*vec2(7.0,14.0)/25.0;
	if(delta.y>0.0 && length(projected)<3.4) {discard;}
	float window_light=step(0.71,dye.r)*step(0.47,dye.g)*(1.0-step(0.26,dye.b));
	float blue=step(0.77,dye.b)*step(0.7,dye.g);
	float pink=step(0.8,dye.r)*step(0.11,dye.b)*(1.0-step(0.12,dye.g));
	float trim=max(pink,blue);
	vec2 tile=abs(point.xz)+vec2(0.4,0.58)*point.y;
	vec2 grid=abs(fract(tile*2.4)-0.5);
	float dirt=0.96+0.04*sin(dot(tile,vec2(5.21,-8.66)));
	ALBEDO=dye*dirt*(0.96+0.06*grid.x);
	EMISSION=dye*(window_light*0.73+trim*1.7)*luminous;
	ROUGHNESS=0.66;
}
