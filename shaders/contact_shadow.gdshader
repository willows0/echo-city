shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float opacity=0.35;
void fragment() {
	vec2 q=(UV-vec2(0.5))*2.0;
	ALBEDO=vec3(0.035,0.04,0.045);
	ALPHA=opacity*(1.0-smoothstep(0.10,1.0,length(q)));
}
