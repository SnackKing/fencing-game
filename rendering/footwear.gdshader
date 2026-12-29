shader_type spatial;
uniform int model = 0;
uniform vec3 fabric : source_color;
uniform vec3 overlay : source_color;
uniform vec3 accent : source_color;
varying vec3 pos;
void vertex() { pos=vec3(VERTEX.x,-VERTEX.z,VERTEX.y); }

float border(float dist,float width) {
	float aa = max(.0002,fwidth(dist)*.7);
	return 1.-smoothstep(width-aa,width+aa,abs(dist));
}

void fragment() {
	float z=pos.z;
	float y=pos.y;
	float heel = -.022+.038*smoothstep(.057,.118,y);
	float cap = .157+.027*smoothstep(.026,.075,y);
	float trim = .039+.022*(1.-smoothstep(-.052,.058,z))+.010*smoothstep(.131,.191,z);
	float panel = 0.;
	float piping = 0.;
	float edge = 0.;
	if (model==1) {
		// Low racing upper with a floating heel band and a drag panel.
		edge = y-.048+.009*cos(31.*z);
		panel = max(border(z-.023+y*.41,.026),step(z,heel));
		piping = border(edge,.004)+border(y-.096,.009)*step(z,.018);
	} else if (model==2) {
		// Vented instep cage, angled bands and a reinforced heel.
		edge = z-.38*y;
		panel = max(border(edge-.035,.01),border(edge-.074,.009));
		piping = max(border(edge-.054,.007),step(z,heel));
	} else if (model==3) {
		// High cup and toe shield.
		heel += .031-.04*smoothstep(.025,.091,y);
		cap -= .018;
		edge = length((pos.zy-vec2(-.009,.043))*vec2(.75,1.));
		panel = max(step(z,heel),step(cap,z));
		piping = border(edge-.039,.008)*step(z,.048)+border(z-cap,.006);
	} else {
		// Wrap-around lateral stabilizer and a rippled flex zone.
		trim += .011+.006*cos(47.*z);
		edge = y-trim;
		panel = step(edge,0.)+step(z,heel);
		piping = border(edge,.006)+border(z-heel,.009);
	}
	float guard = max(step(cap,z),max(step(z,heel),step(y,trim)));
	float stitched = border(z-heel,.001)+border(z-cap,.001)+border(y-trim,.001);
	vec3 base = mix(fabric,overlay,clamp(guard*.84+panel,0.,1.));
	base = mix(base,accent,clamp(piping,0.,1.));
	vec2 weave = vec2(z,y+abs(pos.x)*.72)*1100.;
	float knit = smoothstep(.41,.93,sin(weave.x)*sin(weave.y));
	float detail = 1.-smoothstep(.001,.005,fwidth(z)+fwidth(y));
	ALBEDO = base*(1.-.19*stitched-.31*knit*detail*(1.-guard));
	ROUGHNESS = mix(.78,.43,guard);
}
