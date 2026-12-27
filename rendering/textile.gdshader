shader_type spatial;
uniform int kind = 0;
uniform bool coach = false;
uniform vec3 join;
uniform float twist;
uniform float breath;
uniform float hand = 1.;
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 along_fabric;
uniform vec3 upper = vec3(0.,-.3,.1);
uniform vec3 lower = vec3(0.,-.3,-.1);
varying vec3 p;
varying float gather;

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
		mat3 frame = mat3(side,along,cross(side,along));
		gather = 4.*t*(1.-t)*(1.-bend)*max(p.z,0.)*6.;
		vec2 section = p.xz;
		// Ease the inner fold and leave a fuller kneecap or elbow outside.
		section.y -= (kind==1 ? .009 : .012)*sin(3.14159265*t)*min(1.,1.-bend);
		float blend;
		if (kind==2) {
			blend = 1.-smoothstep(-.08,.40,p.y);
			centre += join*.31*blend;
		} else {
			blend = 1.-smoothstep(-.18,.30,p.y);
			centre += join*.23*blend;
		}
		VERTEX = centre + frame*vec3(section.x,0.,section.y);
		NORMAL = normalize(frame*NORMAL);
		// Blend shading into the adjacent shoulder or seat. Both remain
		// attached to the solved joint when the athlete turns or reaches.
		vec3 local = VERTEX+upper;
		if (kind==2) {
			// Ease the tops of both thighs under the jacket hem as the
			// leading knee rises. Keep the underside full in a deep lunge.
			float tuck = (1.-smoothstep(.0,.47,p.y))*smoothstep(-.095,.055,local.y);
			local.xz = mix(local.xz,join.xz,.24*tuck);
			local.y -= .028*tuck;
		} else {
			// Blend the upper sleeve into the yoke rather than exposing
			// a spherical end when the arm rotates toward the camera.
			float cap = 1.-smoothstep(-.19,.11,p.y);
			local = mix(local,join,.30*cap);
		}
		VERTEX = local-upper;
		vec3 socket = local-join*clamp(dot(local,join)/max(dot(join,join),.000001),0.,1.);
		vec3 radial = normalize(socket+vec3(.00001));
		NORMAL = normalize(mix(NORMAL,radial,blend*.65));
		warp = frame[1];
	} else if (kind == 0) {
		// The shoulder line and pelvis turn independently. The jacket
		// twists between them while the rib cage expands with each breath.
		float theta = twist*(1.-smoothstep(.04,.51,p.y));
		float c = cos(theta);
		float s = sin(theta);
		mat2 rot = mat2(vec2(c,-s),vec2(s,c));
		VERTEX.xz = rot*p.xz;
		NORMAL.xz = rot*NORMAL.xz;
		float ribs = exp(-52.*(p.y-.376)*(p.y-.376));
		VERTEX.xz *= 1.+.018*breath*ribs;
		VERTEX.y += .004*breath*ribs;
	}
	along_fabric = normalize(mat3(MODELVIEW_MATRIX)*warp);
}

float line(float d, float width) {
	float aa = max(fwidth(d)*.65,.0001);
	return 1.-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
	vec3 ivory = vec3(.52,.55,.575);
	vec3 color = ivory;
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
		seam = line(p.z+.018,.0014)*smoothstep(.07,.22,u);
		color *= 1.-.28*gather;
		if (kind==1) {
			color *= .98+.02*smoothstep(.02,.19,u);
			seam += line(u-1.89,.005)+.52*line(u-.115,.003);
		} else {
			color *= .94+.06*smoothstep(.07,.32,u);
			seam += line(u-1.21,.005);
			if (u>1.244) {
				fold = .2*cos(a*39.)*(1.-smoothstep(.03,.14,fwidth(a)));
				color = vec3(.57,.59,.61);
				seam = line(u-1.265,.009);
			}
		}
	} else if (kind==4) {
		color *= .94;
		fold = .22*sin(u*90.+2.*a);
		seam = .48*line(p.x,.002);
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
		float yoke = kind==0 ? line(u-.474-.13*abs(p.x),.002) : 0.;
		float cuff = kind==1 ? line(u-1.82,.014) : 0.;
		vec3 dye = kind==0 || kind==1 ? vec3(.041,.044,.051) : vec3(.026,.030,.038);
		ALBEDO = ALBEDO*dye + vec3(.012,.014,.017)*(yoke+cuff);
		ROUGHNESS = kind==0 ? .54 : .66;
		SPECULAR = .34;
	}
	NORMAL = normalize(NORMAL+along_fabric*(.098*fold+.17*thread));
}
