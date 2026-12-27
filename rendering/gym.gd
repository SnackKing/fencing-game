extends Node3D
## Static club interior. All dimensions are metres. Floor markings and kit
## have no collision shapes and never change the simulation's boundaries.
const G = preload("res://rendering/geometry.gd")
var plaster := ShaderMaterial.new()
var pad := G.material("697b82")
var roof := G.material("353b40")
var frame := G.material("222c32",.36)
var steel := G.material("aab3b8",.64)
var rubber := G.material("1a2127")
var ash := G.material("bf8e5e")
var trim := G.material("926341")
var panel := G.material("354c5a")
var linen := G.material("e7e8dd")
var glass := G.material("9eb7c5",.1,.29)
var lamp := G.material("fff5df",0,2.1)
var brick := G.material("a74943")
var green := G.material("27866d",0,.28)

# Batch fixed architecture by material rather than issuing one draw per
# board, tape seam or window frame. Geometry is shared across lessons.
var boxes := {}
var bars := {}
var domes := {}

func box(p: Vector3,size: Vector3,m: Material) -> void:
	if not boxes.has(m): boxes[m] = []
	boxes[m].append(Transform3D(Basis.from_scale(size),p))

func rod(a: Vector3,b: Vector3,r: float,m: Material) -> void:
	if not bars.has(m): bars[m] = []
	var rotation := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	bars[m].append(Transform3D(rotation*Basis.from_scale(Vector3(r,a.distance_to(b),r)),(a+b)*.5))

func dome(at: Vector3,size: Vector3,m: Material) -> void:
	if not domes.has(m): domes[m] = []
	domes[m].append(Transform3D(Basis.from_scale(size),at))

func batch(groups: Dictionary,mesh: Mesh) -> void:
	for material in groups:
		var pile := MultiMesh.new()
		pile.transform_format = MultiMesh.TRANSFORM_3D
		pile.mesh = mesh
		pile.instance_count = groups[material].size()
		for i in pile.instance_count: pile.set_instance_transform(i,groups[material][i])
		var item := MultiMeshInstance3D.new()
		item.multimesh = pile
		item.material_override = material
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
	groups.clear()

func lettering(value: String,at: Vector3,height: float,m: Color) -> void:
	var label := Label3D.new()
	label.text = value
	label.font_size = 96
	label.pixel_size = height/76.
	label.position = at
	label.modulate = m
	label.outline_size = 0
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(label)

func _init() -> void:
	plaster.shader = preload("res://rendering/gym_wall.gdshader")
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://rendering/gym_floor.gdshader")
	box(Vector3(0,-.055,0),Vector3(20,.11,22),floor_mat)
	box(Vector3(0,5.14,0),Vector3(20.3,.2,22.4),roof)
	for side in [-1.,1.]:
		box(Vector3(0,2.55,side*11.07),Vector3(20.2,5.1,.14),plaster)
		box(Vector3(0,.63,side*10.96),Vector3(20,1.26,.08),plaster)
		box(Vector3(0,.085,side*10.88),Vector3(20,.17,.1),frame)
		box(Vector3(0,1.27,side*10.9),Vector3(20,.055,.1),trim)
		box(Vector3(side*10.07,2.55,0),Vector3(.14,5.1,22),plaster)
		box(Vector3(side*9.93,.64,0),Vector3(.15,1.28,22),panel)
		# Skylights, exposed ductwork and the suspension rails.
		rod(Vector3(side*5.1,4.37,-10.95),Vector3(side*5.1,4.37,10.95),.215,steel)
		for i in range(-5,6):
			var z := i*2.
			box(Vector3(side*9.97,3.18,z),Vector3(.09,2.42,1.94),frame)
			box(Vector3(side*9.91,3.18,z),Vector3(.04,2.28,1.84),glass)
			box(Vector3(side*9.88,3.32,z),Vector3(.055,.052,1.92),frame)
			rod(Vector3(side*5.1,4.37,z-.023),Vector3(side*5.1,4.37,z+.023),.224,frame)
	for i in range(-3,4):
		var z := 3.2*i
		box(Vector3(0,4.83,z),Vector3(20,.38,.155),frame)
		box(Vector3(0,4.625,z),Vector3(20,.045,.27),frame)
		for side in [-1.,1.]:
			box(Vector3(side*9.78,2.34,z),Vector3(.23,4.68,.24),frame)
		for x in [-6.4,-3.2,0.,3.2,6.4]:
			box(Vector3(x,4.21,z),Vector3(.205,.09,2.42),frame)
			box(Vector3(x,4.155,z),Vector3(.172,.025,2.32),lamp)
			for dz in [-.95,.95]: rod(Vector3(x,4.25,z+dz),Vector3(x,5.,z+dz),.009,steel)
	for x in [-9.6,-6.4,-3.2,0.,3.2,6.4,9.6]:
		box(Vector3(x,2.85,-10.94),Vector3(.06,3.1,.06),pad)
		box(Vector3(x,3.92,-10.87),Vector3(3.13,1.03,.13),frame)
		box(Vector3(x,3.92,-10.79),Vector3(3.0,.91,.045),glass)
		for dx in [-.75,0.,.75]: box(Vector3(x+dx,3.92,-10.75),Vector3(.048,.97,.05),frame)
		box(Vector3(x,3.99,-10.74),Vector3(3.04,.045,.04),frame)
	for i in range(-2,3):
		var x := i*3.2
		box(Vector3(x,3.01,-10.82),Vector3(.71,.53,.10),panel)
		lettering("%02d"%(i+3),Vector3(x,3.025,-10.75),.315,Color("f5f3dd"))
	for x in [-7.7,-4.75,4.75,7.7]:
		bench(x,-9.92)
	for x in [-4.75,4.75]: rack(x)
	door(-2.4)
	clock_face(2.3)
	flag(-7.78)
	for x in [-1.,1.]:
		box(Vector3(x*.81,1.0,-10.78),Vector3(1.5,2.,.27),panel)
		box(Vector3(x*.81,1.0,-10.634),Vector3(1.43,1.95,.023),pad)
	# Club storage cubbies and stacked kit bags beside the strips.
	for side in [-1.,1.]:
		box(Vector3(side*8.65,.86,-8.47),Vector3(2.2,1.72,.55),trim)
		for row in 3:
			for col in 4:
				var x: float = side*(7.85+col*.53)
				var h := .32+row*.54
				box(Vector3(x,h,-8.174),Vector3(.485,.49,.03),roof)
				if (row+col)%3!=0: mask(Vector3(x,h-.05,-8.08))
		for i in 3:
			var x: float = side*(3.93+i*.74)
			bag(Vector3(x,.16,-9.35),[frame,brick,panel][i])
	# Pale slats under the clock.
	for j in 9: box(Vector3(1.44+.218*j,1.03,-10.78),Vector3(.20,2.06,.19),ash)
	lettering("SALLE   D’ARMES",Vector3(0,2.40,-10.73),.25,Color("233545"))
	var pole := CylinderMesh.new()
	pole.top_radius = 1.
	pole.bottom_radius = 1.
	pole.height = 1.
	pole.radial_segments = 16
	var rounded := SphereMesh.new()
	rounded.radial_segments = 20
	rounded.rings = 12
	batch(boxes,BoxMesh.new())
	batch(bars,pole)
	batch(domes,rounded)

