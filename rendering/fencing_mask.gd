extends Node3D
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
var bib_material := Cut.textile(Cut.BIB)
var grille := ShaderMaterial.new()
var head_cap: MeshInstance3D
var signal_color := Color.BLACK:
	set(value):
		if signal_color==value: return
		signal_color = value
		grille.set_shader_parameter("signal_color",value)

# Visual dimensions estimated from the supplied front and profile photos, in m.
# One set of stations joins the mesh, lower rail and padded apron on both sides.
const SECTION := 80
const HALF_RAIL := 28
const RAIL_DOWN := Vector3(0.,-.84932,-.52787)
const TRACK_DEPTH := .0075

# A full mask page creates twelve previews. Reuse the immutable geometry
# while each instance keeps its own cloth pose, flag and light materials.
static var visor: ArrayMesh
static var cheek_mesh: ArrayMesh
static var rail: ArrayMesh
static var apron: ArrayMesh

func _init() -> void:
	var trim := G.material("14171c",.18)
	trim.roughness = .34
	var channel_mat := G.material("101318",.28)
	channel_mat.roughness = .28
	var metal_bead := G.material("2c3138",.55)
	var rivet := G.material("93989c",.62)
	var disc_mat := G.material("161a20",.05)
	disc_mat.roughness = .76
	var strap_mat := G.material("1c2027",.0)
	strap_mat.roughness = .88
	var liner_mat := G.material("111419",.0)
	liner_mat.roughness = .92
	var skull_mat := G.material("0d1014",.0)
	skull_mat.roughness = .95

	grille.shader = preload("res://rendering/mesh.gdshader")
	grille.set_shader_parameter("flags",preload("res://assets/flags.png"))

	if not visor:
		visor = build_face()
		cheek_mesh = build_side()
		rail = build_rear_and_channel_trim()
		apron = build_bib()
	G.put(self,visor,grille)
	G.put(self,cheek_mesh,grille)
	G.put(self,build_center_band(.0082,.0040),trim)
	G.put(self,build_center_band(.0012,.0042),metal_bead)
	G.put(self,rail,channel_mat)
	G.put(self,build_inner_liner(),liner_mat)
	G.put(self,build_contour_disc(),disc_mat)
	build_contour_straps(strap_mat,rivet)
	head_cap = G.put(self,build_head_cap(),skull_mat)
	head_cap.visible = false
	G.put(self,apron,bib_material)

# Cross-section at the rubber binding between the visor and side screen.
static func spread(cx: float, sy: float, v: float) -> float:
	var taper := 1.+.089*sy-.025*(1.-sy*sy)
	return .100*taper*signf(cx)*pow(absf(cx),.94+.03*v)

static func band_point(a: float) -> Vector3:
	var cx := cos(a)
	var sy := sin(a)
	return Vector3(spread(cx,sy,0.),.140*sy,.038+.004*sy)

static func side_point(s: float,v: float) -> Vector3:
	var y_top := lerpf(.140,.132,pow(v,1.25))
	var y_cut := lerpf(-.140,-.062,v)
	var ratio := clampf(-y_cut/y_top,-1.,1.)
	var half_span := PI*.5+asin(ratio)
	var a := PI*.5-s*half_span
	var cx := cos(a)
	var sy := sin(a)
	var y := y_top*sy
	var x := spread(cx,sy,v)*(1.+.014*sin(PI*v)-.046*pow(v,1.4))
	var z_front := .038+.004*sy
	var z_rear := -.0915-.0035*maxf(0.,sy)+.008*pow(maxf(0.,sy),6.)
	var z := lerpf(z_front,z_rear,v)
	# Keep the cut coplanar all the way around the chin.
	z -= .004*(1.+sy)*(1.-v)*smoothstep(.75,1.,absf(s))
	return Vector3(x,y,z)

static func rail_point(s: float) -> Vector3:
	return side_point(-1. if s<0. else 1.,s*s)

