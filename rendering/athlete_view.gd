extends Node3D
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
const Body = preload("res://simulation/biomechanics/athlete.gd")
const Uniform = preload("res://rendering/uniform.gd")
var weapon := preload("res://rendering/weapon_view.gd").new()
var jacket := G.put(self,Uniform.jacket(),Cut.textile(Cut.TORSO))
var hood := preload("res://rendering/fencing_mask.gd").new()
var hips := G.put(self,Uniform.breeches(),Cut.textile(Cut.SEAT))
var belt := Uniform.belt(self)
var arms := []
var legs := []
var shoes := []
var hand := preload("res://rendering/free_hand.gd").new()

func _init(first_person := false) -> void:
	add_child(weapon)
	add_child(hood)
	add_child(hand)
	set_first_person(first_person)
	var sleeve := Cut.sleeve()
	var breeches := Cut.leg()
	for i in 2:
		arms.append(G.put(self,sleeve,Cut.textile(Cut.ARM)))
		legs.append(G.put(self,breeches,Cut.textile(Cut.LEG)))
		shoes.append(Cut.shoe(self))
	for item in arms+legs:
		item.custom_aabb = AABB(-Vector3.ONE*.69,Vector3.ONE*1.38)

	set_skin(not first_person)

func set_first_person(enabled: bool) -> void:
	hood.visible = not enabled
	jacket.visible = not enabled

# Presentation only. Both outfits fit the same reach and scoring geometry.
func set_skin(warm: bool) -> void:
	hood.grille.set_shader_parameter("skin",Color("482819") if warm else Color("351c15"))
	hand.skin.albedo_color = Color("965f48") if warm else Color("724535")
	hand.nail.albedo_color = Color("bd7d66") if warm else Color("995f4b")

func set_coach(enabled: bool) -> void:
	for item in [jacket,hips]+arms+legs:
		item.material_override.set_shader_parameter("coach",enabled)
	hood.bib_material.set_shader_parameter("coach",enabled)
	belt.visible = not enabled

func update(body: Body) -> void:
	var j := body.joints
	weapon.update(body.w,j.elbow)
	hand.fit(body)
	Cut.fit(arms[0],j.shoulder,j.elbow,j.hand.lerp(j.elbow,.34),j.chest)
	Cut.fit(arms[1],j.free,j.off_elbow,j.off.lerp(j.off_elbow,.19),j.chest)
	Cut.fit(legs[0],j.fhip,j.fknee,j.fankle,j.hip)
	Cut.fit(legs[1],j.bhip,j.bknee,j.bankle,j.hip)
	Cut.plant(shoes[0],j.fankle,j.ftoe)
	Cut.plant(shoes[1],j.bankle,j.btoe)
	var yaw := PI if body.side>0 else 0.0
	var chest: Vector3 = (j.shoulder+j.free)*.5+body.forward*(.011+.028*body.balance.drive)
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
	hips.position = j.hip
	hips.rotation.y = yaw+body.hand*hip_turn
	belt.transform = hips.transform.scaled_local(Vector3(body.hand,1,1))
	if hood.visible: hood.fit(body)
