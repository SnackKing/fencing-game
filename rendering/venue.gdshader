shader_type sky;

// Static reflection environment. The softboxes run parallel to the strip.
void sky() {
	vec3 ray = EYEDIR;
	vec3 base = mix(vec3(.003,.006,.015),vec3(.024,.039,.065),max(-ray.y,0.0));
	vec2 ceiling = abs(ray.xz) / max(.001,ray.y);
	float bank = 1.0-smoothstep(.038,.063,abs(ceiling.x-.46));
	float gap = smoothstep(.025,.06,abs(fract(ceiling.y*1.45+.5)-.5));
	vec3 boxes = vec3(4.8,5.5,6.1)*bank*gap*(1.0-smoothstep(2.,3.,ceiling.y));
	float balcony = exp(-abs(ray.y-.16)*42.);
	COLOR = base+boxes+vec3(.12,.21,.41)*balcony;
}