static func build_face() -> ArrayMesh:
	const RINGS := 24
	const SEGMENTS := SECTION
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var wire := PackedVector2Array()
	for r in RINGS+1:
		var angle := .5*PI*float(r)/RINGS
		var u := sin(angle)
		var dome := cos(angle)
		for j in SEGMENTS:
			var a := TAU*float(j)/SEGMENTS
			var edge := band_point(a)
			var sy := sin(a)
			var chin_fullness := -.0030*u*u*(1.-u)*4.*maxf(0.,-sy)
			var pos := Vector3(
				edge.x*u,
				lerpf(.004,edge.y,u)+chin_fullness,
				lerpf(.038,edge.z,u)+.1062*dome)
			vertices.append(pos)
			# Unroll the dome by arc length. A flat projection would merge
			# the wires at the brow and pull them wide at the temples.
			wire.append(Vector2(edge.x,edge.y)*angle)
			if r>0:
				var i := r*SEGMENTS+j
				var n := r*SEGMENTS+(j+1)%SEGMENTS
				indices.append_array(PackedInt32Array([i-SEGMENTS,n-SEGMENTS,i,i,n-SEGMENTS,n]))
	compute_grid_normals(vertices,normals,RINGS+1,SEGMENTS,true,true)
	return make_mesh(vertices,normals,indices,wire)

static func build_side() -> ArrayMesh:
	const COLS := SECTION
	const ROWS := HALF_RAIL
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var wire := PackedVector2Array()
	for r in ROWS+1:
		var v := pow(float(r)/ROWS,2.)
		for j in COLS+1:
			var s := -1.+2.*float(j)/COLS
			var pt := side_point(s,v)
			vertices.append(pt)
			var around := acos(clampf(pt.y/lerpf(.140,.132,pow(v,1.25)),-1.,1.))
			wire.append(Vector2(pt.z,.118*signf(s)*around))
			if r>0 and j>0:
				var stride := COLS+1
				var i := r*stride+j
				indices.append_array(PackedInt32Array([i-stride-1,i-1,i-stride,i-1,i,i-stride]))
	compute_grid_normals(vertices,normals,ROWS+1,COLS+1,false,false)
	return make_mesh(vertices,normals,indices,wire)

static func build_center_band(half_z: float,radial_h: float) -> ArrayMesh:
	const SEGMENTS := SECTION
	const PROF := 10
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in SEGMENTS:
		var a := TAU*float(j)/SEGMENTS
		var c := band_point(a)
		var next_c := band_point(a+.02)
		var prev_c := band_point(a-.02)
		var tang := (next_c-prev_c).normalized()
		var out_xy := Vector3(cos(a),sin(a)*.78,0.).normalized()
		out_xy = (out_xy-tang*out_xy.dot(tang)).normalized()
		var axis_z := out_xy.cross(tang).normalized()
		for p_i in PROF:
			var th := TAU*float(p_i)/PROF
			var n := (out_xy*(cos(th)*radial_h)+axis_z*(sin(th)*half_z))
			var norm := (out_xy*(cos(th)/radial_h)+axis_z*(sin(th)/half_z)).normalized()
			vertices.append(c+out_xy*(.0012)+n)
			normals.append(norm)
			var cur := j*PROF+p_i
			var nxt_p := j*PROF+(p_i+1)%PROF
			var nxt_j := ((j+1)%SEGMENTS)*PROF+p_i
			var nxt_both := ((j+1)%SEGMENTS)*PROF+(p_i+1)%PROF
			indices.append_array(PackedInt32Array([cur,nxt_p,nxt_j,nxt_p,nxt_both,nxt_j]))
	return make_mesh(vertices,normals,indices)

