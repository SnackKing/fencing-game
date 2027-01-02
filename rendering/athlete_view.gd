extends Node3D
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Uniform = preload("res://rendering/uniform.gd")
var weapon := preload("res://rendering/weapon_view.gd").new()
var rims := []
var sleeves := []
var jacket := G.put(self,Uniform.jacket(rims),Cut.textile(Cut.TORSO))
var hood := preload("res://rendering/fencing_mask.gd").new()

var belt := Uniform.belt(self)
var croissard := Uniform.croissard(self)
var arms := []
var legs := []
var shoes := []
var hand := preload("res://rendering/free_hand.gd").new()

func _init(first_person := false) -> void:
	add_child(weapon)
	add_child(hood)
	add_child(hand)
	set_first_person(first_person)
	for rim in rims: sleeves.append(Cut.sleeve(rim))
	var breeches := Cut.leg()
	for i in 2:
		arms.append(G.put(self,sleeves[i],Cut.textile(Cut.ARM)))
		legs.append(G.put(self,breeches,Cut.textile(Cut.LEG)))
		shoes.append(Cut.shoe(self))
	for item in arms+legs:
		item.custom_aabb = AABB(-Vector3.ONE*.69,Vector3.ONE*1.38)
	# The first dress() call can match the cached starter kit.
	_apply_finishes(outfit)

func set_first_person(enabled: bool) -> void:
	hood.visible = not enabled
	jacket.visible = not enabled
	croissard.visible = not enabled

func set_head_layer(layer_mask: int) -> void:
	jacket.layers = layer_mask
	for child in hood.get_children():
		if child is VisualInstance3D: child.layers = layer_mask
	for child in belt.get_children():
		if child is VisualInstance3D: child.layers = layer_mask
	for child in croissard.get_children():
		if child is VisualInstance3D: child.layers = layer_mask

# Presentation only. Both outfits fit the same reach and scoring geometry.
func set_coach(enabled: bool) -> void:
	for item in [jacket]+arms+legs:
		item.material_override.set_shader_parameter("coach",enabled)
	hood.bib_material.set_shader_parameter("coach",enabled)
	var strap_web := croissard.get_node_or_null("Webbing") as MeshInstance3D
	if strap_web and strap_web.material_override is StandardMaterial3D:
		(strap_web.material_override as StandardMaterial3D).albedo_color = Color("181b21") if enabled else Color("cfd5dc")
	belt.visible = not enabled

