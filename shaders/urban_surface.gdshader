shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(0.5,0.5,0.5,1.0);
uniform int surface_type = 0;
varying vec3 world_p;
varying vec3 world_n;
float hash21(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 uv=world_p.xz;
	if(surface_type==2) {
		uv=vec2(abs(world_n.x)>abs(world_n.z)?world_p.z:world_p.x,world_p.y);
	}
	float grain=hash21(floor(uv*95.0));
	float large=hash21(floor(uv*4.0));
	vec3 col=tint.rgb*(0.92+grain*0.13+large*0.045);
	if(surface_type==1) {
		vec2 cell=fract(uv/vec2(0.60,0.40));
		float mortar=1.0-step(0.035,min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y)));
		col=mix(col,col*0.66,mortar*0.78);
	}
	if(surface_type==2) {
		float seam=1.0-step(0.012,fract(uv.y/0.55));
		col*=1.0-seam*0.16;
	}
	ALBEDO=col;
	ROUGHNESS=0.94;
}
