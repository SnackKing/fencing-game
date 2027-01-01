shader_type spatial;
uniform vec3 signal_color : source_color = vec3(0.0);
uniform sampler2D flags : source_color, filter_linear, repeat_disable;
uniform int design = 0;
varying vec3 p;
varying vec3 v_tan_u;
varying vec3 v_tan_v;

// Keep the centre of the flag legible on the front dome and wrap the
// outside bands around the temples without projecting onto straps or bib.
vec3 paint(float angle) {
	if (design>=4) {
		int index = design-4;
		vec2 cell = vec2(float(index%16),float(index/16));
		vec2 face = vec2(.5+angle*.658,.5-p.y*3.68);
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

void vertex() {
	p = VERTEX;
	float ang = atan(p.x,p.z+.012);
	vec3 tu = vec3(cos(ang),0.,-sin(ang));
	tu = normalize(tu-NORMAL*dot(NORMAL,tu));
	vec3 tv = normalize(cross(NORMAL,tu));
	v_tan_u = normalize(mat3(MODELVIEW_MATRIX)*tu);
	v_tan_v = normalize(mat3(MODELVIEW_MATRIX)*tv);
}

// One brow panel on the front dome and a split bank at each temple on the side cage.
vec3 score_panel(vec3 position, float wires) {
	bool brow = position.z > .056;
	vec2 local = brow ? position.xy - vec2(0.,.082) : position.zy - vec2(-.012,.064);
	vec2 grid = local / .0075;
	vec2 half_size = brow ? vec2(4.,3.) : vec2(4.,4.);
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
	return tint*.17*spill + panel*leds*(1.-.70*wires);
}

void fragment() {
	// Woven stainless-steel grille with 3D cylindrical wire strand normals,
	// volumetric grazing-angle wire occlusion and zero specular inside perforations.
	float angle = atan(p.x,p.z+.012);
	vec2 uv = vec2(angle*.138,p.y);
	vec2 cell = vec2(uv.x+uv.y,uv.x-uv.y)*132.;
	vec2 f_cell = fract(cell)-.5;
	vec2 q = abs(f_cell);
	float footprint = max(fwidth(cell.x),fwidth(cell.y));
	float detail = 1.-smoothstep(.42,1.28,footprint);
	float ndv = clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float grazing = pow(1.-ndv,2.1);
	// Volumetric wire thickness blocks sight through holes at oblique silhouette angles.
	float hole_half = mix(.295,.11,grazing);
	float strand_a = smoothstep(hole_half,hole_half+.11,q.x);
	float strand_b = smoothstep(hole_half,hole_half+.11,q.y);
	float wire_near = max(strand_a,strand_b);
	float wire_far = mix(.48,.82,grazing);
	float wires = mix(wire_far,wire_near,detail);

	// 3D half-round wire bevel normals so individual steel strands catch crisp highlights.
	float slope_a = -sign(f_cell.x)*smoothstep(hole_half-.02,hole_half+.14,q.x)*(1.-smoothstep(.45,.50,q.x));
	float slope_b = -sign(f_cell.y)*smoothstep(hole_half-.02,hole_half+.14,q.y)*(1.-smoothstep(.45,.50,q.y));
	float du = (slope_a+slope_b)*.42*detail*wire_near;
	float dv = (slope_a-slope_b)*.42*detail*wire_near;
	// Weave over/under shading depth at strand crossings.
	float weave_depth = .86+.14*mix(.5,strand_a>=strand_b ? 1. : .68,detail);

	float front = smoothstep(.045,.105,p.z);
	vec3 hole_dark = vec3(.001,.0012,.0018);
	vec3 metal = mix(vec3(.048,.055,.064),vec3(.034,.040,.048),front)*weave_depth;
	if (design>0) {
		vec3 enamel = paint(angle);
		metal = (enamel*.96+.008)*weave_depth;
		hole_dark += enamel*.018*grazing;
	}
	ALBEDO = mix(hole_dark,metal,wires);
	// Perforations have zero specular/metallic shine so the grille never looks like solid plastic.
	METALLIC = (design>0 ? .26 : .62)*wires;
	ROUGHNESS = mix(1.0,design>0 ? .34 : .28,wires);
	SPECULAR = (design>0 ? .52 : .68)*wires;
	NORMAL = normalize(NORMAL + v_tan_u*du + v_tan_v*dv);
	if (design>0 && length(signal_color)>.1) {
		vec2 d = p.z>.056 ? abs(p.xy-vec2(0.,.082)) : abs(p.zy-vec2(-.012,.064));
		ALBEDO *= .13+.87*smoothstep(.035,.044,max(d.x,d.y));
	}
	EMISSION = score_panel(p,wires);
}
