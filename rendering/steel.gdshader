shader_type spatial;
render_mode cull_disabled;
uniform int finish = 0;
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
	bool polished = finish==2 || finish==3 || finish==4;
	bool matte = finish==1 || finish==5;
	if (finish!=0) {
		vec3 base = (finish==1 || finish==3) ? vec3(.032,.037,.048) :
			(finish==4 ? vec3(.89,.94,.99) : vec3(1.,.53,.075));
		float band = smoothstep(-.14,-.068,r.y)-smoothstep(.075,.115,r.y);
		tint = base*(polished ? .20+.78*light+.61*band : .63+.24*light);
		if (polished) {
			strip = pow(strip,1.7);
			tint += vec3(.19)*strip;
		}
	}
	ALBEDO = tint*(1.+.032*lathe);
	METALLIC = matte ? .4 : .81;
	ROUGHNESS = (matte ? .66 : (polished ? .14 : .32))+.024*lathe;
	EMISSION = tint*(.145+(matte ? .04 : .42)*strip+.13*bevel);
	if (polished) EMISSION += vec3(.56*strip+.085*bevel);
}
