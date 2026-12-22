extends RefCounted
## Local +Z runs from the point toward the wrist. All profile dimensions in m.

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
