extends RefCounted
static func material(color: String, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.metallic = metal
	m.roughness = 0.72-0.43*metal
	m.emission_enabled = glow>0
	m.emission = Color(color)
	m.emission_energy_multiplier = glow
	return m

static func put(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.position = pos
	parent.add_child(item)
	return item

static func box(parent: Node, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return put(parent,m,mat,pos)

static func oval(parent: Node, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 40
	mesh.rings = 22
	var node := put(parent,mesh,mat)
	node.scale = size
	return node

static func rod(parent: Node, a: float, b: float, mat: Material, sides := 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = a
	mesh.top_radius = b
	mesh.height = 1
	mesh.radial_segments = sides
	return put(parent,mesh,mat)

static func align_part(item: Node3D, a: Vector3,b: Vector3) -> void:
	var delta := b-a
	item.position = (a+b)*0.5
	item.basis = Basis(Quaternion(Vector3.UP,delta.normalized()))*Basis.from_scale(Vector3(1,maxf(0.0001,delta.length()),1))