# A rounded rubber rear edge and a flanged slide channel under the steel.
# The base of the channel is flat so the sewn edge seats without a gap.
static func build_rear_and_channel_trim() -> ArrayMesh:
	var path := PackedVector3Array()
	for i in SECTION+1:
		path.append(side_point(-1.+2.*float(i)/SECTION,1.))
	for i in range(HALF_RAIL-1,-HALF_RAIL,-1):
		path.append(rail_point(float(i)/HALF_RAIL))
	var mesh := sweep_closed_tube(path,.0045,12)
	var profile := [Vector2(.004,.001),Vector2(.005,.0025),Vector2(.005,.0058),
		Vector2(.004,TRACK_DEPTH),Vector2(-.004,TRACK_DEPTH),Vector2(-.005,.0058),
		Vector2(-.005,.0025),Vector2(-.004,.001)]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(-HALF_RAIL,HALF_RAIL+1):
		var s := float(i)/HALF_RAIL
		var center := rail_point(s)
		var axis := (rail_point(s+.001)-rail_point(s-.001)).normalized()
		var out := RAIL_DOWN.cross(axis)
		for k in profile.size():
			var a: Vector2 = profile[k]
			var edge: Vector2 = (profile[(k+1)%profile.size()]-profile[k-1]).normalized()
			var j := vertices.size()
			vertices.append(center+out*a.x+RAIL_DOWN*a.y)
			normals.append(out*edge.y-RAIL_DOWN*edge.x)
			if i>-HALF_RAIL and k>0:
				var prev := j-profile.size()
				indices.append_array([prev-1,j-1,prev,prev,j-1,j])
	# Cap each exposed end of the slot.
	for end in [0,2*HALF_RAIL*profile.size()]:
		for k in range(1,profile.size()-1):
			if end==0: indices.append_array([end,end+k,end+k+1])
			else: indices.append_array([end,end+k+1,end+k])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,make_mesh(vertices,normals,indices).surface_get_arrays(0))
	return mesh

static func sweep_closed_tube(path: PackedVector3Array,radius: float,sides: int) -> ArrayMesh:
	var n_pts := path.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var prev_tang := (path[1]-path[n_pts-1]).normalized()
	var n1 := (Vector3.RIGHT-prev_tang*prev_tang.x).normalized()
	if n1.length_squared()<.01:
		n1 = (Vector3.UP-prev_tang*prev_tang.y).normalized()
	for i in n_pts:
		var p_prev := path[(i+n_pts-1)%n_pts]
		var p_cur := path[i]
		var p_next := path[(i+1)%n_pts]
		var tang := (p_next-p_prev).normalized()
		var rot_axis := prev_tang.cross(tang)
		if rot_axis.length_squared()>1e-8:
			n1 = n1.rotated(rot_axis.normalized(),atan2(rot_axis.length(),clampf(prev_tang.dot(tang),-1.,1.)))
		n1 = (n1-tang*n1.dot(tang)).normalized()
		prev_tang = tang
		var n2 := tang.cross(n1).normalized()
		for k in sides:
			var th := TAU*float(k)/sides
			var dir := n1*cos(th)+n2*sin(th)
			vertices.append(p_cur+dir*radius)
			normals.append(dir)
			var cur := i*sides+k
			var nxt_k := i*sides+(k+1)%sides
			var nxt_i := ((i+1)%n_pts)*sides+k
			var nxt_both := ((i+1)%n_pts)*sides+(k+1)%sides
			indices.append_array(PackedInt32Array([cur,nxt_i,nxt_k,nxt_k,nxt_i,nxt_both]))
	return make_mesh(vertices,normals,indices)

