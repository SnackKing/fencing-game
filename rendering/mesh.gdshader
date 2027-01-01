shader_type spatial;
render_mode cull_disabled;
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
		vec2 face = vec2(.5+angle*.658,.5-(p.y-.005)*3.42);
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
	vec3 tu = p.z>.038+.004*p.y/.14 ? vec3(1.,0.,0.) : vec3(0.,0.,1.);
	tu = tu-NORMAL*dot(NORMAL,tu);
	float tl = length(tu);
	tu = tl>.001 ? tu/tl : vec3(1.,0.,0.);
	vec3 tv = normalize(cross(NORMAL,tu));
	v_tan_u = normalize(mat3(MODELVIEW_MATRIX)*tu);
	v_tan_v = normalize(mat3(MODELVIEW_MATRIX)*tv);
}

// One brow panel on the front dome and a split bank at each temple on the side cage.
vec4 score_panel(vec3 position, float wires) {
	bool brow = position.z > .050;
	vec2 local = brow ? position.xy - vec2(0.,.088) : position.zy - vec2(-.012,.068);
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
	float active = panel*step(.05,length(signal_color));
	return vec4(tint*.17*spill + panel*leds*(1.-.65*wires), active);
}

void fragment() {
	vec3 base_n = FRONT_FACING ? NORMAL : -NORMAL;
	// The dome and cheeks have separate wire coordinates. The paint
	// still wraps over the entire cage independently of the weave.
	float paint_ang = atan(p.x,p.z+.082)*1.24;
	vec2 cell = UV*355.;
	vec2 f_cell = fract(cell)-.5;
	vec2 q = abs(f_cell);
	float footprint = max(fwidth(cell.x),fwidth(cell.y));
	float ndv = clamp(abs(dot(base_n,VIEW)),0.,1.);
	float grazing = pow(1.-ndv,2.0);
	float detail = (1.-smoothstep(.32,.73,footprint))*smoothstep(.15,.38,ndv);
	float bevel = detail*(1.-.85*smoothstep(.21,.46,footprint));
	// Volumetric wire thickness narrows apparent hole width at oblique silhouette angles.
	float hole_half = mix(.244,.064,grazing);
	float aa = clamp(.38*footprint,.048,.18);
	vec2 strands = smoothstep(vec2(hole_half+.048-aa),vec2(hole_half+.048+aa),q);
	float strand_a = strands.x;
	float strand_b = strands.y;
	float wire_near = max(strand_a,strand_b);
	// Alternate which wire passes over each crossing. Fade the relief
	// along with the holes once they fall below the size of a pixel.
	float crossing = .5+.5*cos(cell.x*3.14159)*cos(cell.y*3.14159);
	float over = mix(1.-strand_b,strand_a,crossing);
	float wire_far = design>0 ? mix(.80,.96,grazing) : mix(.62,.90,grazing);
	float wires = mix(wire_far,wire_near,detail);

	// 3D half-round wire bevel normals along horizontal & vertical steel strands.
	float slope_a = -sign(f_cell.x)*smoothstep(hole_half-.02,hole_half+.12,q.x)*(1.-smoothstep(.45,.50,q.x));
	float slope_b = -sign(f_cell.y)*smoothstep(hole_half-.02,hole_half+.12,q.y)*(1.-smoothstep(.45,.50,q.y));
	float face_sign = FRONT_FACING ? 1. : -1.;
	float du = slope_a*(.32+.38*over)*bevel*wire_near*face_sign;
	float dv = slope_b*(.70-.38*over)*bevel*wire_near*face_sign;
	float weave_depth = (.86+.14*mix(.5,strand_a>=strand_b ? 1. : .68,detail))*(FRONT_FACING ? 1. : .55);

	float front = smoothstep(.040,.095,p.z);
	vec3 metal = mix(vec3(.027,.030,.036),vec3(.022,.024,.029),front)*weave_depth;
	if (design>0) {
		vec3 enamel = paint(paint_ang);
		metal = (enamel*.96+.008)*weave_depth;
	}
	vec4 led = score_panel(p,wires);
	ALBEDO = metal*mix(1.,.48+.68*wire_near,detail);
	ALPHA = max(wires,led.a);
	ALPHA_SCISSOR_THRESHOLD = .28;
	METALLIC = (design>0 ? .26 : .62);
	ROUGHNESS = (design>0 ? .34 : .44)+.18*(1.-bevel);
	SPECULAR = design>0 ? .52 : .68;
	NORMAL = normalize(base_n + v_tan_u*du + v_tan_v*dv);
	if (design>0 && length(signal_color)>.1) {
		vec2 d = p.z>.050 ? abs(p.xy-vec2(0.,.088)) : abs(p.zy-vec2(-.012,.068));
		ALBEDO *= .13+.87*smoothstep(.035,.044,max(d.x,d.y));
	}
	EMISSION = led.rgb;
}
