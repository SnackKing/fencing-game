shader_type spatial;
uniform int panel;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 uv = vec2(atan(local.z, local.x) * 8.0, local.y * 16.0);
	float d = length(fract(uv) - 0.5);
	float aa = max(fwidth(d), 0.01);
	float grip = 1.0 - smoothstep(0.23 - aa, 0.23 + aa, d);
	vec3 palm = mix(vec3(0.27, 0.29, 0.31), vec3(0.085, 0.09, 0.1), grip);
	// Curved seams between grippy palm, ivory piping and scarlet leather.
	float seam = -1.0;
	if (panel == 1) {
		seam = local.x + 0.16 * local.y + 0.08 - 0.65 * local.z * local.z;
	} else if (panel == 2) {
		seam = local.y - 0.05 - 0.45 * local.z * local.z;
	} else if (panel == 3) {
		seam = local.x + 0.1 - 0.4 * local.y * local.y;
	}
	float edge = max(fwidth(seam), 0.001);
	float leather = smoothstep(-edge, edge, seam);
	vec3 patch = mix(vec3(0.9, 0.86, 0.8), vec3(0.53, 0.007, 0.018),
		smoothstep(0.09 - edge, 0.09 + edge, seam));
	ALBEDO = mix(palm, patch, leather);
	ROUGHNESS = mix(0.88 - 0.26 * grip, 0.63, leather);
}
