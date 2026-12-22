shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float columns;
uniform bool mirror;

// Deliberately out of focus even on the nearest bank. No face texture or
// details. Variation is fixed to the seating, independent of the camera.
vec3 random3(vec2 id) {
	vec3 h = fract(id.xyx*vec3(.1031,.1030,.0973));
	h += dot(h,h.yxz+33.33);
	return fract((h.xxy+h.yzz)*h.zyx);
}

float contour(vec2 p,vec2 radii) {
	return length(p/radii)-1.;
}

vec3 row(vec3 back,vec2 p,float level,float light) {
	vec2 id = vec2(floor(p.x),level);
	vec3 h = random3(id);
	vec3 v = random3(id+vec2(61.,23.));
	vec2 seat = vec2(fract(p.x)-.5,p.y-level);
	float blur = .115+.041*h.y;
	float y = seat.y-.065*h.x;
	vec2 q = vec2(seat.x-.11*(v.y-.5),y);
	// Upholstery and the rim of the folding seat.
	float chair = max(abs(seat.x)-.425,abs(y-.23)-.25);
	vec3 edge = vec3(.007,.022,.056)*(.44+.56*v.z);
	back = mix(back,edge*(.24+.56*smoothstep(.31,.51,y)),1.-smoothstep(-blur,blur,chair));
	if (h.z<.14) return back;
	q.x += (.5-v.x)*q.y*.28;
	q.y *= .91+.17*h.y;
	float head = contour(q-vec2(.0,.805),vec2(.158+.042*v.y,.228));
	float body = contour(q-vec2(0.,.129),vec2(.407+.06*h.x,.486));
	float silhouette = min(head*.18,body*.38);
	float occ = 1.-smoothstep(-blur,blur,silhouette);
	vec3 tint = mix(vec3(.005,.012,.027),vec3(.022,.047,.083),h.x);
	tint = mix(tint,vec3(.042,.022,.022),smoothstep(.83,1.,v.x));
	float rim = .66*exp(-abs(silhouette)*15.)*smoothstep(.2,.93,q.y+.38*q.x);
	float jacket = (.09+.68*pow(v.z,3.))*(1.-smoothstep(.45,.67,q.y));
	vec3 shade = vec3(.001,.002,.005)+tint*light*(rim+jacket);
	vec2 glint = (q-vec2(.17,.51))*vec2(1.,.9);
	float lamp = exp(-dot(glint,glint)*175.)*smoothstep(.952,1.,v.z);
	return mix(back,shade,occ)+lamp*vec3(.15,.21,.32);
}

void fragment() {
	vec2 uv = vec2(mirror ? 1.-UV.x : UV.x,1.-UV.y);
	vec2 p = vec2((uv.x-.5)*columns+32.,uv.y*8.7);
	float aisle = abs(fract((p.x+6.)/12.)-.5)*12.;
	float light = (.49+.24*cos(p.x*.8+p.y*.26)+.2*sin(p.x*1.87-p.y*.7));
	vec3 dark = vec3(.001,.002,.006);
	vec3 bank = row(dark,p,floor(p.y),light);
	bank = row(bank,p,floor(p.y)-1.,light);
	float tread = fract(p.y*2.);
	vec3 stair = dark+vec3(.004,.01,.023)*smoothstep(.49,1.,tread);
	stair += vec3(.043,.071,.116)*exp(-abs(aisle-.963)*22.);
	vec2 d = vec2(aisle-.65,(tread-.62)*.57);
	stair += vec3(.19,.102,.047)*exp(-dot(d,d)*85.);
	bank = mix(stair,bank,smoothstep(.90,1.13,aisle));
	float falloff = smoothstep(.0,.085,min(uv.x,1.-uv.x))*(1.-smoothstep(.58,1.,uv.y));
	vec3 haze = vec3(.001,.006,.015)*exp(-pow(abs(uv.y-.42)*3.,2.))*(.56+.38*cos(.37*p.x));
	ALBEDO = mix(dark,bank+haze,falloff);
}
