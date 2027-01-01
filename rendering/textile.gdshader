shader_type spatial;
uniform int kind = 0;
uniform bool printed = false;
uniform sampler2D lettering : filter_linear, repeat_disable;
uniform bool coach = false;
uniform vec4 sock_color : source_color = vec4(0.);
uniform bool bib_drape = false;
uniform vec3 join;
uniform mat4 yoke;
uniform mat4 pelvis;
uniform float twist;
uniform float breath;
uniform float hand = 1.;
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 along_fabric;
uniform vec3 upper = vec3(0.,-.3,.1);
uniform vec3 lower = vec3(0.,-.3,-.1);
uniform mat4 collar;
uniform vec3 off_dir = vec3(0.,-.3,.1);
varying vec3 p;
varying vec2 bib_uv;
varying vec2 bib_edge;
varying float gather;

vec3 jacket_point(vec3 point) {
	float theta = twist*(1.-smoothstep(.04,.51,point.y));
	float c = cos(theta);
	float s = sin(theta);
	float ribs = exp(-52.*(point.y-.376)*(point.y-.376));
	point.xz = mat2(vec2(c,-s),vec2(s,c))*point.xz*(1.+.018*breath*ribs);
	point.y += .004*breath*ribs;
	return point;
}

vec3 curve(vec3 a,vec3 b,vec3 c,vec3 d,float t) {
	float q = 1.-t;
	return a*q*q*q+3.*q*t*(b*q+c*t)+d*t*t*t;
}

float soft_pos(float gap,float k) {
	float hs = max(k-abs(gap),0.)/k;
	return max(gap,0.)+.25*k*hs*hs;
}

vec3 drape_thigh(vec3 q,vec3 hip_pt,vec3 knee_pt,float weight) {
	vec3 a = vec3(hip_pt.x*.46,-.036,.006);
	vec3 ab = knee_pt-a;
	vec3 q_ref = vec3(q.x,q.y-.55*max(0.,q.y-.015),q.z);
	float h = clamp(dot(q_ref-a,ab)/max(dot(ab,ab),.0001),0.,1.);
	vec3 d = q_ref-(a+ab*h);
	if (d.y<0.) {
		d.y *= mix(1.,.18,smoothstep(-.22,-.02,knee_pt.y));
	}
	float dist = max(length(d),.0001);
	if (d.x*hip_pt.x>0.) d.x = 0.;
	vec3 dir = normalize(vec3(d.x,max(d.y,.0001*step(0.,d.y)),d.z)+vec3(0.,.0001,0.));
	float radius = mix(.099,.108,smoothstep(.0,.35,h));
	return q + dir*(soft_pos(radius-dist,.012)*weight);
}

// Fit each strip between a fixed socket on the mask and a hem on the
// clavicles. Work in the jacket frame so turns, lean and breathing are
// independent of the rigid visor. Measurements are visual estimates in m.
vec3 drape(vec3 socket, float s, float t) {
	vec3 start = (yoke*vec4(socket,1.)).xyz;
	float angle = s*1.76 + .76*atan(yoke[2].x,yoke[2].z);
	vec2 ray = vec2(sin(angle),cos(angle));
	float reach = max(0.,cos(s*1.57));
	float hem_y = .574-.078*reach*reach;
	vec3 hem = vec3(ray.x*(.084-.010*s*s),hem_y,ray.y*(.118-.026*s*s)-.013);
	vec3 q = mix(start,hem,t);
	q.xz += ray*.006*sin(3.14159*t);
	// Drape across the sloping clavicles, then down the chest. Smaller
	// sections near the neck rest higher than the forward-pointing tab.
	vec2 d = q.xz+vec2(0.,.016);
	float front = smoothstep(.0,.070,d.y);
	vec2 e = d/vec2(.163,.109-.020*front);
	float r2 = dot(e,e);
	float floor_y = .618-.055*r2-.030*max(0.,r2-.8);
	q.y += soft_pos(floor_y-q.y,.012)*smoothstep(.0,.30,t);
	// Keep the padding on the underside of the rigid shell as the
	// chin drops. The curved visor sweeps upward beyond the front rail.
	vec3 local = (pelvis*vec4(q,1.)).xyz;
	float lip = socket.y-.6215*(min(local.z,.030)-socket.z);
	// At the cheeks the screen curves up and away from the centre.
	float cheek = -.155*sqrt(max(.20,1.-pow(min(abs(local.x)/.101,1.),2.)));
	lip += soft_pos(cheek-lip,.006);
	float margin = .005*smoothstep(.0,.14,t);
	local.y -= soft_pos(local.y-lip+margin,.004)*smoothstep(.0,.095,t);
	return local;
}

