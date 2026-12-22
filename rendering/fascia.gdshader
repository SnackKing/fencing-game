shader_type spatial;
render_mode unshaded;
varying vec2 p;
void vertex() { p = VERTEX.xy; }
void fragment() {
	float diagonal = p.x-p.y*.6;
	float light = pow(.5+.5*cos(diagonal*1.05),5.0);
	float stripe = 1.0-smoothstep(.07,.11,abs(fract(diagonal*1.9)-.5));
	float lines = light*stripe;
	float seam = smoothstep(.472,.497,abs(fract(p.x*.5)-.5));
	vec3 ink = mix(vec3(.005,.013,.037),vec3(.012,.056,.155),light);
	ALBEDO = (ink + vec3(.015,.07,.17)*lines)*(.94-.42*seam);
}
