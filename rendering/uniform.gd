extends RefCounted
const Cut = preload("res://rendering/tailoring.gd")
const G = preload("res://rendering/geometry.gd")

# Heights measured from the hip centre. The placket closes on the free
# arm side. A longer front panel wraps between the raised thighs.
static func jacket(rims: Array) -> ArrayMesh:
	var pattern := [
		[.024,.155,.118,-.003],[.028,.163,.127,-.004],[.036,.165,.129,-.004],
		[.052,.164,.129,-.005],[.078,.160,.127,-.006],[.108,.155,.125,-.007],
		[.138,.153,.123,-.008],[.172,.152,.123,-.009],[.220,.153,.124,-.009],
		[.265,.156,.126,-.007],[.316,.160,.130,.0],[.354,.163,.133,.002],
		[.388,.165,.135,.003],[.432,.168,.132,.002],[.466,.169,.125,.0],
		[.492,.168,.116,-.002],[.520,.166,.107,-.005],[.544,.159,.096,-.009],
		[.564,.145,.085,-.013],[.578,.124,.075,-.016],[.590,.096,.065,-.018],
		[.602,.064,.056,-.020],[.628,.060,.054,-.019],[.650,.058,.053,-.018],
		[.656,.051,.046,-.018]]
	var rows := []
	var hole := -1
	for k in range(1,pattern.size()):
		var a: Array = pattern[k-1]
		var b: Array = pattern[k]
		var steps := ceili((b[0]-a[0])/.007)
		# Ten spans along the inside of each armhole.
		if a[0]==.388: hole = rows.size()
		if a[0]>=.388 and a[0]<.590:
			steps = 2 if a[0] in [.388,.432] else 1
		for i in steps:
			var row := []
			for axis in 4: row.append(lerpf(a[axis],b[axis],float(i)/steps))
			rows.append(row)
	rows.append(pattern[-1])
	var mesh := Cut.loft(rows,1.,.006,tailor,hole)
	var arrays := mesh.surface_get_arrays(0)
	# Walk the same edges that bound each missing patch. Sleeve vertices
	# carry these exact positions through every arm rotation.
	for side in [0,20]:
		var rim := PackedVector3Array()
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
			for i in Cut.SIDES:
				var x := clampi(i-20,-5,5) if i>=5 and i<35 else (-i if i<5 else 40-i)
				var y := clampi(absi(i-20)-5,0,10)
				rim.append(arrays[channel][(hole+y)*Cut.SIDES+(side+x+Cut.SIDES)%Cut.SIDES])
		rims.append(rim)
	return mesh

static func tailor(p: Vector3,a: float) -> Vector3:
	var u := p.y
	var front := maxf(0.,sin(a))
	var back := maxf(0.,-sin(a))
	var side := absf(cos(a))
	var hem := 1.-smoothstep(.028,.220,u)
	# Monotonic straight-sided hip hem (dy/du >= 1 everywhere, zero hip flare)
	# with a tailored FIE front V-apron and smooth rounded croissard attachment tab.
	var side_smooth := sqrt(side*side+.032)
	var v_front := pow(front,1.35)*pow(maxf(0.,1.-.82*side_smooth)/.98,1.12)
	p.y -= hem*(.128*v_front+.014*back*back)
	p.x *= 1.-.18*hem*pow(front,3.5)
	p.z += .008*hem*v_front
	# Tension lines spread from the zip and the hollow below the rib cage.
	# Varying the ridge height breaks the lathed silhouette at the waist.
	var line := u-.052*sin(2.*a+.4)-.012*sin(5.*a)
	var pleat := exp(-pow((line-.17)/.113,2))
	var ripples := sin(line*125.+.82*sin(12.*u+a))+sin(line*213.+4.*a)*.48
	var underarm := exp(-pow((u-.41)/.076,2))*side*side
	var grain := pleat*ripples*.00175+underarm*.0026*sin(u*123.-4.*a)
	p += Vector3(cos(a),0,sin(a))*grain
	# Round the lower corners of the sleeve opening under the armpit.
	p.y += .026*exp(-pow((u-.388)/.064,2)-pow((side-.70)/.22,2))
	p.y -= smoothstep(.47,.585,u)*side*side*.014
	# Anatomical suprasternal notch & clavicle hollow below the throat, with a
	# higher stand-up nape collar behind the rear edge of the mask.
	var collar := smoothstep(.592,.618,u)
	var notch := smoothstep(.44,.575,u)*(1.-collar)*front*front
	p.z -= .024*notch
	p.y -= .018*notch
	p.y += collar*(.004*back-.012*front)
	return p

