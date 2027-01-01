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

vec3 push_capsule(vec3 q,vec3 a,vec3 b,float radius,float weight) {
	vec3 ab = b-a;
	float h = clamp(dot(q-a,ab)/max(dot(ab,ab),.0001),0.,1.);
	vec3 d = q-(a+ab*h);
	float dist = max(length(d),.0001);
	return q + (d/dist)*(soft_pos(radius-dist,.010)*weight);
}

// Pre-hinge the downward-hanging X-Change apron around the fencer's throat
// when worn, then lift cleanly over the 3D chest dome, collar and upper arms.
vec3 drape_bib_mid(vec3 mid_hood,float s_param,float t_param,float weight) {
	float u = abs(s_param);
	float bend = pow(clamp(t_param,0.,1.),1.15);
	float front_bell = cos(clamp(s_param*1.18,-1.57,1.57));
	vec3 worn_hood = mid_hood+vec3(
		s_param*.012*bend*u,
		(.020+.028*u*u)*bend,
		(.098*front_bell+.016*u*u)*bend);
	vec3 q = (yoke*vec4(worn_hood,1.)).xyz;
	float theta = twist*(1.-smoothstep(.04,.51,q.y));
	float ct = cos(theta);
	float st = sin(theta);
	vec2 qxz = mat2(vec2(ct,st),vec2(-st,ct))*q.xz;
	float ribs = 1.+.018*breath*exp(-52.*(q.y-.376)*(q.y-.376));
	// 1) Exact ray-to-ellipsoid clearance along the true chest/clavicle surface normal
	// (upward on the collarbones so sides never flare out, forward/upward on sternum).
	float rz_chest = mix(.146,.132,smoothstep(.42,.54,q.y));
	vec3 r_dome = vec3(.248*ribs+.0165,.134+.0165,rz_chest*ribs+.0165);
	vec3 d_dome = vec3(qxz.x,max(q.y-.490,.001),qxz.y+.001);
	vec3 e_dome = d_dome/r_dome;
	vec3 n_dome = normalize(vec3(e_dome.x/r_dome.x,(e_dome.y*.78+.04)/r_dome.y,e_dome.z/r_dome.z));
	vec3 nr = n_dome/r_dome;
	float aq = max(dot(nr,nr),.0001);
	float bq = dot(e_dome,nr);
	float cq = dot(e_dome,e_dome)-1.;
	float disc_d = bq*bq-aq*cq;
	float gap_dome = disc_d>0. ? (-bq+sqrt(disc_d))/aq : -1.;
	vec3 delta3 = n_dome*(soft_pos(gap_dome,.022)*weight);
	qxz += delta3.xz;
	q.y += delta3.y;
	// 2) Exact clearance around the stand-up neck collar cylinder (u in [0.58, 0.685]).
	vec2 r_col = vec2(.111,.100);
	vec2 d_col = vec2(qxz.x,qxz.y-.008);
	vec2 e_col = d_col/r_col;
	vec2 n_col = normalize(max(length(e_col),.0001)>0. ? e_col/r_col : vec2(0.,1.));
	vec2 nrc = n_col/r_col;
	float ac = max(dot(nrc,nrc),.0001);
	float bc = dot(e_col,nrc);
	float cc = dot(e_col,e_col)-1.;
	float disc_c = bc*bc-ac*cc;
	float gap_col = disc_c>0. ? (-bc+sqrt(disc_c))/ac : -1.;
	float col_fade = smoothstep(.56,.61,q.y)*(1.-smoothstep(.672,.692,q.y));
	qxz += n_col*(soft_pos(gap_col,.014)*weight*col_fade);
	q.xz = mat2(vec2(ct,-st),vec2(st,ct))*qxz;
	// 3) Upper-arm sleeves when raised during lunges or high parries.
	q = push_capsule(q,mix(upper,join,.24),join,.082,weight);
	q = push_capsule(q,mix(lower,off_dir,.24),off_dir,.082,weight);
	return (pelvis*vec4(q,1.)).xyz;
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
		float reach = min((kind==1 ? .087 : .108)*half_angle,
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
			vec3 first = start + ref_axis*mix(.021,.112,top)
				+ cap*(.024*top-.038*(1.-top));
			vec3 ray = ring*circle.x+cross(ring,u)*circle.y;
			vec3 last = -.51*upper+ray*.072;
			vec3 second = last-u*.088+ray*.017+ref_axis*.012*top;
			VERTEX = curve(start,first,second,last,h);
			vec3 root_n = COLOR.rgb*2.-1.;
			float theta = twist*(1.-smoothstep(.04,.51,edge.y));
			root_n.xz = mat2(vec2(cos(theta),-sin(theta)),vec2(sin(theta),cos(theta)))*root_n.xz;
			root_n = normalize(mat3(yoke)*root_n);
			NORMAL = normalize(mix(root_n,ray,smoothstep(.00,.71,h))+.055*u*h);
			gather = 0.;
		}
		if (kind==2 && p.y<.40) {
			// Mirrored half-waists share the entire saddle seam. The outer
			// arc wraps the glutes and continues into the raised quadriceps.
			vec3 down = vec3(0.,-1.,0.);
			vec3 front = cross(ref_axis,down);
			float inner = max(-circle.x,0.);
			float h = (p.y+.24)/.64;
			vec3 start = join-upper+ref_axis*.166*max(0.,circle.x)+front*.11*circle.y
				+down*(.185*inner-.068);
			vec3 first = start+down*mix(.117,.022,inner)+ref_axis*(.046+.024*inner);
			vec3 ray = ring*circle.x+cross(ring,u)*circle.y;
			vec3 last = -.6*upper+ring*circle.x*.101+cross(ring,u)*circle.y*.107;
			vec3 second = last-u*.115+ray*.014+join*.09;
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
		VERTEX = jacket_point(p);
		// Keep the hem over both hip sockets even in the forward fall of
		// a flèche. The upper jacket still follows the shoulder girdle.
		float waist = 1.-smoothstep(.012,.233,p.y);
		VERTEX = mix(VERTEX,(pelvis*vec4(p,1.)).xyz,waist);
		vec3 n = NORMAL;
		NORMAL.xz = rot*NORMAL.xz;
		NORMAL = normalize(mix(NORMAL,mat3(pelvis)*n,waist));
	} else if (kind == 3) {
		bib_uv = UV;
		bib_edge = UV2;
		float phi = UV.x*1.48;
		vec3 e1 = vec3(cos(phi),0.,-sin(phi));
		warp = e1;
		if (bib_drape) {
			vec3 offset = (COLOR.rgb-.5)*.02;
			vec3 mid = VERTEX-offset;
			float w = smoothstep(.02,.22,UV.y);
			vec3 n0 = normalize(vec3(sin(phi),-.22*(1.-.6*UV.x*UV.x),cos(phi)));
			vec3 t2 = cross(n0,e1);
			vec3 m0 = drape_bib_mid(mid,UV.x,UV.y,w);
			vec3 u1 = normalize(drape_bib_mid(mid+e1*.004,clamp(UV.x+.028,-1.,1.),UV.y,w)-m0);
			vec3 v_raw = drape_bib_mid(mid+t2*.004,UV.x,clamp(UV.y-.036,0.,1.),w)-m0;
			vec3 u3 = normalize(cross(u1,v_raw));
			vec3 u2 = cross(u3,u1);
			mat3 rot_bib = mat3(u1,u2,u3)*transpose(mat3(e1,t2,n0));
			VERTEX = m0+rot_bib*offset;
			NORMAL = normalize(rot_bib*NORMAL);
			warp = u1;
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
		float placket = x-.106-.036*smoothstep(.15,.46,u)+.059*smoothstep(.46,.6,u);
		float hem = u+.048-.067*pow(abs(cos(a)),2.)+.035*pow(max(sin(a),0.),5.);
		seam = (line(placket,.0024)+.48*line(placket+.014,.0012))*smoothstep(.012,.065,p.z);
		seam += .78*line(hem-.012,.0017)+.44*line(hem-.02,.001)+.52*line(u-.622,.0016);
		color *= 1.-.25*line(placket-.003,.0015)*smoothstep(.012,.065,p.z);
		color *= 1.-.25*smoothstep(.42,.566,u)*(1.-smoothstep(.08,.185,abs(x)));
		color *= 1.-.19*smoothstep(.135,.19,abs(x))*(1.-smoothstep(.4,.54,u));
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
		// Bound outer perimeter band with double stitch line and concentric quilted throat channels.
		seam = outer*(1.15*line(border_d-.015,.0016)+.52*line(border_d-.0118,.0009));
		float qt = clamp((border_d-.015)/.092,0.,1.);
		float inner_pad = outer*smoothstep(.014,.022,border_d)*(1.-smoothstep(.80,.95,1.-t_bib));
		seam += inner_pad*.46*(line(qt-.333,.008)+line(qt-.667,.008));
		float quilt_wave = cos(qt*3.14159265*6.);
		float throat_crease = sin(s_bib*17.+sin(t_bib*8.))*(1.-smoothstep(.15,.75,t_bib));
		fold = inner_pad*(-.38*quilt_wave+.22*throat_crease) + .16*outer*(1.-smoothstep(.0,.015,border_d));
		// Subtle contact shadow directly beneath the mask chin rim and on the underside lining.
		float chin_ao = (1.-smoothstep(.02,.20,t_bib))*(1.-.45*abs(s_bib));
		color *= (1.-.22*chin_ao)*(.87+.13*smoothstep(-.4,.2,layer));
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
