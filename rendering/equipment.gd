extends RefCounted
## Local +Z runs from the point toward the wrist. All profile dimensions in m.
const G = preload("res://rendering/geometry.gd")

# Revolve the shell from the blade socket, around the rolled edge and back
# through the concave inside. Shared rings keep highlights smooth at the lip.
static func bell() -> ArrayMesh:
	var profile := PackedVector2Array()
	for i in 25:
		var a := i*PI/48
		profile.append(Vector2(0.0655*sin(a),0.044*(1-cos(a))))
	for i in range(1,13):
		var a := -PI/2+i*PI/8
		profile.append(Vector2(0.0655+0.0015*cos(a),0.0455+0.0015*sin(a)))
	for i in range(23,-1,-1):
		var a := i*PI/48
		profile.append(Vector2(0.064*sin(a),0.0455-0.044*cos(a)))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SIDES := 96
	for i in profile.size():
		var p := profile[i]
		var slope := (profile[mini(i+1,profile.size()-1)]-profile[maxi(0,i-1)]).normalized()
		for j in SIDES:
			var radial := Vector3(cos(j*TAU/SIDES),sin(j*TAU/SIDES),0)
			vertices.append(radial*p.x+Vector3.BACK*p.y)
			normals.append(radial*slope.y-Vector3.BACK*slope.x)
			if i==0: continue
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			indices.append_array(PackedInt32Array([a-SIDES,a,b,b,b-SIDES,a-SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# Padded leather with contrasting panels, a dotted grip and curled fingers.
# Model once in grip space so that wrist rotation carries the whole hand.
static func glove(parent: Node3D) -> Node3D:
	var hand := Node3D.new()
	parent.add_child(hand)
	var rubber := grip_material(0)
	var back := grip_material(1)
	var thumb := grip_material(2)
	var fingers := grip_material(3)
	pad(hand,Vector3(0.005,0,0.036),Vector3(0.096,0.111,0.126),back)
	for i in 4:
		var y := 0.03-i*0.021
		var z := -0.008+i*0.007
		var width := 0.024 if i<3 else 0.022
		pad(hand,Vector3(0.014,y,z),Vector3(0.067,width,0.05),fingers)
		pad(hand,Vector3(-0.018,y,z+0.008),Vector3(0.033,width,0.052),rubber,-0.55)
	pad(hand,Vector3(-0.023,0.037,0.02),Vector3(0.045,0.045,0.115),thumb,-0.26)
	return hand

static func grip_material(panel: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://rendering/grip.gdshader")
	m.set_shader_parameter("panel",panel)
	return m

static func pad(parent: Node3D,p: Vector3,size: Vector3,mat: Material,yaw := 0.0) -> void:
	var piece := G.oval(parent,size,mat)
	piece.position = p
	piece.rotation.y = yaw