static func belt(parent: Node3D) -> Node3D:
	# Rear-hip body-cord clip, socket and loop emerging beneath the rear jacket hem.
	var pack := Node3D.new()
	parent.add_child(pack)
	var metal := G.material("59616b",.68)
	var webbing := G.material("b7babe")
	var clip := G.material("31373f",.23)
	var strap := G.box(pack,Vector3(.134,.008,-.052),Vector3(.014,.040,.032),webbing)
	strap.rotation.x = -.14
	strap.rotation.y = .32
	var bracket := G.box(pack,Vector3(.148,-.004,-.058),Vector3(.010,.018,.040),metal)
	bracket.rotation.y = .32
	var plug := G.rod(pack,.0080,.0100,clip,12)
	G.align_part(plug,Vector3(.148,-.010,-.054),Vector3(.164,-.044,-.064))
	var last := Vector3(.164,-.044,-.064)
	for i in range(1,13):
		var t := float(i)/12.
		var pt := Vector3(.164+.026*sin(t*PI)-.050*t*t,-.044-.100*sin(t*PI)+.054*t,-.064-.084*t)
		G.align_part(G.rod(pack,.0026,.0026,webbing,6),last,pt)
		last = pt
	return pack

# Croissard (between-the-legs jacket retention strap) curving from the underside
# of the front V-apron tip cleanly beneath the breeches saddle to the rear hem.
static func croissard(parent: Node3D) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	var strap_mat := G.material("cfd5dc",.0)
	strap_mat.roughness = .86
	var buckle_mat := G.material("242932",.18)
	buckle_mat.roughness = .42
	var pts := PackedVector3Array([
		Vector3(0.,-.088,.118),
		Vector3(0.,-.105,.092),
		Vector3(0.,-.120,.058),
		Vector3(0.,-.129,.024),
		Vector3(0.,-.130,0.),
		Vector3(0.,-.129,-.024),
		Vector3(0.,-.120,-.058),
		Vector3(0.,-.088,-.098),
		Vector3(0.,-.046,-.118),
		Vector3(0.,.004,-.118),
		Vector3(0.,.028,-.113)
	])
	# Subdivide with Catmull-Rom for a smooth continuous webbing loop.
	var smooth := PackedVector3Array()
	var n := pts.size()
	for i in n-1:
		var p0 := pts[maxi(0,i-1)]
		var p1 := pts[i]
		var p2 := pts[i+1]
		var p3 := pts[mini(n-1,i+2)]
		var steps := 4
		for s in steps:
			var t := float(s)/steps
			var t2 := t*t
			var t3 := t2*t
			smooth.append(.5*((2.*p1)+(-p0+p2)*t+(2.*p0-5.*p1+4.*p2-p3)*t2+(-p0+3.*p1-3.*p2+p3)*t3))
	smooth.append(pts[n-1])

	const HALF_W := .0135
	const HALF_T := .0019
	const PROF := 8
	var m_pts := smooth.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in m_pts:
		var prev_p := smooth[maxi(0,i-1)]
		var next_p := smooth[mini(m_pts-1,i+1)]
		var tang := (next_p-prev_p).normalized()
		var out_n := Vector3.RIGHT.cross(tang).normalized()
		for k in PROF:
			var th := TAU*float(k)/PROF
			var lx := cos(th)*HALF_W
			var ly := sin(th)*HALF_T
			var pos := smooth[i]+Vector3.RIGHT*lx+out_n*ly
			var nrm := (Vector3.RIGHT*(cos(th)/HALF_W)+out_n*(sin(th)/HALF_T)).normalized()
			vertices.append(pos)
			normals.append(nrm)
			if i>0:
				var cur := i*PROF+k
				var nxt_k := i*PROF+(k+1)%PROF
				var prv := (i-1)*PROF+k
				var prv_k := (i-1)*PROF+(k+1)%PROF
				indices.append_array(PackedInt32Array([prv,cur,prv_k,prv_k,cur,nxt_k]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var strap_inst := G.put(holder,mesh,strap_mat)
	strap_inst.name = "Webbing"
	var buckle := G.box(holder,Vector3(0.,-.042,-.119),Vector3(.032,.018,.008),buckle_mat)
	buckle.rotation.x = .34
	return holder
