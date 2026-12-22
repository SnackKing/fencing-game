shader_type spatial;
uniform vec3 skin : source_color = vec3(.052,.022,.011);
varying vec3 p;
void vertex() { p = vec3(VERTEX.x,-VERTEX.z,VERTEX.y); }
void fragment() {
	// The front and sides share a continuous weave. Integrate the diamonds
	// over a pixel when individual strands would alias at bout distance.
	float angle = atan(p.x,p.z+.012);
	vec2 uv = vec2(angle*.137,p.y);
	vec2 cell = vec2(uv.x+uv.y,uv.x-uv.y)*148.;
	vec2 q = abs(fract(cell)-.5);
	float footprint = max(fwidth(cell.x),fwidth(cell.y));
	float wires = mix(smoothstep(.29,.48,max(q.x,q.y)),.43,smoothstep(.55,1.42,footprint));
	float front = smoothstep(.077,.115,p.z);
	float eye = length(vec2((abs(p.x)-.033)*1.15,p.y-.021));
	float brow = .25+.75*smoothstep(.009,.026,eye);
	float cheek = (1.-smoothstep(.022,.084,length(p.xy*vec2(1.06,.84))))*front;
	float nose = exp(-abs(p.x)*108.-abs(p.y+.011)*31.);
	vec3 dark = vec3(.002,.003,.004)+skin*cheek*(brow+.7*nose);
	vec3 metal = mix(vec3(.065,.075,.086),vec3(.042,.051,.061),front);
	ALBEDO = mix(dark,metal,wires);
	METALLIC = .32+.37*wires;
	ROUGHNESS = mix(.52,.38,wires);
}
