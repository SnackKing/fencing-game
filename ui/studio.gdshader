shader_type canvas_item;
void fragment() {
	vec2 p=UV;
	float halo=exp(-3.7*length((p-vec2(.235,.42))*vec2(1.6,.89)));
	vec3 base=mix(vec3(.019,.043,.082),vec3(.122,.268,.367),.99*halo);
	float floor_light=smoothstep(.644,.99,p.y)*exp(-5.*length((p-vec2(.23,.795))*vec2(1.2,1.8)));
	base+=vec3(.094,.19,.23)*floor_light;
	float r=length((p-vec2(.235,.47))*vec2(1.78,1.));
	float arc=1.-smoothstep(.00013,.0012,abs(r-.347));
	float small=1.-smoothstep(.00013,.0012,abs(r-.314));
	base+=vec3(.067,.15,.19)*(.38*arc+.21*small)*(1.-smoothstep(.54,.8,p.y));
	float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))-.5;
	COLOR = vec4(base+grain*.009,1.);
}
