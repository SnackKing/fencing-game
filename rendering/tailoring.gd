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
static func loft(rows: Array,unit := 1.0,wrinkle := 0.0,sculpt := Callable(),hole := -1,rim := PackedVector3Array()) -> ArrayMesh:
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
			# Two open armholes, each with a 40-vertex perimeter.
			if hole>=0 and k>hole and k<=hole+10 and (j+5)%20<10: continue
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
	if not rim.is_empty():
		var xy := PackedVector2Array()
		var z := PackedVector2Array()
		var neck_normals := PackedColorArray()
		for i in vertices.size():
			var edge := rim[i%SIDES]
			xy.append(Vector2(edge.x,edge.y))
			z.append(Vector2(edge.z,0.))
			var n := rim[SIDES+i%SIDES]*.5+Vector3.ONE*.5
			neck_normals.append(Color(n.x,n.y,n.z))
		arrays[Mesh.ARRAY_COLOR] = neck_normals
		arrays[Mesh.ARRAY_TEX_UV] = xy
		arrays[Mesh.ARRAY_TEX_UV2] = z
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func limb(pattern: Array,unit: float,wrinkle: float,rim := PackedVector3Array()) -> ArrayMesh:
	# Round the corners of the garment profile before computing normals.
	# This runs once at mesh creation, never during an exchange.
	var rows := [pattern.front()]
	for i in range(1,pattern.size()):
		for t in [.25,.75]:
			var row := []
			for axis in 3: row.append(lerpf(pattern[i-1][axis],pattern[i][axis],t))
			rows.append(row)
	rows.append(pattern.back())
	return loft(rows,unit,wrinkle,Callable(),-1,rim)

static func sleeve(rim: PackedVector3Array) -> ArrayMesh:
	return limb([
		[-.25,.060,.060],[-.229,.060,.060],[-.175,.060,.060],[-.092,.060,.060],
		[.025,.059,.058],[.15,.058,.057],[.26,.057,.056],[.37,.056,.056],
		[.49,.055,.056],[.58,.055,.055],[.65,.054,.054],[.69,.058,.056],
		[.72,.055,.053],[.78,.054,.053],[.81,.057,.056],[.85,.053,.052],
		[.91,.053,.052],[.97,.052,.052],[1,.053,.054],[1.05,.052,.053],
		[1.11,.054,.053],[1.16,.052,.051],[1.2,.055,.054],[1.24,.052,.051],
		[1.32,.051,.050],[1.45,.048,.047],[1.68,.042,.041],[1.86,.038,.037],
		[1.9,.041,.039],[1.95,.039,.037],[1.96,.002,.002]],.35,.014,rim)

static func leg() -> ArrayMesh:
	return limb([
		[-.24,.086,.088],[-.19,.086,.092],[-.10,.087,.093],[.02,.088,.093],
		[.12,.087,.091],[.26,.083,.088],[.4,.078,.083],[.54,.073,.078],
		[.65,.069,.073],[.74,.065,.069],[.78,.063,.066],[.81,.064,.067],
		[.86,.062,.066],[.91,.061,.066],[.97,.061,.066],[1,.061,.065],
		[1.07,.060,.063],[1.13,.059,.061],[1.16,.061,.063],[1.18,.057,.059],
		[1.21,.059,.061],[1.24,.058,.060],[1.245,.050,.052],[1.32,.052,.055],
		[1.42,.052,.056],[1.53,.047,.051],[1.65,.041,.045],[1.79,.035,.039],
		[1.9,.033,.036],[2.04,.034,.038],[2.06,.003,.003]],.47,.009)

static func fit(item: MeshInstance3D,a: Vector3,b: Vector3,c: Vector3,join: Vector3) -> void:
	item.position = b
	var mat := item.material_override as ShaderMaterial
	mat.set_shader_parameter("join",join-a)
	mat.set_shader_parameter("upper",b-a)
	mat.set_shader_parameter("lower",c-b)

