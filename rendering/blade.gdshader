shader_type spatial;
render_mode unshaded, cull_disabled;

// Thin moving edges sample the venue lights analytically. Preserve the
// highlight on the rolled shoulders as the blade turns in the hand.
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float bank = exp(-13.*abs(abs(ray.x)-.4))*smoothstep(.02,.6,abs(ray.y));
	float facing = clamp(abs(dot(n,VIEW)),0.,1.);
	float edge = smoothstep(.28,.49,abs(UV.x-.5))*(1.-smoothstep(.28,.85,fwidth(UV.x)));
	vec3 brushed = mix(vec3(.069,.093,.13),vec3(.24,.30,.38),smoothstep(-.86,.9,ray.y));
	ALBEDO = brushed*(.86+.17*facing)+vec3(.72,.84,.98)*(.52*edge+.34*bank);
}
