shader_type spatial;
uniform vec3 dye : source_color = vec3(.495,.5,.482);
uniform vec4 bend = vec4(0.,0.,0.,1.);
instance uniform int panel = 0;
varying vec3 p;
varying vec3 axis;

vec3 rotate_by(vec4 q,vec3 v) {
	return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v);
}

void vertex() {
	p = VERTEX;
	// Keep the grip fixed, then continuously rotate the wrist sections
	// onto the elbow line. Quaternion blending preserves the cuff diameter.
	float w = smoothstep(.009,.089,p.z);
	vec4 q = normalize(mix(vec4(0.,0.,0.,1.),bend,w));
	VERTEX = rotate_by(q,p);
	NORMAL = rotate_by(q,NORMAL);
	axis = normalize(mat3(MODELVIEW_MATRIX)*rotate_by(q,vec3(0.,0.,1.)));
}

float line(float d,float half_width) {
	float aa = max(.00009,.64*fwidth(d));
	return 1.-smoothstep(half_width-aa,half_width+aa,abs(d));
}

void fragment() {
	float a = atan(p.y,p.x);
	float z = p.z;
	float across = a*.045;
	float hem = min(abs(z-.225),min(abs(z-.080),abs(z-.093)));
	float piping = 0.;
	float seam;
	float along;
	vec3 leather = dye;
	float fold = 0.;
	if (panel==0) {
		// Curved thumb gusset, double wrist topstitch and a turned cuff.
		float side = sin(a-1.15-.29*smoothstep(.015,.083,z))*.04;
		float join = abs(side)-.00075;
		float welt = min(hem,abs(join));
		seam = line(welt,.00065)+.47*line(welt-.0023,.00042);
		along = hem<abs(join) ? across : z;
		piping = line(welt-.0011,.00058);
		leather *= 1.-.16*smoothstep(.0,.024,-p.x)*(1.-smoothstep(.052,.079,z));
		// Contact shadow along the base of the thumb and curled fingertips.
		float gusset = length((p-vec3(-.022,.030-.41*(z-.018),.018))*vec3(1.,1.,.48))-.018;
		leather *= 1.-.28*exp(-max(0.,gusset)*245.);
		float grip = z+.34*p.y-.023;
		leather *= 1.-.26*(1.-smoothstep(-.002,.008,grip))*smoothstep(.002,.019,-p.x);
		leather *= .80+.20*smoothstep(-.01,.028,z);
		leather *= 1.-.19*exp(-abs(z-.075)*420.)-.11*exp(-abs(z-.101)*370.);
		fold = sin(466.*z+sin(3.*a)+2.*a)*(.73*exp(-abs(z-.058)*65.)+.36*exp(-abs(z-.111)*53.));
		float flex = z+.31*p.y+.004*sin(94.*p.y);
		fold += .55*sin(608.*flex)*exp(-abs(flex-.043)*88.);
		float reinforcement = z-.022+.24*p.y+.002*cos(p.y*112.);
		seam += .62*line(reinforcement,.00056)*smoothstep(.01,.026,p.x);
	} else {
		float edge = panel==2 ? p.x+.019-.25*z : p.y-.021*round((p.y-.001)/.021)-.001;
		seam = line(edge,.00065);
		along = z+p.x;
		leather *= panel==2 ? vec3(.91,.90,.876) : vec3(.99,.985,.97);
		leather *= .74+.26*smoothstep(-.025,.025,p.x);
		if (panel==2) {
			leather *= .85+.15*smoothstep(.015,.037,p.y);
			leather *= .84+.16*smoothstep(.008,.024,.061-z);
			fold = .48*sin(z*598.+129.*p.x)*exp(-abs(z-.024)*87.);
			seam += .68*line(p.y-.029+.38*z,.00054);
		} else {
			leather *= 1.-.23*exp(-abs(edge)*430.);
		}
	}
	float thread = smoothstep(.21,.42,abs(fract(along*305.)-.5));
	float grain = fract(52.982*fract(dot(floor((p.xy+p.z*vec2(.43,.87))*2550.),vec2(.06711,.00584))))-.5;
	float detail = 1.-smoothstep(.0007,.0025,fwidth(z)+fwidth(across));
	ALBEDO = leather*(1.-seam*(.34-.22*thread*detail)+.075*piping+.164*grain*detail+.06*fold);
	NORMAL = normalize(NORMAL+axis*(.068*fold+.04*grain*detail-.095*seam));
	ROUGHNESS = .76+.065*grain*detail;
}
