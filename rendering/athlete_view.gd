extends Node3D
const G = preload("res://rendering/geometry.gd")
const Body = preload("res://simulation/biomechanics/athlete.gd")
var cloth := G.material("e1e7ee")
var white := G.material("f6f8fa")
var black := G.material("101b26")
var accent := G.material("294fa1")
var weapon := preload("res://rendering/weapon_view.gd").new()
var parts := []
var spheres := {}
var jacket: Node3D
var mask: Node3D
var bib: Node3D
var trim: Node3D
var piping: Node3D
var hips: Node3D

func _init(first_person := false) -> void:
	add_child(weapon)
	jacket = G.put(self,load("res://assets/jacket.obj"),cloth)
	mask = G.put(self,load("res://assets/visor.obj"),ShaderMaterial.new())
	mask.material_override.shader = preload("res://rendering/mesh.gdshader")
	bib = G.put(self,load("res://assets/bib.obj"),white)
	trim = G.oval(self,Vector3(0.278,0.358,0.258),black)
	piping = G.rod(self,0.19,0.19,accent)
	for item in [mask,bib,trim]: item.visible = not first_person
	for row in [["shoulder","elbow",0.079,0.061],["elbow","hand",0.062,0.043],["free","off_elbow",0.079,0.059],["off_elbow","off",0.061,0.041]]:
		var arm := "sleeve" if row[0] in ["shoulder","free"] else "forearm"
		parts.append([G.put(self,load("res://assets/"+arm+".obj"),cloth),row[0],row[1]])
	for s in ["f","b"]:
		parts.append([G.put(self,load("res://assets/breeches.obj"),white),s+"hip",s+"knee"])
		parts.append([G.put(self,load("res://assets/sock.obj"),cloth),s+"knee",s+"ankle"])
		parts.append([G.rod(self,0.058,0.047,white),s+"ankle",s+"toe"])
		parts.append([G.rod(self,0.056,0.049,black),s+"ankle",s+"toe",true])
	for key in ["shoulder","free","elbow","off_elbow","off","fknee","bknee","ftoe","btoe","fankle","bankle"]:
		var d := 0.16 if key in ["shoulder","free"] else (0.135 if key.contains("knee") else 0.112)
		spheres[key] = G.oval(self,Vector3.ONE*d,white if key!="off" else G.material("af8466"))
	if first_person:
		spheres.shoulder.visible = false
		spheres.free.visible = false
		jacket.visible = false
	hips = G.oval(self,Vector3(0.429,0.27,0.31),white)

func update(body: Body) -> void:
	var j := body.joints
	weapon.update(body.w,j.elbow)
	for part in parts:
		var shift := Vector3.DOWN*0.013 if part.size()>3 else Vector3.ZERO
		G.align_part(part[0],j[part[1]]+shift,j[part[2]]+shift)
	for key in spheres: spheres[key].position = j[key]
	var basis_body := Basis(Vector3.UP,(PI if body.side>0 else 0.0)+body.hand*0.43)
	jacket.transform = Transform3D(Basis(Quaternion(Vector3.UP,(j.chest-j.hip).normalized()))*basis_body,j.hip)
	G.align_part(piping,j.hip+Vector3.UP*0.025,j.hip+Vector3.UP*0.043)
	piping.scale.z *= 0.82
	piping.rotation.y = body.hand*0.43
	mask.transform = Transform3D(Basis(Vector3.UP,PI if body.side>0 else 0.0),j.head)
	bib.transform = mask.transform
	trim.position = j.head-body.forward*0.04
	hips.position = j.hip-Vector3.UP*0.042
	hips.rotation.y = body.hand*0.78
