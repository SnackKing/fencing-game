shader_type spatial;
varying vec3 p;
void vertex() {p = VERTEX;}
void fragment() {
	vec2 cell = p.xz*vec2(355.,470.);
	float visible = 1.-smoothstep(.28,.9,max(fwidth(cell.x),fwidth(cell.y)));
	float wire = (sin(cell.x*6.283)*cos(cell.y*6.283))*.12*visible;
	float seam = smoothstep(.491,.498,abs(fract(p.x*10.)-.5));
	ALBEDO = vec3(.285,.354,.397)*(1.+wire-.055*seam);
	ROUGHNESS = .43+wire;
	METALLIC = .42;
}