void vertex() {
	p = VERTEX;
	gather = 0.;
	vec3 warp = vec3(.25,1.,0.);
	if (kind == 1 || kind == 2) {
		// A circular fillet meets both bones tangentially. Use metres on
		// each side so the shortened sleeve and the cuff stay aligned.
		float d = p.y-1.;
		vec3 u = normalize(upper);
		vec3 v = normalize(lower);
		float bend = clamp(dot(u,v),-.9999,.9999);
		vec3 axis = cross(u,v);
		if (dot(axis,axis)<.000001) {
			axis = cross(u,abs(u.x)<.9 ? vec3(1.,0.,0.) : vec3(0.,1.,0.));
		}
		vec3 side = normalize(axis);
		float arc = acos(bend);
		float half_angle = tan(.5*arc);
		float reach = min((kind==1 ? .087 : .074)*half_angle,
			.59*min(length(upper),length(lower)));
		float distance_along = d*(d<0. ? length(upper) : length(lower));
		float t = clamp(.5+.5*distance_along/reach,0.,1.);
		vec3 centre = d<0. ? upper*d : lower*d;
		vec3 along = d<0. ? u : v;
		if (abs(distance_along)<reach && bend<.9998) {
			vec3 inward = cross(side,u);
			float theta = arc*t;
			along = u*cos(theta)+inward*sin(theta);
			centre = -reach*u+reach/half_angle*(u*sin(theta)+inward*(1.-cos(theta)));
		}
		// Carry a stable radial direction along the bend. This also prevents
		// the cloth from spinning about a nearly straight elbow.
		vec3 ref_axis = normalize(vec3(-join.x,0.,-join.z));
		vec3 ring = ref_axis;
		if (kind==1) {
			ref_axis = normalize(yoke[0].xyz)*hand;
			ring = normalize(yoke[1].xyz);
		}
		vec3 from = kind==1 ? ref_axis : vec3(0.,-1.,0.);
		vec3 swing = cross(from,u);
		ring += cross(swing,ring)+cross(swing,cross(swing,ring))/max(.015,1.+dot(from,u));
		ring = normalize(ring-u*dot(ring,u));
		float angle = arc*t;
		vec3 axis_x = ring*cos(angle)+cross(side,ring)*sin(angle)+side*dot(side,ring)*(1.-cos(angle));
		vec3 axis_z = normalize(cross(axis_x,along));
		mat3 frame = mat3(axis_x,along,axis_z);
		vec3 inside = cross(side,along);
		vec3 radial = frame*vec3(p.x,0.,p.z);
		gather = 4.*t*(1.-t)*(1.-bend)*max(dot(radial,inside),0.)*6.;
		centre -= inside*(kind==1 ? .009 : .012)*sin(3.14159265*t)*min(1.,1.-bend);
		VERTEX = centre+radial;
		NORMAL = normalize(frame*NORMAL);
		vec2 circle = normalize(p.xz);
		if (kind==1 && p.y<.49) {
			// Each sleeve begins on the actual armhole in the twisted
			// jacket. A cubic patch rounds the deltoid into the upper arm.
			vec3 edge = vec3(UV,UV2.x);
			vec3 start = (yoke*vec4(jacket_point(edge),1.)).xyz;
			float h = clamp((p.y+.25)/.74,0.,1.);
			vec3 cap = normalize(yoke[1].xyz);
			float top = smoothstep(-.65,.85,circle.x);
			vec3 first = start + ref_axis*mix(.010,.054,top)
				+ cap*(.008*top-.026*(1.-top));
			vec3 ray = ring*circle.x+cross(ring,u)*circle.y;
			vec3 last = -.51*upper+ray*.054;
			vec3 second = last-u*.080+ray*.003;
			VERTEX = curve(start,first,second,last,h);
			vec3 root_n = COLOR.rgb*2.-1.;
			float theta = twist*(1.-smoothstep(.04,.51,edge.y));
			root_n.xz = mat2(vec2(cos(theta),-sin(theta)),vec2(sin(theta),cos(theta)))*root_n.xz;
			root_n = normalize(mat3(yoke)*root_n);
			NORMAL = normalize(mix(root_n,ray,smoothstep(.00,.71,h))+.055*u*h);
			gather = 0.;
		}
		if (kind==2 && p.y<.40) {
			// Mirrored half-waists share a continuous C1 pelvis seat and groin saddle,
			// tucked cleanly inside the jacket waist while wrapping glutes and raised thighs.
			vec3 down = vec3(0.,-1.,0.);
			vec3 front = cross(ref_axis,down);
			float inner = max(-circle.x,0.);
			float h = (p.y+.24)/.64;
			vec3 start = join-upper+ref_axis*.136*max(0.,circle.x)+front*.098*circle.y
				+down*(.170*inner-.050);
			vec3 first = start+down*mix(.102,.014,inner)+ref_axis*(.008*(1.-inner));
			vec3 ray = ring*circle.x+cross(ring,u)*circle.y;
			vec3 last = -.6*upper+ring*circle.x*.082+cross(ring,u)*circle.y*.088;
			vec3 thigh_second = last-u*.104+ray*.007+join*.074;
			vec3 shared_pelvis = join-upper+front*(.086*circle.y)+down*(.130*inner+.012);
			vec3 second = mix(thigh_second,shared_pelvis,smoothstep(.0,.72,inner)*.88);
			VERTEX = curve(start,first,second,last,h);
			vec3 root_n = normalize(ref_axis*max(0.,circle.x)+front*circle.y+down*inner);
			NORMAL = normalize(mix(root_n,ray,smoothstep(.0,.81,h))+.077*u*h);
		}
		warp = frame[1];
	} else if (kind == 0) {
		// The shoulder line and pelvis turn independently. The jacket
		// twists between them while the rib cage expands with each breath.
		float theta = twist*(1.-smoothstep(.04,.51,p.y));
		float c = cos(theta);
		float s = sin(theta);
		mat2 rot = mat2(vec2(c,-s),vec2(s,c));
		vec3 v_torso = jacket_point(p);
		// The high collar turns with the neck under the rail.
		if (p.y>.579 && bib_drape) {
			float fit = smoothstep(.579,.621,p.y);
			vec3 throat = vec3(p.x*.53,-.105+(p.y-.622)*.55,(p.z+.018)*.53-.041);
			v_torso = mix(v_torso,(collar*vec4(throat,1.)).xyz,fit);
		}
		// Anchor the lower hem to the pelvis and drape cleanly over raised front/rear thighs.
		float waist = 1.-smoothstep(.045,.260,p.y);
		float skirt_w = 1.-smoothstep(.055,.245,p.y);
		vec3 qp = p;
		vec3 n = NORMAL;
		if (skirt_w>.001) {
			vec3 qp0 = qp;
			qp = drape_thigh(qp,upper,join,skirt_w);
			qp = drape_thigh(qp,lower,off_dir,skirt_w);
			vec3 push_d = qp-qp0;
			float pl = length(push_d);
			if (pl>.0005) {
				n = normalize(mix(n,push_d/pl,clamp(pl*16.,0.,.60)));
			}
		}
		VERTEX = mix(v_torso,(pelvis*vec4(qp,1.)).xyz,max(waist,skirt_w));
		NORMAL.xz = rot*NORMAL.xz;
		NORMAL = normalize(mix(NORMAL,mat3(pelvis)*n,max(waist,skirt_w)));
	} else if (kind == 3) {
		bib_uv = UV;
		bib_edge = UV2;
		float phi = UV.x*1.48;
		vec3 e1 = vec3(cos(phi),0.,-sin(phi));
		warp = e1;
		if (bib_drape) {
			vec3 anchor = CUSTOM0.xyz;
			vec3 mid = drape(anchor,UV.x,UV.y);
			float eps = .002;
			vec3 ds = normalize(drape(anchor+eps*CUSTOM1.xyz,UV.x+eps,UV.y)-mid);
			vec3 dt = normalize(drape(anchor,UV.x,UV.y+eps)-mid);
			vec3 n = normalize(cross(dt,ds));
			vec3 below = normalize(vec3(0.,-.1255,-.078));
			vec3 lip = normalize(cross(below,CUSTOM1.xyz));
			VERTEX = mid+mix(lip,n,smoothstep(.0,.18,UV.y))*CUSTOM0.w;
			// The two skins meet the flat base of the track. Constrain
			// the finished thickness here, including on a tucked chin.
			float clearance = min(.0045,.046*UV.y);
			float gap = dot(VERTEX-anchor,below);
			VERTEX += below*max(0.,clearance-gap)*(1.-smoothstep(.10,.21,UV.y));
			vec3 rim = (1.-UV.y)*.110 < (1.-abs(UV.x))*.137 ? dt : sign(UV.x)*ds;
			NORMAL = normalize(n*UV2.y+rim*CUSTOM1.w);
			warp = ds;
		}
	}
	along_fabric = normalize(mat3(MODELVIEW_MATRIX)*warp);
}

