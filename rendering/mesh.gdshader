shader_type spatial;
uniform vec3 skin : source_color = vec3(.052,.022,.011);
uniform vec3 signal_color : source_color = vec3(0.0);
varying vec3 p;
void vertex() { p = vec3(VERTEX.x,-VERTEX.z,VERTEX.y); }

// One brow panel and a split bank at each temple, behind the wire grille.
// Coordinates are fixed to the mask, in metres. Average unresolved LEDs
// at referee-camera distances so the pattern doesn't shimmer as heads turn.
vec3 score_panel(vec3 position, float wires) {
	bool brow = position.z > .106;
	vec2 local = brow ? position.xy - vec2(0.,.061) : position.zy - vec2(.018,.058);
	vec2 grid = local / .0075;
	vec2 half_size = brow ? vec2(4.,3.) : vec2(4.,4.);
	// Take derivatives before switching projection at the mask binding.
	vec3 footprint = fwidth(position) / .0075;
	float pixel = clamp(max(brow ? footprint.x : footprint.z,footprint.y),.01,2.);
	if (!brow) grid.x = abs(grid.x) - .32;
	vec2 edge = abs(grid) - half_size;
	float outside = max(edge.x,edge.y);
	if (!brow) outside = max(outside,-grid.x);
	float panel = 1. - smoothstep(-.5*pixel,.5*pixel,outside);
	float radius = length(fract(grid)-.5);
	float unresolved = smoothstep(.42,1.0,pixel);
	float diode = mix(1.-smoothstep(.29-.5*pixel,.32+.5*pixel,radius),.30,unresolved);
	float core = mix(1.-smoothstep(.09-.4*pixel,.23+.4*pixel,radius),.08,unresolved);
	float spill = exp(-1.15*max(outside,0.));
	vec3 tint = signal_color*signal_color;
	vec3 leds = tint*(.23+5.5*diode) + vec3(1.0,.64,.91)*tint.r*core;
	return tint*.17*spill + panel*leds*(1.-.74*wires);
}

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
	vec3 dark = vec3(.002,.003,.004)+skin*cheek*(.33*brow+.14*nose);
	vec3 metal = mix(vec3(.065,.075,.086),vec3(.042,.051,.061),front);
	ALBEDO = mix(dark,metal,wires);
	METALLIC = .32+.37*wires;
	ROUGHNESS = mix(.52,.38,wires);
	EMISSION = score_panel(p,wires);
}
