shader_type spatial;
uniform vec3 skin : source_color = vec3(.052,.022,.011);
uniform vec3 signal_color : source_color = vec3(0.0);
uniform sampler2D flags : source_color, filter_linear, repeat_disable;
uniform int design = 0;
varying vec3 p;

// Keep the centre of the flag legible on the shallow front and wrap the
// outside bands around the temples without projecting onto straps or bib.
vec3 paint(float angle) {
	if (design>=4) {
		int index = design-4;
		vec2 cell = vec2(float(index%16),float(index/16));
		vec2 face = vec2(.5+angle*.658,.5-p.y*3.76);
		face.x = 1.-abs(mod(face.x,2.)-1.);
		return texture(flags,(cell+clamp(face,.005,.995))/16.).rgb;
	}
	float v = p.y+.117*abs(angle);
	if (design==1) {
		vec3 blue = mix(vec3(.012,.07,.15),vec3(.046,.50,.90),smoothstep(-.08,.16,v));
		return mix(blue,vec3(.70,.97,1.),step(.72,fract(v*19.)));
	}
	if (design==2) {
		float slash = fract((p.y-angle*.103)*11.);
		return mix(vec3(.018,.025,.034),vec3(.75,1.,.035),step(.62,slash)*step(slash,.93));
	}
	return mix(vec3(.96,.04,.009),vec3(.056,.008,.021),smoothstep(-.10,.18,p.y-.1*abs(angle)));
}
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
	if (design>0) {
		vec3 enamel = paint(angle);
		metal = enamel*.97+.009;
		dark += enamel*.074;
	}
	ALBEDO = mix(dark,metal,wires);
	METALLIC = design>0 ? .21 : .32+.37*wires;
	ROUGHNESS = mix(.52,.38,wires);
	if (design>0 && length(signal_color)>.1) {
		vec2 d = p.z>.106 ? abs(p.xy-vec2(0.,.061)) : abs(p.zy-vec2(.018,.058));
		ALBEDO *= .13+.87*smoothstep(.035,.044,max(d.x,d.y));
	}
	EMISSION = score_panel(p,wires);
}