# Removable internal brow, cheek and chin-cup cushion liner inside the central band
# (blocks any white inner bib/collar peek-through behind the lower front chin mesh).
static func build_inner_liner() -> ArrayMesh:
	const SEG := 48
	const ROWS := 10
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in ROWS+1:
		var u := float(r)/ROWS
		for j in SEG:
			var a := TAU*float(j)/SEG
			var sy := sin(a)
			# Full 360-deg ring around central band (brow, cheeks & chin cup), tapering back on temples/crown.
			var v_max := lerpf(.26,.68,smoothstep(-.55,.15,sy))
			var v := .02+v_max*u
			var outer := cap_loop_point(a,v)
			var inward := Vector3(outer.x,outer.y-.008,0.).normalized()
			var depth_in := lerpf(.002,.009,smoothstep(.0,.35,u))
			vertices.append(outer-inward*depth_in)
			if r>0:
				var i := r*SEG+j
				var n := r*SEG+(j+1)%SEG
				indices.append_array(PackedInt32Array([i-SEG,n-SEG,i,i,n-SEG,n]))
				indices.append_array(PackedInt32Array([i-SEG,i,n-SEG,i,n,n-SEG]))
	compute_grid_normals(vertices,normals,ROWS+1,SEG,true,true)
	return make_mesh(vertices,normals,indices)

# Ergonomic curved occipital Contour-Fit disc recessed flush inside the vertical rear arch.
static func build_contour_disc() -> ArrayMesh:
	const AROUND := 36
	const RINGS := 6
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for side_f: float in [1.,-1.]:
		var base := vertices.size()
		for r in RINGS+1:
			var u := float(r)/RINGS
			for j in AROUND:
				var a := TAU*float(j)/AROUND
				var x := .058*u*cos(a)
				var y := .026+.050*u*sin(a)
				var cup := .015*(x/.058)*(x/.058)+.010*((y-.026)/.050)*((y-.026)/.050)
				var thick := .0042*sqrt(maxf(.04,1.-u*u))
				var z := -.083+cup-side_f*thick
				vertices.append(Vector3(x,y,z))
				var n := Vector3(x*5.2,(y-.026)*4.2,-side_f).normalized()
				normals.append(n)
				if r>0:
					var i := base+r*AROUND+j
					var nxt := base+r*AROUND+(j+1)%AROUND
					if side_f>0.:
						indices.append_array(PackedInt32Array([i-AROUND,i,nxt-AROUND,i,nxt,nxt-AROUND]))
					else:
						indices.append_array(PackedInt32Array([i-AROUND,nxt-AROUND,i,i,nxt-AROUND,nxt]))
	return make_mesh(vertices,normals,indices)

func build_contour_straps(strap_mat: Material,stud_mat: Material) -> void:
	# Recessed black elastic retention bands inside rear_arch + flush stainless side liner rivets.
	for band in [[.028,.011,-.088],[-.022,.0065,-.084]]:
		var y_c: float = band[0]
		var half_h: float = band[1]
		var z_apex: float = band[2]
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		const STEPS := 24
		for side_f: float in [1.,-1.]:
			var base := vertices.size()
			for i in STEPS+1:
				var s := -1.+2.*float(i)/STEPS
				var mount := side_point(.60 if y_c>0. else .86,.92)
				var x := s*absf(mount.x)*.96
				var z := lerpf(z_apex,mount.z,s*s)-side_f*.0014
				var y_mid := lerpf(y_c,mount.y,pow(absf(s),1.6))
				for row in 2:
					var y := y_mid+(-half_h if row==0 else half_h)
					vertices.append(Vector3(x,y,z))
					normals.append(Vector3(s*.65,0.,-side_f).normalized())
				if i>0:
					var c := base+i*2
					if side_f>0.:
						indices.append_array(PackedInt32Array([c-2,c,c-1,c-1,c,c+1]))
					else:
						indices.append_array(PackedInt32Array([c-2,c-1,c,c-1,c+1,c]))
		G.put(self,make_mesh(vertices,normals,indices),strap_mat)
	for s_side: float in [-1.,1.]:
		for rv in [[.42,.38],[.49,.38],[.56,.38],[.65,.78],[.82,.78]]:
			var p_rv := side_point(s_side*float(rv[0]),float(rv[1]))
			var stud := G.oval(self,Vector3(.0017,.00165,.00165),stud_mat)
			stud.position = Vector3(p_rv.x+s_side*.00015,p_rv.y,p_rv.z)
	# Central vertical Contour-Fit T-strap anchor visible through the front grille.
	var v_strap := G.box(self,Vector3(0.,-.030,-.085),Vector3(.013,.076,.003),strap_mat)
	v_strap.rotation.x = .08

