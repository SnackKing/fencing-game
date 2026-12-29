extends SceneTree
## Render the store artwork from the game's kit, fencing poses and scoring lights.
## Run with a graphics device, e.g. tools/godot --no-focus --windowed --audio-driver Dummy --script tools/cover.gd

const Arena = preload("res://rendering/arena.gd")
const Fencer = preload("res://rendering/athlete_view.gd")
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
const WORDMARK = preload("res://assets/double-touch.svg")
const STORE := "res://build/Store/"
const SCALE := 4
const SIZE := Vector2i(630,500)
const RED := Color("ff394c")
const GREEN := Color("20f2a6")
var view := SubViewport.new()
var camera := Camera3D.new()
var arena := Arena.new()

func _initialize() -> void:
	call_deferred("shoot")

func shoot() -> void:
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STORE))
	if err != OK:
		push_error(error_string(err))
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	view.size = SIZE*SCALE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var monitor := TextureRect.new()
	monitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	monitor.texture = view.get_texture()
	root.add_child(monitor)
	monitor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(arena)
	arena.stadium.visible = false
	arena.environment.background_mode = Environment.BG_CANVAS
	arena.environment.background_canvas_max_layer = -1
	arena.environment.ambient_light_energy = .16
	arena.environment.glow_intensity = .43
	for light in arena.lights.slice(2): light.visible = false
	arena.lights[0].light_energy = 1.12
	arena.lights[1].light_energy = .7
	view.add_child(camera)
	title()
	var background := backdrop()
	for portrait in [false,true]:
		background.set_shader_parameter("piste",not portrait)
		var cast := Node3D.new()
		view.add_child(cast)
		if portrait:
			camera.set_orthogonal(.646,.025,28.)
			camera.position = Vector3(1.8,1.515,0)
			camera.look_at(Vector3(0,1.54,0))
		else:
			camera.set_orthogonal(2.075,.025,28.)
			camera.position = Vector3(5,1.37,.75)
			camera.look_at(Vector3(0,1.335,-.031))
			camera.rotate_object_local(Vector3.BACK,deg_to_rad(6.2))
		var red := Athlete.new(1.,-1. if portrait else 1.)
		var green := Athlete.new(-1.,1.)
		var left := pose(cast,red,portrait)
		var right := pose(cast,green,portrait)
		if not portrait:
			# Contact marks in the posed garment and mask's own coordinates.
			touch(left,red,right.jacket.to_global(Vector3(.006,.316,.138)),"Torso")
			touch(right,green,left.hood.to_global(Vector3(-.045,.016,.150)),"Mask")
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		var path := STORE+("Double-Touch-Masks" if portrait else "Double-Touch")
		err = im.save_png(path+"-master.png")
		if err == OK:
			im.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
			err = im.save_png(path+"-630x500.png")
		if err != OK:
			push_error("Could not write %s cover. %s" % [path,error_string(err)])
			quit(1)
			return
		print("Rendered ",path)
		cast.queue_free()
		await process_frame
	quit()

# A studio composition. Pose each athlete independently with the same commands
# and joint solver as play, then frame the actors relative to the masks.
func pose(cast: Node3D,body: Athlete,portrait: bool) -> Fencer:
	var s := body.side
	var cmd := Command.new()
	cmd.aim = Vector2(0,1.09 if s>0 else 1.162)
	cmd.extension = 1.
	cmd.hand.x = .066 if s>0 else .174
	cmd.depth = 1.02
	cmd.hand.y = -.058 if s>0 else .114
	if portrait:
		cmd.hand = Vector2(0,-.26)
		cmd.aim.y = .53
		cmd.extension = .29
	for i in 290:
		cmd.tick = i
		cmd.lunge = i==180 and s>0 and not portrait
		body.step(cmd,1./240)
	var fencer := Fencer.new()
	cast.add_child(fencer)
	fencer.update(body)
	fencer.hood.signal_color = RED if s>0 else GREEN
	if portrait:
		fencer.rotation.y = -s*.625
		fencer.hood.rotate_object_local(Vector3.RIGHT,.104)
		fencer.hood.rotate_object_local(Vector3.BACK,s*.047)
		fencer.position = Vector3(0,1.473,.228*s)-fencer.basis*body.joints.mask
	else:
		fencer.position = Vector3(0,0,.829*s)-body.joints.mask*Vector3(1,0,1)
	var light := OmniLight3D.new()
	cast.add_child(light)
	light.light_color = RED if s>0 else GREEN
	light.position = Vector3(-.16,1.62,.32*s) if portrait else Vector3(-.42,1.42,1.24*s)
	light.omni_range = .95 if portrait else 1.31
	light.light_energy = .255 if portrait else 1.57
	return fencer

func touch(fencer: Fencer,body: Athlete,hit: Vector3,target: String) -> void:
	var red := body.side>0
	var w := body.w
	var local := fencer.to_local(hit)
	var direction := (local-w.palm).normalized()
	# Circular bow for the studio pose, with the same fixed-length spans.
	var weights := w.load_contact.tangents
	for i in weights.size(): weights[i] = 1.-(2.*i+1.)/weights.size()
	w.load_contact.part = Athlete.TARGET_NAMES.find(target)
	w.load_contact.anchor = local
	w.load_contact.plane = Vector3.DOWN if red else Vector3.UP
	# Turning the grip also moves the socket. Settle the bell on the first
	# span of the loaded blade while keeping the hand and point fixed.
	for i in 6:
		w.angle = Vector2(atan2(direction.x*w.side,-direction.z*w.side),asin(direction.y))
		w.update_frame()
		w.rebuild_curve()
		direction = w.points[0].direction_to(w.points[1])
	var model := fencer.weapon
	model.update(w,body.joints.elbow)
	# A small silhouette boost for the listing thumbnail only.
	model.finish.set_shader_parameter("finish",4)
	model.bowl.scale *= 1.10
	model.liner.scale.x *= 1.10
	model.liner.scale.z *= 1.10
	var length := 0.
	for i in range(1,w.points.size()):
		length += w.points[i-1].distance_to(w.points[i])
	assert(absf(length-w.cfg.blade_length)<.00001 and local.distance_to(w.tip())<.00001)
	print("%s contact, %.4f m blade, %.4f m bow" % [target,length,w.load_contact.sag])
	flash(fencer,fencer.to_global(w.tip()),fencer.hood.signal_color)

