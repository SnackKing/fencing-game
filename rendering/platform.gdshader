shader_type spatial;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	float x = abs(local.x);
	// Cool light falloff across the fabric apron and at each recessed rail.
	float edge = exp(-14.*abs(x-2.22));
	float spill = exp(-7.*abs(x-.77));
	float pool = .5+.5*cos(.944*local.z);
	float nap = fract(52.982*fract(dot(floor(local.xz*280.),vec2(.06711,.00584))));
	ALBEDO = vec3(.009,.021,.051)*(.62+pool*.51+nap*.17);
	ROUGHNESS = .72+.09*nap;
	EMISSION = vec3(.024,.061,.129)*(edge+.58*spill);
}
