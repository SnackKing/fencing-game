shader_type spatial;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p = vec2(abs(world.x)>9.9 ? world.z : world.x,world.y);
	float fleck = fract(52.982*fract(dot(floor(p*134.),vec2(.06711,.00583))))-.5;
	float light = .78+.18*smoothstep(.1,3.4,p.y)+.04*cos(p.x*1.96);
	// Soft pools of daylight under the clerestory and shade near the base.
	float dist = abs(mod(p.x+1.6,3.2)-1.6);
	light += .17*exp(-1.3*dist*dist-1.9*pow(abs(3.27-p.y),2.));
	light *= .73+.27*smoothstep(.1,.72,p.y);
	float base = 1.-step(1.295,p.y);
	vec3 paint = mix(vec3(.39,.40,.39),vec3(.18,.22,.24),base);
	ALBEDO = paint*(light+.047*fleck);
	ROUGHNESS = .89;
}