# Fabric, reinforcements, binding, tread and laces. Each silhouette has
# two colourways with the same ankle and toe attachment points.
const PALETTES := [
	["d6dcde","d6dcde","d6dcde","192739","a9b6c2"],
	["f9f7f0","213858","f35e42","243351","eceff6"],
	["78ccf8","17489b","f4fafa","152645","193e87"],
	["ebeef0","ece7d8","188372","ad773a","146356"],
	["263045","141a2c","e4fa47","111824","c5e548"],
	["333641","111522","b68e43","16182b","eece8b"],
	["f5f9fa","b0d4ea","2382e3","7791aa","f1faff"],
	["e94329","86233a","fff6df","232533","ffddd4"],
	["d7ffed","167d7f","0a404c","102f3a","eafff7"]
]

static func shoe(parent: Node3D,style := 0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	# Local +Z points towards the toe. Sections run from the heel to toe.
	var model := 0 if not style else (style-1)%4+1
	var colors: Array = PALETTES[style]
	var sculpt := func(p: Vector3,_angle: float) -> Vector3:
		var mid := smoothstep(-.02,.073,p.y)*(1.-smoothstep(.11,.192,p.y))
		var heel := 1.-smoothstep(-.05,.038,p.y)
		if model==1: p.z *= 1.-.09*mid
		if model==2: p.x *= 1.-.095*mid
		if model==3: p.z *= 1.+.10*heel
		if model==4: p.x *= 1.+.065*mid
		return p
	var shell := loft([
		[-.064,.004,.004,-.071],[-.057,.036,.051,-.072],[-.035,.046,.061,-.079],
		[.003,.047,.055,-.076],[.038,.047,.05,-.069],[.08,.05,.038,-.057],
		[.116,.055,.03,-.047],[.145,.056,.027,-.043],[.18,.049,.024,-.043],
		[.203,.032,.02,-.044],[.215,.001,.001,-.044]],1.,0.,sculpt)
	var sole := loft([
		[-.073,.002,.002,-.029],[-.062,.038,.017,-.022],[-.04,.049,.019,-.02],
		[0,.05,.017,-.018],[.064,.05,.012,-.018],[.123,.058,.013,-.014],
		[.16,.058,.012,-.014],[.189,.049,.012,-.018],[.21,.033,.011,-.029],
		[.219,.001,.001,-.039]])
	var ink := G.material(colors[3])
	var mat: Material = G.material(colors[0])
	if model:
		var mesh_upper := ShaderMaterial.new()
		mesh_upper.shader = preload("res://rendering/footwear.gdshader")
		mesh_upper.set_shader_parameter("model",model)
		for slot in 3:
			mesh_upper.set_shader_parameter(["fabric","overlay","accent"][slot],Color(colors[slot]))
		mat = mesh_upper
		# A separate midsole layer rolls up at the heel and under the toe.
		var cushion := G.put(root,sole,G.material("eeeef0" if model!=4 else colors[2]))
		cushion.rotation.x = PI/2
		cushion.position.y = .011 if model!=3 else .015
		cushion.scale = Vector3(.986,.964,.78)
		if model==3 or model==4:
			var heel := G.oval(root,Vector3(.089,.055,.054),G.material(colors[2]))
			heel.position = Vector3(0,.060,-.041)
		if model==2 or model==4:
			for sign in [-1.,1.]:
				var bar := G.oval(root,Vector3(.012,.025,.094),G.material(colors[2]))
				bar.position = Vector3(sign*.044,.038,.049)
				bar.rotation.x = -.16
	var upper := G.put(root,shell,mat)
	var tread := G.put(root,sole,ink)
	for part in [upper,tread]: part.rotation.x = PI/2
	var lace := G.material(colors[4])
	for i in 5:
		var lateral := .011-i*.004 if model==2 else 0.
		var p := Vector3(lateral,.119-i*.008,.036+i*.015)
		if model==1: p.y -= .007*smoothstep(.02,.08,p.z)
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
