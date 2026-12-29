extends RefCounted
## Two independent studios. The thumbnail sheet redraws only on a page
## change. The larger studio uses the actual kit, handedness and stance.
const Kit = preload("res://core/kit.gd")
const View = preload("res://rendering/athlete_view.gd")
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
var stage: SubViewport
var sheet: SubViewport
var objects: Node3D
var camera: Camera3D
var pivot := Node3D.new()
var fencer := View.new()
var body: Body
var pose := Command.new()
var spinning := true
var yaw := -.55
var detail := ""
var held := false

static func studio(parent: Node,dimensions: Vector2i,height: float) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = dimensions
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	parent.add_child(viewport)
	var eye := Camera3D.new()
	eye.set_orthogonal(height,.02,30.)
	eye.position.z = 8.
	viewport.add_child(eye)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdef9")
	env.ambient_light_energy = .56
	eye.environment = env
	for spec in [[Vector3(-39,-42,0),"fff6e9",.92],[Vector3(-25,142,0),"8bd4ff",1.38],[Vector3(-21,50,0),"c7e3ff",.34]]:
		var key := DirectionalLight3D.new()
		key.rotation_degrees = spec[0]
		key.light_color = Color(spec[1])
		key.light_energy = spec[2]
		viewport.add_child(key)
	return viewport

func setup(parent: Node,hand: int,grip: int,reduced: bool) -> void:
	body = Body.new(-1.,1. if hand==0 else -1.,grip==1)
	yaw *= body.hand
	spinning = not reduced
	pose.aim = Vector2(.064,1.47)
	pose.extension = .48
	pose.lean = .18
	for i in 130: body.step(pose,1./240.)
	stage = studio(parent,Vector2i(984,960),2.08)
	camera = stage.get_camera_3d()
	stage.add_child(pivot)
	pivot.add_child(fencer)
	fencer.position = -body.center
	fencer.update(body)
	pivot.rotation.y = yaw
	# A low, dark platform gives the planted soles a contact shadow.
	var pad := G.rod(pivot,.715,.715,G.material("25445b",.17),128)
	pad.position.y = -.013
	pad.scale.y = .024
	var ring := TorusMesh.new()
	ring.inner_radius = .688
	ring.outer_radius = .691
	G.put(pivot,ring,G.material("6db2cb",.15,.45))
	sheet = studio(parent,Vector2i(1056,480),3.)
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tick(1.)

func focus(slot: String) -> void:
	detail = slot
	if slot:
		yaw = {"mask":-.14,"guard":.58,"glove":-1.05,"shoe":1.04,"jacket":PI}[slot]*body.hand
		if slot=="jacket":
			var normal := fencer.jacket.basis.z
			yaw = PI-atan2(normal.x,normal.z)
		spinning = false
		pivot.rotation.y = yaw

func tick(dt: float) -> void:
	if spinning and not held:
		yaw += dt*.32*body.hand
		pivot.rotation.y = yaw
	var point := Vector3(0,.88,0)
	var size := 2.08
	var angle := .147
	match detail:
		"mask":
			point = body.joints.mask-body.center
			size = .65
			angle = .0
		"guard","glove":
			point = body.w.guard-body.center if detail=="guard" else body.joints.hand.lerp(body.joints.elbow,.25)-body.center
			size = .40 if detail=="guard" else .51
			angle = .22
		"shoe":
			point = body.joints.fankle-body.center+body.forward*.065
			size = .445
			angle = .24
		"jacket":
			point = fencer.jacket.transform*Vector3(0,.38,-.10)-body.center
			size = .89
	point = pivot.basis*point
	var weight := 1.-exp(-dt*15.)
	camera.size = lerpf(camera.size,size,weight)
	camera.rotation.x = lerpf(camera.rotation.x,-angle,weight)
	camera.position = camera.position.lerp(point+camera.basis.z*5.,weight)

func thumbnails(slot: String,indices: Array) -> void:
	if objects:
		sheet.remove_child(objects)
		objects.queue_free()
	objects = Node3D.new()
	sheet.add_child(objects)
	for i in indices.size():
		var anchor := Node3D.new()
		objects.add_child(anchor)
		anchor.position = Vector3((i%4-1.5)*1.65,1-floori(float(i)/4.),0.)
		var id: int = indices[i]
		match slot:
			"mask":
				var mask := preload("res://rendering/fencing_mask.gd").new()
				anchor.add_child(mask)
				mask.grille.set_shader_parameter("design",id)
				mask.rotation_degrees = Vector3(5,-19,-3)
				mask.scale = Vector3.ONE*2.21
				mask.position.y = .11
			"guard":
				var finish := ShaderMaterial.new()
				finish.shader = preload("res://rendering/steel.gdshader")
				finish.set_shader_parameter("finish",id)
				G.put(anchor,preload("res://rendering/equipment.gd").bell(),finish)
				var metal := G.material("b6c3d2",.7)
				G.align_part(G.rod(anchor,.009,.011,metal),Vector3.ZERO,Vector3(0,0,-.018))
				G.align_part(G.rod(anchor,.003,.003,metal),Vector3.ZERO,Vector3(0,0,-.084))
				anchor.rotation_degrees = Vector3(-12,137,0)
				anchor.scale = Vector3.ONE*6.35
				anchor.position.x += .052
			"shoe":
				var shoe := Cut.shoe(anchor,id)
				shoe.get_node("Ground").hide()
				shoe.position = Vector3(0,-.066,-.074)
				anchor.rotation_degrees = Vector3(12,69,3)
				anchor.scale = Vector3.ONE*4.36
			"glove":
				var glove := preload("res://rendering/glove.gd").new()
				anchor.add_child(glove)
				glove.leather.set_shader_parameter("dye",Color(Kit.LEATHER[id]))
				glove.position.z = -.1
				anchor.rotation_degrees = Vector3(12,-80,15)
				anchor.scale = Vector3.ONE*5.1
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

func thumbnail(i: int) -> AtlasTexture:
	var part := AtlasTexture.new()
	part.atlas = sheet.get_texture()
	part.region = Rect2((i%4)*264,floori(float(i)/4.)*160,264,160)
	part.filter_clip = true
	return part
