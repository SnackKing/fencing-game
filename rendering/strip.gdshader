shader_type spatial;
varying vec3 p;
void vertex() { p = VERTEX; }

float hash(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void fragment() {
	// Woven metallic surface, rolled lengthwise and scuffed by footwork.
	vec2 cell = p.xz*vec2(295.,370.);
	float visibility = 1.-smoothstep(.18,.74,max(fwidth(cell.x),fwidth(cell.y)));
	float weave = sin(cell.x*6.283)*cos(cell.y*6.283)*visibility;
	float grain = hash(floor(p.xz*vec2(540.,4.)))-.5;
	float fleck = hash(floor(p.xz*vec2(175.,145.)))-.5;
	float joint = smoothstep(.487,.5,abs(fract(p.z)-.5));
	float edge = smoothstep(.713,.727,abs(p.x));
	float wear = exp(-8.*p.x*p.x);
	float patch = .5+.5*sin(p.x*37.+p.z*6.35+sin(p.z*16.1));
	float scuff = wear*(.09*patch+.17*fleck);
	float texture_scale = 1.-smoothstep(.003,.021,fwidth(p.x));
	float pool = .84+.1*cos(p.z*.944)-.06*abs(p.x);
	float finish = pool + .16*weave + (.12*grain+scuff)*texture_scale-.29*joint;
	ALBEDO = mix(vec3(.31,.335,.36),vec3(.14,.18,.24),edge)*finish;
	ROUGHNESS = clamp(.52 + .095*weave + (.14*grain-scuff)*texture_scale,.26,.72);
	METALLIC = .46;
}
