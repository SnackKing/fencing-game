shader_type spatial;
uniform int kind = 0;
uniform bool printed = false;
uniform sampler2D lettering : filter_linear, repeat_disable;
uniform bool coach = false;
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
varying vec3 p;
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
	}
	along_fabric = normalize(mat3(MODELVIEW_MATRIX)*warp);
}

float line(float d, float width) {
	float aa = max(fwidth(d)*.65,.0001);
	return 1.-smoothstep(width-aa,width+aa,abs(d));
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
		seam += .78*line(hem-.012,.0017)+.44*line(hem-.02,.001);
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
				seam = line(u-1.265,.009);
			}
		}
	} else if (kind==3) {
		float border = length(vec2(p.x*.94,p.y+.093));
		seam = line(border-.176,.0022)+.6*line(border-.166,.0012);
		color *= .5+.5*smoothstep(.101,.196,-u);
		fold = sin(a*7.+u*26.)*.3;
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