float line(float d, float width) {
	float aa = max(fwidth(d)*.65,.0001);
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

// Garment coordinates stay attached to the calf as the knee bends.
// A fine ribbed cuff, inset knit panels and three bands wrap both sides.
vec3 stocking(vec3 dye, float a, float u) {
	float side = abs(cos(a));
	float t = (u-1.244)/.756;
	float edge = abs(sin(a))+.92*max(0.,abs(t-.415)-.19);
	float inset = smoothstep(.48,.51,edge);
	float hem = t-.085*side;
	float panel = smoothstep(.095,.115,t)*(1.-smoothstep(.635,.65,hem));
	float channel = line(edge-.40,.034)*panel;
	float bias = t-.10*side;
	float bars = line(bias-.365,.014)+line(bias-.419,.014)+line(bias-.473,.014);
	float cuff = 1.-smoothstep(.067,.085,t);
	float ribs = cos(52.*a)*(1.-smoothstep(.04,.115,fwidth(a)));
	float ankle = smoothstep(.68,.70,hem)*(1.-smoothstep(.885,.90,hem));
	vec3 base = dye*(.97-.52*inset*panel-.26*cuff-.22*bars*inset+.10*cuff*ribs);
	base *= 1.-.26*ankle-.16*line(t-.84,.007);
	// Use a tonal highlight even on dark yarn.
	float highlight = .20*channel+.09*panel*(1.-inset)+.09*line(hem-.663,.009);
	return mix(base,sqrt(dye),highlight) * (1.-.22*smoothstep(.88,1.08,t));
}

void fragment() {
	vec3 ivory = vec3(.628,.646,.665);
	vec3 color = ivory;
	if (kind==0 && printed && p.z<-.048) {
		vec2 ink_uv = vec2(.5-p.x/.342,.5+(.407-p.y)/.175);
		color = mix(color,vec3(.012,.067,.23),texture(lettering,ink_uv).a);
	}
	float seam = 0.;
	float fold = 0.;
	float a = atan(p.z,p.x);
	float u = p.y;
	vec2 fabric = vec2(a*.084,u);
	if (kind == 0) {
		float x = p.x*hand;
		float placket = x-.086-.028*smoothstep(.15,.46,u)+.048*smoothstep(.46,.6,u);
		float side_h = abs(cos(a));
		float front_h = max(sin(a),0.);
		float back_h = max(-sin(a),0.);
		float side_sm = sqrt(side_h*side_h+.032);
		float v_front_h = pow(front_h,1.35)*pow(max(0.,1.-.82*side_sm)/.98,1.12);
		float hem_y = .024-(.128*v_front_h+.014*back_h*back_h);
		float hem = u-hem_y;
		seam = (line(placket,.0024)+.48*line(placket+.014,.0012))*smoothstep(.012,.065,p.z);
		seam += .78*line(hem-.012,.0017)+.44*line(hem-.02,.001)+.52*line(u-.596,.0016);
		color *= 1.-.25*line(placket-.003,.0015)*smoothstep(.012,.065,p.z);
		color *= 1.-.18*smoothstep(.47,.58,u)*(1.-smoothstep(.045,.088,abs(x)))*smoothstep(.0,.05,p.z);
		color *= 1.-.14*smoothstep(.12,.168,abs(x))*(1.-smoothstep(.4,.54,u));
		color *= 1.-.07*line(u-.46+.25*p.x,.0015)*smoothstep(.04,.10,p.z);
		color *= .82+.18*smoothstep(.0,.032,hem);
		fold = sin(u*96.+p.x*32.+sin(p.x*29.))*exp(-115.*(u-.18)*(u-.18))*.58;
	} else if (kind == 1 || kind == 2) {
		fabric.y *= kind==1 ? .35 : .47;
		float creases = sin(u*61.+a*2.+2.*sin(4.*a+u*8.));
		fold = creases*exp(-11.*(u-1.)*(u-1.))+.24*sin(10.*a+u*3.);
		seam = line(p.z+.018,.0014)*smoothstep(.27,.52,u);
		color *= 1.-.28*gather;
		if (kind==1) {
			color *= 1.-.085*max(0.,-cos(a))*(1.-smoothstep(.05,.39,u));
			seam += line(u-1.89,.005)+.3*line(u+.179,.004);
		} else {
			color *= .94+.06*smoothstep(.07,.32,u);
			seam += line(u-1.21,.005);
			float tuck = u+.081*sin(a+.45)+.018*sin(3.*a);
			fold += .51*sin(tuck*83.)*exp(-45.*(u-.24)*(u-.24));
			if (u>1.244) {
				fold = .2*cos(a*39.)*(1.-smoothstep(.03,.14,fwidth(a)));
				color = vec3(.64,.66,.68);
				if (!coach && sock_color.a>.5) {
					color = stocking(sock_color.rgb,a,u);
				}
				seam = line(u-1.265,.009);
			}
		}
	} else if (kind==3) {
		float s_bib = bib_uv.x;
		float t_bib = bib_uv.y;
		float border_d = bib_edge.x;
		float layer = bib_edge.y;
		float outer = smoothstep(-.15,.25,layer);
		fabric = vec2(s_bib*.16,t_bib*.14);
		// Authentic X-Change bib tailoring: top double-stitched reinforcement band below
		// the 32-deg channel, 8.5 mm rolled outer perimeter binding, and trapezoidal center throat panel.
		float bind_seam = outer*(1.10*line(border_d-.0085,.0013)+.48*line(border_d-.0062,.0008));
		float top_band_seam = outer*smoothstep(.008,.014,border_d)*(.95*line(t_bib-.195,.009)+.75*line(t_bib-.162,.009));
		float panel_w = mix(.024,.019,t_bib);
		float center_panel = outer*smoothstep(.20,.23,t_bib)*smoothstep(.010,.016,border_d)*(.72*line(abs(s_bib*.095)-panel_w,.0010));
		seam = bind_seam + top_band_seam + center_panel;
		float throat_crease = sin(s_bib*11.+sin(t_bib*7.))*(1.-smoothstep(.18,.82,t_bib))*smoothstep(.012,.025,border_d);
		fold = outer*(.14*throat_crease + .18*(1.-smoothstep(.0,.009,border_d)) + .10*(1.-smoothstep(.17,.22,t_bib)));
		float chin_ao = (1.-smoothstep(.01,.16,t_bib))*(1.-.45*abs(s_bib));
		color *= (1.-.18*chin_ao)*(.88+.12*smoothstep(-.4,.2,layer));
	}
	vec2 weave = fabric*vec2(335.,270.);
	float visible = 1.-smoothstep(.22,.7,max(fwidth(weave.x),fwidth(weave.y)));
	float knit = sin(weave.x*6.283)*cos(weave.y*6.283)*visible;
	// Wrap the cloth scan in garment space so it follows the bent joints.
	vec2 uv = vec2(a/6.2831853+.24,fabric.y*2.14+.13);
	if (kind==0 || kind==3) uv.x *= 2.;
	float thread = texture(cloth,uv).r-.79;
	ALBEDO = color*(1.+.12*knit-.25*seam+.073*fold+.85*thread);
	ROUGHNESS = .81-.06*knit;
	if (coach) {
		// Dense padded black jacket, suede bib and matching leg protection.
		// Use the same fitted folds with subtle edge piping on the yoke.
		float piping = kind==0 ? line(u-.474-.13*abs(p.x),.002) : 0.;
		float cuff = kind==1 ? line(u-1.82,.014) : 0.;
		vec3 dye = kind==0 || kind==1 ? vec3(.041,.044,.051) : vec3(.026,.030,.038);
		ALBEDO = ALBEDO*dye + vec3(.012,.014,.017)*(piping+cuff);
		ROUGHNESS = kind==0 ? .54 : .66;
		SPECULAR = .34;
	}
	NORMAL = normalize(NORMAL+along_fabric*(.098*fold+.17*thread));
}
