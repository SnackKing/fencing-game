shader_type spatial;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float band(float d,float w,float aa) {
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}

void fragment() {
	vec2 p = ground;
	vec2 fw = max(fwidth(p)*.6,vec2(.0001));
	vec2 tile = floor(p + .5);
	float rubber = grain(floor(p*385.));
	float speckle = (rubber-.5)*(1.-smoothstep(.001,.006,length(fw)));
	vec2 join = abs(fract(p+.5)-.5);
	float seam = max(band(join.x,.001,fw.x),band(join.y,.001,fw.y))*(1.-smoothstep(.002,.01,fw.x));
	float x = abs(mod(p.x+1.6,3.2)-1.6);
	float z = abs(p.y);
	// Rubber flooring with taped training lanes and a dashed centre mark.
	float edge = band(x-.77,.025,fw.x)*step(z,9.);
	float dash = band(z,.021,fw.y)*step(x,.77)*step(fract(x/.22+.28),.54);
	float cross = max(band(z-2.,.024,fw.y),band(z-7.,.024,fw.y))*step(x,.77);
	float paint = max(edge,max(dash,cross));
	vec3 mat = mix(vec3(.037,.041,.042),vec3(.045,.051,.054),smoothstep(.73,.8,x));
	mat *= 1.+.05*(grain(tile)-.5)+.23*speckle-.14*seam;
	mat = mix(mat,vec3(.45,.455,.435)*(1.+.07*speckle),paint);
	float edge_fade = smoothstep(0.,1.1,10.-abs(p.x))*smoothstep(0.,1.6,11.-abs(p.y));
	float skylight = exp(-.18*pow(abs(p.x)-4.9,2.));
	float soft = .82+.056*cos(.98*p.y)+.034*sin(p.x*2.1+p.y*.7);
	float wear = (.5+.5*sin(23.*p.x+2.3*p.y+.8*sin(9.*p.y)))*exp(-4.*x*x);
	float mottling = grain(floor(p*57.))-.5;
	float bench = exp(-2.4*pow(max(abs(abs(p.x)-6.15)-2.6,0.),2.)-2.7*pow(abs(p.y+9.91),2.));
	float cubby = exp(-2.*pow(max(abs(abs(p.x)-8.65)-.95,0.),2.)-4.*pow(abs(p.y+8.35),2.));
	mat *= soft+.052*wear+.075*mottling;
	mat *= (1.-.60*bench)*(1.-.58*cubby);
	ALBEDO = mat*(.47+.53*edge_fade)*(1.+.27*skylight);
	ROUGHNESS = .68+.1*speckle+.09*paint;
	SPECULAR = .18;
}