static func cap_loop_point(a: float,v: float) -> Vector3:
	var y_top := lerpf(.140,.132,pow(v,1.25))
	var y_cut := lerpf(-.140,-.062,v)
	var ratio := clampf(-y_cut/y_top,-1.,1.)
	var half_span := PI*.5+asin(ratio)
	var da := wrapf(a-PI*.5,-PI,PI)
	var s_raw := -da/half_span
	var p: Vector3
	if absf(s_raw)<=1.:
		p = side_point(s_raw,v)
	else:
		var sgn := 1. if s_raw>0. else -1.
		var rem := (absf(da)-half_span)/maxf(.01,PI-half_span)
		var c1 := side_point(sgn,v)
		var k := 1.-cos(rem*PI*.5)
		p = Vector3(c1.x*cos(rem*PI*.5),c1.y-.004*k,c1.z+.003*k)
	var dxy := Vector2(p.x,p.y-.008)
	var dl := maxf(.001,dxy.length())
	var inset := .0055
	return Vector3(p.x-dxy.x/dl*inset,p.y-dxy.y/dl*inset,p.z)

# Matte fabric cranial lining fitting 5.5 mm inside the side cage and flush with rear_arch.
static func build_head_cap() -> ArrayMesh:
	const SEG := 44
	const RINGS := 13
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in RINGS+1:
		for j in SEG:
			var a := TAU*float(j)/SEG
			var pos: Vector3
			if r==0:
				pos = Vector3(0.,-.005,.064)
			elif r<=8:
				if r==1:
					var rim0 := cap_loop_point(a,.02)
					pos = Vector3(rim0.x*.56,lerpf(-.005,rim0.y,.58),.056)
				else:
					var v := lerpf(.02,1.,float(r-2)/6.)
					pos = cap_loop_point(a,v)
			else:
				var w := float(r-8)/float(RINGS-8)
				var rim := cap_loop_point(a,1.)
				var pole := Vector3(0.,.022,-.093)
				var dome := sin((1.-w)*PI*.5)
				pos = Vector3(rim.x*dome,lerpf(pole.y,rim.y,dome),lerpf(pole.z,rim.z,dome*dome))
			vertices.append(pos)
			if r>0:
				var i := r*SEG+j
				var n := r*SEG+(j+1)%SEG
				indices.append_array(PackedInt32Array([i-SEG,n-SEG,i,i,n-SEG,n]))
	compute_grid_normals(vertices,normals,RINGS+1,SEG,true,true)
	for c in SEG:
		normals[RINGS*SEG+c] = Vector3(0.,0.,-1.)
	var mesh := make_mesh(vertices,normals,indices)
	var neck := Cut.loft([[-.096,.044,.041,-.046],[-.064,.047,.044,-.046],[-.024,.047,.044,-.042]])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,neck.surface_get_arrays(0))
	return mesh

# The loose bib in the equipment picker hangs back under the chin. When
# worn, the same quilted section is fitted from the rail to the jacket.
static func bib_mid(s: float,t: float) -> Vector3:
	var anchor := rail_point(s)+RAIL_DOWN*TRACK_DEPTH
	var tip := Vector3(.089*sin(1.52*s),-.241+.114*s*s,-.037-.067*pow(absf(sin(1.57*s)),1.24))
	var curve := Vector3(.007*s,-.012*s*s,-.005*s*s)*sin(PI*t)
	return anchor.lerp(tip,t)+curve

