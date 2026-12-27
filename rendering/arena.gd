extends Node3D
const G = preload("res://rendering/geometry.gd")
const Gym = preload("res://rendering/gym.gd")
var stadium := Node3D.new()
var gym: Gym
var environment: Environment
var lamps := []
var signals := Node3D.new()
var signs: Array[Label3D] = []

var cold := G.material("c7d9ed",0,1.25)
var blue := G.material("508cdb",0,0.8)
var navy := G.material("0e1829",0.12)
var line := G.material("eff6ff",0.1,0.23)
var strip := ShaderMaterial.new()
var lights := []

func set_review(enabled: bool) -> void:
	# Keep the blades clear of both scoring posts and bright fascia text.
	signals.visible = not enabled
	for sign in signs: sign.visible = not enabled

func set_training(training: bool) -> void:
	if training and not gym:
		gym = Gym.new()
		add_child(gym)
	if gym: gym.visible = training
	stadium.visible = not training
	environment.ambient_light_color = Color("e6edf2") if training else Color("b6cbe1")
	environment.ambient_light_energy = .64 if training else .32
	lights[0].light_energy = 1.05 if training else .87
	lights[1].light_energy = .45 if training else .29

func _init() -> void:
	add_child(stadium)
	stadium.add_child(signals)
	strip.shader = preload("res://rendering/strip.gdshader")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e := env.environment
	environment = e
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var ceiling := ShaderMaterial.new()
	ceiling.shader = preload("res://rendering/venue.gdshader")
	e.sky.sky_material = ceiling
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b6cbe1")
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.26
	e.glow_bloom = 0.01
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57,-52,0)
	sun.light_energy = 0.87
	sun.light_color = Color("fff4e9")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 23
	sun.light_angular_distance = 4.0
	sun.shadow_blur = 2.3
	sun.shadow_normal_bias = 0.45
	add_child(sun)
	lights.append(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28,141,0)
	rim.light_color = Color("a2c8ff")
	rim.light_energy = .29
	rim.light_specular = .35
	add_child(rim)
	lights.append(rim)
	var floor_mat := G.material("0b1425")
	floor_mat.roughness = .96
	floor_mat.metallic_specular = .17
	G.box(stadium,Vector3(0,-0.58,0),Vector3(45,0.18,55),floor_mat)
	var apron := ShaderMaterial.new()
	apron.shader = preload("res://rendering/platform.gdshader")
	G.box(stadium,Vector3(0,-0.255,0),Vector3(4.5,0.45,20),apron)
	G.box(stadium,Vector3(0,-0.017,0),Vector3(1.5,0.032,18),strip)
	for i in range(-9,10):
		G.box(stadium,Vector3(0,0,i),Vector3(1.5,0.001,0.006),navy)
	for i in 8: G.box(stadium,Vector3(-0.672+i*0.192,0.001,0),Vector3(0.102,0.002,0.04),line)
	for s in [-1,1]:
		for z in [2,7]: G.box(stadium,Vector3(0,0.001,z*s),Vector3(1.5,0.002,0.045),line)
		for j in 20: G.box(stadium,Vector3(0,0.0006,s*(5.04+j*0.1)),Vector3(1.5,0.001,0.047),G.material("687f96",0.45))
		G.box(stadium,Vector3(s*0.77,-0.01,0),Vector3(0.022,0.018,18),blue)
		G.box(stadium,Vector3(s*2.22,-0.02,0),Vector3(0.025,0.024,20),cold)
		for i in 7:
			var z := (i-3)*3.34
			var housing := G.box(stadium,Vector3(s*1.55,5.28,z),Vector3(0.39,0.13,2.95),navy)
			housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var fixture := G.box(stadium,Vector3(s*1.55,5.19,z),Vector3(0.31,0.05,2.75),cold)
			fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i%2==1:
				var l := OmniLight3D.new()
				l.position = Vector3(s*2.35,3.45,z)
				l.omni_range = 6.25
				l.light_energy = 0.38
				l.light_color = Color("dcecff")
				add_child(l)
				lights.append(l)
		for end in [true,false]:
			var bank := Node3D.new()
			stadium.add_child(bank)
			bank.rotation.y = (PI/2 if not end else 0.0)+(PI if s<0 else 0.0)
			bank.position = Vector3(0,0,s*12) if end else Vector3(s*8.6,0,0)
			stands(bank,end,s<0)
		var post := G.rod(signals,.041,.038,G.material("425367",.65),32)
		G.align_part(post,Vector3(s*2.8,-.49,0),Vector3(s*2.8,1.4,0))
		G.box(signals,Vector3(s*2.8,1.44,0),Vector3(.139,.185,.69),navy)
		for i in 2:
			var center := Vector3(s*2.8,1.45,(i-.5)*.332)
			var lamp := G.rod(signals,.072,.072,G.material("344356",.22),32)
			G.align_part(lamp,center-Vector3.BACK*.151,center+Vector3.BACK*.151)
			lamp.position.y += .066
			for edge in [-1,1]:
				G.box(signals,center+Vector3.BACK*(edge*.152),Vector3(.148,.21,.016),navy)
			lamps.append(lamp)

# The seating inclines away from the piste. Railings, boards and the
# balcony stay in world space and occlude different rows as the camera moves.
func stands(bank: Node3D,end: bool,mirror: bool) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://rendering/stands.gdshader")
	material.set_shader_parameter("columns",42. if end else 54.)
	material.set_shader_parameter("mirror",mirror)
	var quad := QuadMesh.new()
	quad.size = Vector2(24 if end else 31,5.75)
	var seats := G.put(bank,quad,material,Vector3(0,3.0,1.48))
	seats.rotation.x = 0.545
	seats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var width := 17.2 if end else 24.0
	var board := ShaderMaterial.new()
	board.shader = preload("res://rendering/fascia.gdshader")
	G.box(bank,Vector3(0,0.12,-0.02),Vector3(width,1.21,0.14),navy)
	G.box(bank,Vector3(0,0.28,-0.13),Vector3(width,0.77,0.08),board)
	G.box(bank,Vector3(0,0.69,-0.14),Vector3(width,0.021,0.042),blue)
	var rail := G.material("8394aa",0.72)
	for y in [0.81,1.035]:
		G.box(bank,Vector3(0,y,0.12),Vector3(width,0.026,0.031),rail)
	for i in range(-4,5):
		G.box(bank,Vector3(i*width/8,0.865,0.12),Vector3(0.03,0.36,0.036),rail)
	for x in [-6,0,6]:
		var sign := Label3D.new()
		sign.text = "É P É E      /      0 1"
		sign.position = Vector3(x,0.29,-0.18)
		sign.rotation.y = PI
		sign.font_size = 96
		sign.pixel_size = 0.0038
		sign.modulate = Color("b1cce3")
		sign.outline_size = 0
		sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bank.add_child(sign)
		signs.append(sign)
	G.box(bank,Vector3(0,5.92,3.14),Vector3(36,1.14,1.32),navy)
	G.box(bank,Vector3(0,5.39,2.46),Vector3(36,0.023,0.05),blue)
	for i in range(-5,6):
		G.box(bank,Vector3(i*2.65,5.87,2.42),Vector3(1.74,0.043,0.08),cold)
