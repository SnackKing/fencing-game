shader_type canvas_item;
// Give close-ups a deliberate edge where the arm or shoe crosses the frame.
uniform bool detail = false;
void fragment() {
	vec4 scene = texture(TEXTURE,UV);
	vec2 d = abs(UV-.5)-.473;
	float dist = length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-.026;
	if (detail) {
		vec3 bg = mix(vec3(.045,.104,.17),vec3(.126,.255,.331),1.-length(UV-.5)*1.5);
		scene.rgb = mix(bg,scene.rgb,scene.a);
		scene.rgb = mix(scene.rgb,vec3(.22,.34,.44),smoothstep(-.0027,-.001,dist));
		scene.a = 1.-smoothstep(-.001,.001,dist);
	} else {
		// Fade the full-body view at the sides so the blade never ends at a hard edge.
		scene *= smoothstep(0.,.09,UV.x)*smoothstep(1.,.91,UV.x)*smoothstep(0.,.05,UV.y);
	}
	COLOR = scene;
}
