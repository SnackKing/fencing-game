shader_type spatial;
varying vec3 local;
void vertex(){local = VERTEX;}
void fragment(){
	vec2 p = vec2(local.x + local.z*0.34,local.y);
	vec2 q = abs(fract(vec2(p.x+p.y,p.x-p.y)*185.)-.5);
	float wires = smoothstep(.29,.43,max(q.x,q.y));
	ALBEDO = mix(vec3(.007,.011,.016),vec3(.12,.15,.18),wires*.58);
	METALLIC=.64;
	ROUGHNESS=.34;
}