static func build_bib() -> ArrayMesh:
	const AROUND := HALF_RAIL*4
	const ROWS := 24
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var anchors := PackedFloat32Array()
	var slopes := PackedFloat32Array()
	var indices := PackedInt32Array()
	for j in AROUND:
		# Walk the outside from left to right and return along the lining.
		var col := 1.-absf(float(j)/HALF_RAIL-2.)
		for k in ROWS+1:
			var row := float(k)/ROWS
			# Round the two back corners. Keep the binding coordinates on
			# the original perimeter so the stitches follow the entire curve.
			var x := maxf(0.,(absf(col)-.72)/.28)
			var y := maxf(0.,(row-.68)/.32)
			var s := col-signf(col)*.28*x*(1.-sqrt(1.-.5*y*y))
			var t := row-.32*y*(1.-sqrt(1.-.5*x*x))
			var anchor := bib_mid(s,0.)
			var slope := (rail_point(s+.001)-rail_point(s-.001))/.002
			var ds := (bib_mid(s+.001,t)-bib_mid(s-.001,t)).normalized()
			var dt := (bib_mid(s,t+.001)-bib_mid(s,t-.001)).normalized()
			var n := dt.cross(ds).normalized()
			var side := (1.-absf(col))*.137
			var hem := (1.-row)*.110
			var border := minf(side,hem)
			var roll := clampf(1.-border/.006,0.,1.)
			var facing := 1. if j<=2*HALF_RAIL else -1.
			var layer := facing*sqrt(maxf(0.,1.-roll*roll))
			var radius := .0017+.002*smoothstep(0.,.16,t)
			radius += .0006*exp(-pow((border-.006)/.003,2.))
			var lip := RAIL_DOWN.cross(slope).normalized()
			var offset := layer*radius
			var rim := (dt if hem<side else signf(s)*ds)*roll
			vertices.append(bib_mid(s,t)+lip.lerp(n,smoothstep(0.,.18,t))*offset)
			normals.append((n*layer+rim).normalized())
			uvs.append(Vector2(s,t))
			uv2s.append(Vector2(border,layer))
			anchors.append_array([anchor.x,anchor.y,anchor.z,offset])
			slopes.append_array([slope.x,slope.y,slope.z,roll])
			if k>0:
				var a := j*(ROWS+1)+k
				var b := ((j+1)%AROUND)*(ROWS+1)+k
				indices.append_array([a-1,b-1,a,a,b-1,b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = anchors
	arrays[Mesh.ARRAY_CUSTOM1] = slopes
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},fmt)
	return mesh

static func compute_grid_normals(vertices: PackedVector3Array,normals: PackedVector3Array,rows: int,cols: int,wrap_cols: bool,polar_center: bool) -> void:
	normals.resize(vertices.size())
	for r in rows:
		for c in cols:
			if polar_center and r==0:
				normals[c] = Vector3(0.,0.,1.)
				continue
			var c_next := (c+1)%cols if wrap_cols else mini(c+1,cols-1)
			var c_prev := (c+cols-1)%cols if wrap_cols else maxi(c-1,0)
			var r_next := mini(r+1,rows-1)
			var r_prev := maxi(r-1,0)
			var d_col := vertices[r*cols+c_next]-vertices[r*cols+c_prev]
			var d_row := vertices[r_next*cols+c]-vertices[r_prev*cols+c]
			var n := (d_row.cross(d_col) if polar_center else d_col.cross(d_row)).normalized()
			normals[r*cols+c] = n

static func make_mesh(vertices: PackedVector3Array,normals: PackedVector3Array,indices: PackedInt32Array,wire := PackedVector2Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not wire.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = wire
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func fit(body) -> void:
	head_cap.visible = true
	var b = body.balance
	var yaw := PI if body.side>0 else 0.
	var tilt: float = .128+.115*b.drive+.036*b.sway+.012*b.breath
	var turn: float = body.hand*(.098-.082*b.drive+.017*b.breath)
	var roll: float = body.hand*(.065+.064*b.drive+.014*b.breath)
	basis = Basis(Vector3.UP,yaw+turn)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	position = body.joints.mask