func bench(x: float,z: float) -> void:
	for dz in [-.15,0.,.15]:
		box(Vector3(x,.46,z+dz),Vector3(2.52,.065,.132),ash)
	for dx in [-1.,1.]:
		box(Vector3(x+dx,.235,z),Vector3(.064,.44,.37),frame)
		box(Vector3(x+dx,.037,z),Vector3(.145,.074,.47),rubber)
	box(Vector3(x,.27,z),Vector3(2.,.07,.06),frame)

func mask(p: Vector3) -> void:
	for layer in [[.0,.297,linen],[.042,.268,rubber],[.064,.236,frame]]:
		dome(p+Vector3.BACK*float(layer[0]),Vector3(layer[1],layer[1]*1.16,.22),layer[2])
	box(p+Vector3(0,-.148,.003),Vector3(.20,.105,.1),linen)

func rack(x: float) -> void:
	box(Vector3(x,1.49,-10.83),Vector3(2.48,1.80,.13),panel)
	for y in [.78,1.55,1.88]:
		box(Vector3(x,y,-10.68),Vector3(2.51,.05,.28),ash)
	for i in 5:
		if i!=(1 if x<0 else 3): mask(Vector3(x+(i-2)*.47,2.13,-10.62))
	for i in 10:
		var base := Vector3(x+(i-4.5)*.224,1.65,-10.57)
		rod(base,base+Vector3.DOWN*.9,.009,steel)
		rod(base,base+Vector3.DOWN*.045,.078,steel)
		rod(base,base+Vector3(.038,.148,0),.021,rubber if i%3 else brick)

func bag(p: Vector3,m: Material) -> void:
	box(p,Vector3(.65,.26,.32),m)
	for x in [-.27,.27]:
		dome(p+Vector3(x,0,0),Vector3(.27,.31,.34),m)
	for x in [-.135,.135]: box(p+Vector3(x,0,0),Vector3(.035,.283,.345),rubber)
	rod(p+Vector3(-.135,.136,0),p+Vector3(0,.22,0),.019,rubber)
	rod(p+Vector3(.135,.136,0),p+Vector3(0,.22,0),.019,rubber)

func door(x: float) -> void:
	box(Vector3(x,1.14,-10.82),Vector3(1.32,2.28,.22),frame)
	box(Vector3(x,1.11,-10.69),Vector3(1.16,2.22,.07),ash)
	box(Vector3(x,1.56,-10.63),Vector3(.78,.84,.07),frame)
	box(Vector3(x,1.56,-10.58),Vector3(.69,.74,.04),glass)
	box(Vector3(x+.41,1.03,-10.59),Vector3(.22,.05,.13),steel)
	box(Vector3(x,2.52,-10.84),Vector3(.55,.20,.105),green)
	lettering("EXIT",Vector3(x,2.52,-10.77),.123,Color.WHITE)

func clock_face(x: float) -> void:
	var p := Vector3(x,2.55,-10.8)
	rod(p,p+Vector3.BACK*.09,.359,frame)
	rod(p,p+Vector3.BACK*.105,.314,linen)
	for i in 12:
		var v := Vector3.UP.rotated(Vector3.BACK,i*TAU/12)
		rod(p+.24*v+Vector3.BACK*.12,p+.29*v+Vector3.BACK*.12,.012,frame)
	for v in [Vector3(-.141,.097,0),Vector3(.228,.123,0)]: rod(p+Vector3.BACK*.13,p+Vector3.BACK*.13+v,.018,frame)

func flag(x: float) -> void:
	var p := Vector3(x,2.22,-10.84)
	box(p,Vector3(2.14,1.17,.025),linen)
	for i in range(-6,7,2): box(p+Vector3(0,i*.09,.025),Vector3(2.14,.09,.025),brick)
	box(p+Vector3(-.641,.27,.05),Vector3(.858,.63,.025),panel)
	for i in 9:
		for j in (6 if i%2==0 else 5):
			box(p+Vector3(-.99+.141*j+.07*(i%2),.542-.067*i,.073),Vector3(.032,.032,.01),linen)
