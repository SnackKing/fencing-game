shader_type spatial;
uniform vec3 tint : source_color = vec3(.091,.033,.012);
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float t = atan(p.z,p.x)+.48*p.y;
	float fibres = sin(t*59.)*.14 + sin(t*137.+.69)*.18 + sin(t*25.)*.25;
	float sheen = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	ALBEDO = tint*(1.+fibres+sheen*.44);
	ROUGHNESS = .51-.21*fibres;
}