func update(body: Body) -> void:
	var j := body.joints
	weapon.update(body.w,j.elbow)
	hand.fit(body)
	Cut.fit(arms[0],j.shoulder.lerp(j.chest,.145),j.elbow,weapon.visual_palm.lerp(j.elbow,.34),j.chest)
	Cut.fit(arms[1],j.free.lerp(j.chest,.155),j.off_elbow,j.off.lerp(j.off_elbow,.19),j.chest)
	Cut.fit(legs[0],j.fhip,j.fknee,j.fankle,j.hip)
	Cut.fit(legs[1],j.bhip,j.bknee,j.bankle,j.hip)
	Cut.plant(shoes[0],j.fankle,j.ftoe)
	Cut.plant(shoes[1],j.bankle,j.btoe)
	var yaw := PI if body.side>0 else 0.0
	var chest: Vector3 = ((j.shoulder+j.free)*.5).lerp(j.chest,.58)+body.forward*(.032*(1.-body.balance.drive)+.011+.028*body.balance.drive)
	var waist: Vector3 = j.hip-body.forward*.019*body.balance.drive
	var back: Vector3 = chest-waist
	var turn: float = atan2((j.shoulder-j.free).dot(body.forward),(j.shoulder-j.free).dot(body.lateral))
	var basis_body := Basis(Vector3.UP,yaw+body.hand*turn)
	var spine := Basis(Quaternion(Vector3.UP,back.normalized()))*basis_body
	jacket.transform = Transform3D(spine*Basis.from_scale(Vector3(1,back.length()/.55,1)),waist)
	var hip_axis: Vector3 = j.fhip-j.bhip
	var hip_turn := atan2(hip_axis.dot(body.forward),hip_axis.dot(body.lateral))
	jacket.material_override.set_shader_parameter("twist",body.hand*(hip_turn-turn))
	jacket.material_override.set_shader_parameter("breath",body.balance.breath)
	jacket.material_override.set_shader_parameter("hand",body.hand)
	var pelvis := Transform3D(Basis(Vector3.UP,yaw+body.hand*hip_turn),j.hip)
	belt.transform = pelvis.scaled_local(Vector3(body.hand,1,1))
	croissard.transform = pelvis
	var inv_pelvis := pelvis.affine_inverse()
	jacket.material_override.set_shader_parameter("pelvis",jacket.transform.affine_inverse()*pelvis)
	jacket.material_override.set_shader_parameter("upper",inv_pelvis*j.fhip)
	jacket.material_override.set_shader_parameter("join",inv_pelvis*j.fknee)
	jacket.material_override.set_shader_parameter("lower",inv_pelvis*j.bhip)
	jacket.material_override.set_shader_parameter("off_dir",inv_pelvis*j.bknee)
	for i in 2:
		var arm: MeshInstance3D = arms[i]
		var side := -body.hand if i==0 else body.hand
		var sleeve: ArrayMesh = sleeves[0 if side>0 else 1]
		if arm.mesh!=sleeve: arm.mesh = sleeve
		var mat := arm.material_override as ShaderMaterial
		var yoke := jacket.transform
		yoke.origin -= arm.position
		mat.set_shader_parameter("yoke",yoke)
		mat.set_shader_parameter("hand",side)
		mat.set_shader_parameter("twist",body.hand*(hip_turn-turn))
		mat.set_shader_parameter("breath",body.balance.breath)
	if hood.visible:
		hood.fit(body)
		var inv_jacket := jacket.transform.affine_inverse()
		var hood_to_jacket := inv_jacket*hood.transform
		jacket.material_override.set_shader_parameter("bib_drape",true)
		jacket.material_override.set_shader_parameter("collar",hood_to_jacket)
		hood.bib_material.set_shader_parameter("bib_drape",true)
		hood.bib_material.set_shader_parameter("yoke",hood_to_jacket)
		hood.bib_material.set_shader_parameter("pelvis",hood_to_jacket.affine_inverse())

const Kit = preload("res://core/kit.gd")
var outfit := Kit.EMPTY.duplicate()
var marking: SubViewport

func _apply_finishes(kit: Dictionary) -> void:
	hood.grille.set_shader_parameter("design",kit.mask)
	weapon.finish.set_shader_parameter("finish",kit.guard)
	weapon.glove.leather.set_shader_parameter("dye",Color(Kit.LEATHER[kit.glove]))
	for leg in legs:
		leg.material_override.set_shader_parameter("sock_color",Kit.SOCK_COLORS[kit.sock])

func dress(kit: Dictionary) -> void:
	if not Kit.valid(kit) or kit==outfit: return
	_apply_finishes(kit)
	if kit.shoe!=outfit.shoe:
		for i in 2:
			var previous: Node3D = shoes[i]
			shoes[i] = Cut.shoe(self,kit.shoe)
			shoes[i].transform = previous.transform
			remove_child(previous)
			previous.queue_free()
	if kit.surname!=outfit.surname or kit.nation!=outfit.nation:
		print_back(kit.surname,kit.nation)
	outfit = kit.duplicate()

# A one-shot texture follows the curved jacket, including twists in replay.
func print_back(surname: String,nation: String) -> void:
	var ink := jacket.material_override as ShaderMaterial
	var enabled := not surname.is_empty() or not nation.is_empty()
	ink.set_shader_parameter("printed",enabled)
	if not enabled: return
	if not marking:
		marking = SubViewport.new()
		marking.size = Vector2i(768,384)
		marking.disable_3d = true
		marking.transparent_bg = true
		add_child(marking)
		ink.set_shader_parameter("lettering",marking.get_texture())
		for i in 2:
			var label := Label.new()
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_constant_override("outline_size",3)
			label.add_theme_color_override("font_outline_color",Color.WHITE)
			label.size = Vector2(768,164)
			marking.add_child(label)
	for i in 2:
		var label := marking.get_child(i) as Label
		label.text = surname if i==0 else nation
		var font_size := 136 if i==0 else 151
		while ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>708:
			font_size -= 2
		label.add_theme_font_size_override("font_size",font_size)
		label.position = Vector2(0,97 if surname.is_empty() or nation.is_empty() else 19+144*i)
		label.size = Vector2(768,164)
	marking.render_target_update_mode = SubViewport.UPDATE_ONCE
