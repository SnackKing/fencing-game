extends RefCounted
## Elliptical sections. A garment is built once, then bent by the vertex shader.
const G = preload("res://rendering/geometry.gd")
const SIDES := 40
const TORSO := 0
const ARM := 1
const LEG := 2
const BIB := 3

static func textile(kind: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://rendering/textile.gdshader")
	m.set_shader_parameter("kind",kind)
	m.set_shader_parameter("cloth",preload("res://assets/fabric.png"))
	return m

# Each row holds height, transverse and sagittal radii, and forward offset.
# For limbs, 0, 1 and 2 are the proximal joint, hinge and distal joint.
static func loft(rows: Array,unit := 1.0,wrinkle := 0.0,sculpt := Callable()) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in rows.size():
		var row: Array = rows[k]
		var y: float = row[0]
		for j in SIDES:
			var a := TAU*j/SIDES
			var dr := wrinkle*(sin(5*a+7*y)+0.65*sin(9*a-13*y)+0.5*sin(a*3+31*y))
			var offset: float = row[3] if row.size()>3 else 0.0
			var point := Vector3(row[1]*cos(a)*(1+dr),y,offset+row[2]*sin(a)*(1+dr))
			vertices.append(sculpt.call(point,a) if sculpt.is_valid() else point)
			if k==0: continue
			var i := k*SIDES+j
			var n := k*SIDES+(j+1)%SIDES
			indices.append_array(PackedInt32Array([i-SIDES,n-SIDES,i,i,n-SIDES,n]))
	for k in rows.size():
		for j in SIDES:
			var around := vertices[k*SIDES+(j+1)%SIDES]-vertices[k*SIDES+(j+SIDES-1)%SIDES]
			var along := vertices[mini(k+1,rows.size()-1)*SIDES+j]-vertices[maxi(0,k-1)*SIDES+j]
			along.y *= unit
			normals.append(along.cross(around).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func sleeve() -> ArrayMesh:
	return loft([
		[-.215,.001,.001],[-.196,.033,.032],[-.14,.069,.064],[-.055,.077,.074],
		[.05,.08,.078],[.16,.078,.077],[.29,.074,.073],[.37,.072,.074],
		[.49,.071,.073],[.58,.070,.071],[.65,.07,.069],[.69,.075,.072],
		[.72,.07,.067],[.78,.068,.067],[.81,.072,.071],[.85,.066,.065],
		[.91,.068,.066],[.97,.065,.065],[1,.066,.066],[1.05,.065,.065],
		[1.11,.067,.066],[1.16,.064,.063],[1.2,.068,.067],[1.24,.064,.063],
		[1.32,.062,.061],[1.45,.057,.055],[1.68,.047,.045],[1.86,.041,.04],
		[1.9,.044,.042],[1.95,.042,.04],[1.96,.002,.002]],.35,.018)

static func leg() -> ArrayMesh:
	return loft([
		[-.18,.003,.003],[-.13,.078,.078],[-.07,.101,.099],[.02,.108,.112],
		[.12,.108,.114],[.26,.105,.109],[.4,.098,.105],[.54,.091,.098],
		[.65,.084,.087],[.74,.081,.082],[.78,.077,.078],[.81,.079,.08],
		[.86,.074,.078],[.91,.074,.079],[.97,.075,.079],[1,.075,.078],
		[1.07,.073,.074],[1.13,.071,.07],[1.16,.074,.073],[1.18,.068,.068],
		[1.21,.071,.07],[1.24,.07,.07],[1.245,.063,.064],[1.32,.065,.067],
		[1.42,.064,.067],[1.53,.058,.062],[1.65,.049,.052],[1.79,.04,.045],
		[1.9,.037,.04],[2.04,.039,.042],[2.06,.003,.003]],.47,.011)

static func fit(item: MeshInstance3D,a: Vector3,b: Vector3,c: Vector3,join: Vector3) -> void:
	item.position = b
	var mat := item.material_override as ShaderMaterial
	mat.set_shader_parameter("join",join-a)
	mat.set_shader_parameter("upper",b-a)
	mat.set_shader_parameter("lower",c-b)

static func shoe(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	# Local +Z points towards the toe. Sections run from the heel to toe.
	var shell := loft([
		[-.064,.004,.004,-.071],[-.057,.036,.051,-.072],[-.035,.046,.061,-.079],
		[.003,.047,.055,-.076],[.038,.047,.05,-.069],[.08,.05,.038,-.057],
		[.116,.055,.03,-.047],[.145,.056,.027,-.043],[.18,.049,.024,-.043],
		[.203,.032,.02,-.044],[.215,.001,.001,-.044]])
	var sole := loft([
		[-.073,.002,.002,-.029],[-.062,.038,.017,-.022],[-.04,.049,.019,-.02],
		[0,.05,.017,-.018],[.064,.05,.012,-.018],[.123,.058,.013,-.014],
		[.16,.058,.012,-.014],[.189,.049,.012,-.018],[.21,.033,.011,-.029],
		[.219,.001,.001,-.039]])
	var ink := G.material("192739")
	var upper := G.put(root,shell,G.material("d6dcde"))
	var tread := G.put(root,sole,ink)
	for part in [upper,tread]: part.rotation.x = PI/2
	var lace := G.material("a9b6c2")
	for i in 5:
		var p := Vector3(0,.119-i*.008,.036+i*.015)
		for s in [-1,1]:
			var cord := G.rod(root,.0024,.0024,lace,8)
			G.align_part(cord,p+Vector3(-.024*s,0,0),p+Vector3(.024*s,-.005,.011))
	var shadow := ShaderMaterial.new()
	shadow.shader = preload("res://rendering/grounding.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(.33,.54)
	var footprint := G.put(root,plane,shadow,Vector3(0,.003,.064))
	footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	footprint.name = "Ground"
	return root

static func plant(root: Node3D,ankle: Vector3,toe: Vector3) -> void:
	var sole := toe-ankle
	var yaw := atan2(sole.x,sole.z)
	var pitch := atan2(sole.y,sole.slide(Vector3.UP).length())+atan2(.03,.145)
	root.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch)
	root.position = ankle-root.basis.y*.08
	var ground := root.get_node("Ground") as MeshInstance3D
	var shadow := root.position+root.basis.z*.064
	shadow.y = .003
	ground.transform = root.transform.affine_inverse()*Transform3D(Basis(Vector3.UP,yaw),shadow)
	ground.material_override.set_shader_parameter("weight",clampf(1.-root.position.y*8.,0,1))
