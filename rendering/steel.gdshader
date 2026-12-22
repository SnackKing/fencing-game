shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec3 n = NORMAL;
	if (!FRONT_FACING) n = -n;
	vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float radius = length(local.xy);
	float lathe = sin(6200.*radius)*(1.-smoothstep(.00024,.00066,fwidth(radius)));
	float bevel = pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	float strip = exp(-19.*abs(abs(r.x)-.36))*smoothstep(.12,.7,abs(r.y));
	float light = smoothstep(-.75,.78,r.y);
	vec3 tint = mix(vec3(.135,.19,.25),vec3(.61,.69,.76),light);
	ALBEDO = tint*(1.+.032*lathe);
	METALLIC = .81;
	ROUGHNESS = .32+.024*lathe;
	EMISSION = tint*(.145+.42*strip+.13*bevel);
}
