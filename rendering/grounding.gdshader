shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float weight = 1.;
void fragment() {
	vec2 d = (UV-.5)*2.;
	float r = dot(d,d);
	ALBEDO = vec3(.003,.007,.014);
	ALPHA = (.48*exp(-5.*r)+.24*exp(-2.*r))*(1.-smoothstep(.55,1.,r))*weight;
}
