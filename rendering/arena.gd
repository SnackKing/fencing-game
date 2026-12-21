extends Node3D
const G = preload("res://rendering/geometry.gd")
var lamps := []
var cold := G.material("bde4ff",0,2.2)
var blue := G.material("397bdf",0,1.3)
var navy := G.material("0e1829",0.12)
var line := G.material("eff6ff",0.1,0.23)
var strip := ShaderMaterial.new()
var lights := []
func _init() -> void:
	strip.shader = preload("res://rendering/strip.gdshader")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e := env.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("080e1b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a9c0da")
	e.ambient_light_energy = 0.53
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.26
	e.glow_bloom = 0.035
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-64,-34,0)
	sun.light_energy = 0.74
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 23
	sun.light_angular_distance = 1.8
	add_child(sun)
	lights.append(sun)
	G.box(self,Vector3(0,-0.58,0),Vector3(45,0.18,55),navy)
	G.box(self,Vector3(0,-0.255,0),Vector3(4.5,0.45,20),G.material("182c49"))
	G.box(self,Vector3(0,-0.017,0),Vector3(1.5,0.032,18),strip)
	for i in range(-9,10):
		G.box(self,Vector3(0,0,i),Vector3(1.5,0.001,0.006),navy)
	for i in 8: G.box(self,Vector3(-0.672+i*0.192,0.001,0),Vector3(0.102,0.002,0.04),line)
	for s in [-1,1]:
		for z in [2,7]: G.box(self,Vector3(0,0.001,z*s),Vector3(1.5,0.002,0.045),line)
		for j in 20: G.box(self,Vector3(0,0.0006,s*(5.04+j*0.1)),Vector3(1.5,0.001,0.047),G.material("687f96",0.45))
		G.box(self,Vector3(s*0.77,-0.01,0),Vector3(0.028,0.018,18),cold)
		G.box(self,Vector3(s*2.22,-0.02,0),Vector3(0.045,0.04,20),blue)
		for i in 7:
			var z := (i-3)*3.34
			var housing := G.box(self,Vector3(s*1.55,5.28,z),Vector3(0.39,0.13,2.95),navy)
			housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var fixture := G.box(self,Vector3(s*1.55,5.19,z),Vector3(0.31,0.05,2.75),cold)
			fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i%2==1:
				var l := OmniLight3D.new()
				l.position = Vector3(s*1.7,3.95,z)
				l.omni_range = 6.5
				l.light_energy = 1.28
				l.light_color = Color("e5efff")
				add_child(l)
				lights.append(l)
		for end in [true,false]:
			var bank := Node3D.new()
			add_child(bank)
			bank.rotation.y = (PI/2 if not end else 0.0)+(PI if s<0 else 0.0)
			bank.position = Vector3(0,0,s*12) if end else Vector3(s*6,0,0)
			stands(bank)
		G.box(self,Vector3(s*2.8,0.65,0),Vector3(0.16,1.5,0.08),navy)
		for i in 2:
			var lamp := G.box(self,Vector3(s*2.8,1.46,(i-0.5)*0.39),Vector3(0.19,0.19,0.36),G.material("23354b"))
			lamps.append(lamp)
		var sign := Label3D.new()
		sign.text = "É P É E     /     0 1"
		sign.position = Vector3(0,4.65,s*11.7)
		sign.rotation.y = PI if s>0 else 0.0
		sign.font_size = 72
		sign.modulate = Color("9fc8ff")
		add_child(sign)
func stands(bank: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 304
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var sphere := SphereMesh.new()
	sphere.rings = 4
	sphere.radial_segments = 8
	var mat := G.material("ffffff")
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = mat
	multi.mesh = sphere
	multi.instance_count = 8*42*2
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.add_child(node)
	for row in 8:
		G.box(bank,Vector3(0,row*0.48-0.25,row*0.83),Vector3(26,0.52,0.88),navy)
		for k in 42:
			var p := Vector3((k-20.5)*0.61,row*0.48+0.39+rng.randf_range(-0.06,0.06),row*0.83)
			var idx := (row*42+k)*2
			for part in 2:
				var size := Vector3(0.37,0.61,0.25) if part==0 else Vector3(0.166,0.225,0.18)
				multi.set_instance_transform(idx+part,Transform3D(Basis.from_scale(size),p+Vector3.UP*0.375*part))
				multi.set_instance_color(idx+part,Color(["162034","1e2734","192433","172337","283045"][rng.randi_range(0,4)] if part==0 else "453f41")*rng.randf_range(0.035,0.14))
	G.box(bank,Vector3(0,0.43,-0.55),Vector3(25,1.1,0.14),navy)
	G.box(bank,Vector3(0,0.95,-0.65),Vector3(25,0.025,0.045),blue)