func flash(fencer: Fencer,hit: Vector3,color: Color) -> void:
	var spill := OmniLight3D.new()
	fencer.add_child(spill)
	spill.global_position = hit + Vector3(.043,.012,.041 if color==RED else -.046)
	spill.omni_range = .26
	spill.light_energy = .027 if color==RED else .046
	spill.light_color = color
	var layer := CanvasLayer.new()
	fencer.add_child(layer)
	var star := ColorRect.new()
	layer.add_child(star)
	star.size = Vector2.ONE*88*SCALE
	star.position = camera.unproject_position(hit)-star.size*.5
	var shader := Shader.new()
	shader.code = """
	shader_type canvas_item;
	render_mode unshaded, blend_add;
	uniform vec3 tint : source_color;
	void fragment() {
		vec2 p = (UV - .5)*88.;
		float r = length(p);
		float aura = .51*exp(-.18*r) + .105*exp(-.0024*r*r);
		float beam = .78*exp(-abs(p.x)*.086-abs(p.y+.09*p.x)*1.87);
		float spark = .61*exp(-abs(p.y)*.165-abs(p.x-.19*p.y)*1.47);
		float center = exp(-r*r*.155);
		vec2 q = vec2(p.x*.74+p.y*.67,p.x*.67-p.y*.74);
		float rays = .51*exp(-abs(q.x)*.156-abs(q.y)*1.96) + .38*exp(-abs(q.x)*1.80-abs(q.y)*.165);
		vec3 light = tint*(aura+beam+spark+rays+center*2.) + vec3(1.)*(center+.23*beam);
		COLOR = vec4(light,1.-smoothstep(30.,43.,r));
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint",color)
	star.material = mat

func title() -> void:
	var layer := CanvasLayer.new()
	view.add_child(layer)
	var mark := TextureRect.new()
	mark.texture = WORDMARK
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.position = Vector2(35,29)*SCALE
	mark.size = Vector2(560,75)*SCALE
	layer.add_child(mark)
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.set_spacing(TextServer.SPACING_GLYPH,4*SCALE)
	var label := Label.new()
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",15*SCALE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = "FIRST-PERSON FENCING"
	label.position = Vector2(2,111)*SCALE
	label.size = Vector2(630,33)*SCALE
	layer.add_child(label)
	for s in [-1,1]:
		var bar := ColorRect.new()
		bar.color = RED if s<0 else GREEN
		bar.size = Vector2(115,5)*SCALE
		bar.position = Vector2(257.5+s*222.5,125)*SCALE
		layer.add_child(bar)

func backdrop() -> ShaderMaterial:
	var layer := CanvasLayer.new()
	layer.layer = -2
	view.add_child(layer)
	var panel := ColorRect.new()
	layer.add_child(panel)
	panel.size = SIZE*SCALE
	var shader := Shader.new()
	shader.code = """
	shader_type canvas_item;
	uniform bool piste;
	void fragment(){
		vec2 p = UV;
		float side = (p.x-.5)*1.4;
		float bloom = exp(-4.*(side*side + 2.*pow(abs(p.y-.62),2.)));
		vec3 color = vec3(.015,.028,.059) + vec3(.06,.116,.176)*bloom;
		color += vec3(.18,.006,.024) * exp(-5.*distance(p,vec2(.01,.6)));
		color += vec3(.001,.14,.098) * exp(-5.*distance(p,vec2(.99,.6)));
		if (piste) {
			// Hint at the far edge, centre mark and light on the piste.
			float v = (p.y - .848 - .055*(p.x-.5))/(.244 + .10*(p.x-.5));
			float floor_mask = smoothstep(-.03,.03,v)*(1.-smoothstep(.96,1.04,v));
			float grain2 = fract(52.982*fract(dot(floor(FRAGCOORD.xy*.25),vec2(.06711056,.00583715))))-.5;
			float edge = .60*exp(-abs(v)*110.) + .095*exp(-abs(v)*10.);
			float strip = .86*exp(-abs(p.x-.456+.118*v)*246.);
			float shine = exp(-11.*abs(p.x-.26+.044*v)) + exp(-11.*abs(p.x-.745-.039*v));
			float glint = .5+.5*cos(730.*v + 125.*p.x);
			vec3 metal = vec3(.052,.082,.105)*(.69+.10*glint+grain2*.38+.44*shine);
			color += floor_mask*(metal + vec3(.108,.14,.19)*strip*(1.-v));
			color += vec3(.21,.30,.39)*edge;
			color += floor_mask*shine*mix(vec3(.142,.005,.013),vec3(.00,.095,.074),smoothstep(.35,.65,p.x))*(1.02-v);
			color *= 1.-.45*smoothstep(.86,1.,p.y);
		}
		// Dither the dark gradients before downsampling.
		float grain = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		COLOR = vec4(color + (grain-.5)*.042,1.);
	}
	"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	panel.material = mat
	return mat
