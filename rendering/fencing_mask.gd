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

# Modeled after a modular contour-fit épée mask: deep convex front mesh dome,
# sleek vertical central rib, open-backed side cage with a 34-degree diagonal
# lower bib channel, removable padded U-bib, internal brow/cheek liner and
# curved occipital retention disc.
func _init() -> void:
	var trim := G.material("14171c",.18)
	trim.roughness = .34
	var channel_mat := G.material("101318",.28)
	channel_mat.roughness = .28
	var metal_bead := G.material("2c3138",.55)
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

	G.put(self,build_face(),grille)
	G.put(self,build_side(),grille)
	G.put(self,build_center_band(.0066,.0038),trim)
	G.put(self,build_center_band(.0018,.0045),metal_bead)
	G.put(self,build_rear_and_channel_trim(),channel_mat)
	G.put(self,build_inner_liner(),liner_mat)
	G.put(self,build_contour_disc(),disc_mat)
	build_contour_straps(strap_mat,trim,metal_bead)
	head_cap = G.put(self,build_head_cap(),skull_mat)
	head_cap.visible = false
	G.put(self,build_bib(),bib_material)

# Front oval cross-section at the central structural band (v = 0).
static func band_point(a: float) -> Vector3:
	var cx := cos(a)
	var sy := sin(a)
	var taper := 1.+.042*sy-.088*pow(maxf(0.,-sy),1.55)
	var square := 1.+.038*cx*cx*sy*sy
	var rx := .1045*taper*square
	var ry := .139
	return Vector3(rx*cx,ry*sy,.048+.008*sy)

# Point on the side cage: v in [0, 1] runs from central band to rear arch;
# s in [-1, 1] runs from right lower diagonal channel over the crown to left channel.
static func side_point(s: float,v: float) -> Vector3:
	var y_top := lerpf(.139,.120,pow(v,1.35))+.003*sin(PI*v)
	var y_cut := lerpf(-.139,-.054,v)
	var ratio := clampf(-y_cut/y_top,-1.,1.)
	var half_span := PI*.5+asin(ratio)
	var a := PI*.5-s*half_span
	var cx := cos(a)
	var sy := sin(a)
	var y := y_top*sy
	var jaw_taper := 1.+.042*sy-.088*pow(maxf(0.,-sy),1.55)
	var occiput_taper := 1.+.016*sin(PI*v)-.080*pow(v,1.45)
	var square := 1.+.038*cx*cx*sy*sy*(1.-.55*v)
	var rx := .1045*jaw_taper*occiput_taper*square
	var z_front := .048+.008*sy
	var crown_round := .012*pow(maxf(0.,sy),2.2)
	var z_rear := -.086+crown_round-.003*(1.-absf(sy))
	return Vector3(rx*cx,y,lerpf(z_front,z_rear,v))

static func build_face() -> ArrayMesh:
	const RINGS := 16
	const SEGMENTS := 56
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in RINGS+1:
		var u := float(r)/RINGS
		var dome := pow(maxf(0.,1.-u*u),.58)
		for j in SEGMENTS:
			var a := TAU*float(j)/SEGMENTS
			var edge := band_point(a)
			var sy := sin(a)
			var chin_fullness := -.0045*u*u*(1.-u)*4.*maxf(0.,-sy)
			var pos := Vector3(
				edge.x*u,
				lerpf(.008,edge.y,u)+chin_fullness,
				lerpf(.048,edge.z,u)+.105*dome)
			vertices.append(pos)
			if r>0:
				var i := r*SEGMENTS+j
				var n := r*SEGMENTS+(j+1)%SEGMENTS
				indices.append_array(PackedInt32Array([i-SEGMENTS,n-SEGMENTS,i,i,n-SEGMENTS,n]))
	compute_grid_normals(vertices,normals,RINGS+1,SEGMENTS,true,true)
	return make_mesh(vertices,normals,indices)

static func build_side() -> ArrayMesh:
	const COLS := 52
	const ROWS := 18
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in ROWS+1:
		var v := float(r)/ROWS
		for j in COLS+1:
			var s := -1.+2.*float(j)/COLS
			vertices.append(side_point(s,v))
			if r>0 and j>0:
				var stride := COLS+1
				var i := r*stride+j
				indices.append_array(PackedInt32Array([i-stride-1,i-1,i-stride,i-1,i,i-stride]))
	compute_grid_normals(vertices,normals,ROWS+1,COLS+1,false,false)
	return make_mesh(vertices,normals,indices)

static func build_center_band(half_z: float,radial_h: float) -> ArrayMesh:
	const SEGMENTS := 56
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

# Continuous split-tube rear arch + 34-degree diagonal X-Change lower bib channel.
static func build_rear_and_channel_trim() -> ArrayMesh:
	var path := PackedVector3Array()
	const N_REAR := 34
	const N_DIAG := 18
	# Walk up right rear arch, over top-rear crown, down left rear arch:
	for i in N_REAR+1:
		var s := -1.+2.*float(i)/N_REAR
		path.append(side_point(s,1.))
	# Walk forward-down left 34-deg diagonal bib channel to chin:
	for i in range(1,N_DIAG+1):
		var v := 1.-float(i)/N_DIAG
		path.append(side_point(1.,v)+Vector3(0.,-.0015,0.))
	# Walk back-up right 34-deg diagonal bib channel to right rear corner:
	for i in range(1,N_DIAG):
		var v := float(i)/N_DIAG
		path.append(side_point(-1.,v)+Vector3(0.,-.0015,0.))
	return sweep_closed_tube(path,.0052,10)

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

# Removable internal brow and cheek cushion liner visible subtly behind the side mesh.
static func build_inner_liner() -> ArrayMesh:
	const COLS := 32
	const ROWS := 10
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in ROWS+1:
		var v := .08+.64*float(r)/ROWS
		for j in COLS+1:
			var s := -.92+1.84*float(j)/COLS
			var outer := side_point(s,v)
			var inward := Vector3(outer.x,outer.y*.7,0.).normalized()
			vertices.append(outer-inward*.013)
			if r>0 and j>0:
				var stride := COLS+1
				var i := r*stride+j
				# Double-sided thin cushion strip so inner & outer views are solid.
				indices.append_array(PackedInt32Array([i-stride-1,i-1,i-stride,i-1,i,i-stride]))
				indices.append_array(PackedInt32Array([i-stride-1,i-stride,i-1,i-1,i-stride,i]))
	compute_grid_normals(vertices,normals,ROWS+1,COLS+1,false,false)
	return make_mesh(vertices,normals,indices)

# Ergonomic curved occipital Contour-Fit disc cupping the back of the head.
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
				var x := .062*u*cos(a)
				var y := .034+.052*u*sin(a)
				var cup := .018*(x/.062)*(x/.062)+.012*((y-.034)/.052)*((y-.034)/.052)
				var thick := .0048*sqrt(maxf(.04,1.-u*u))
				var z := -.097+cup-side_f*thick
				vertices.append(Vector3(x,y,z))
				var n := Vector3(x*5.2,(y-.034)*4.2,-side_f).normalized()
				normals.append(n)
				if r>0:
					var i := base+r*AROUND+j
					var nxt := base+r*AROUND+(j+1)%AROUND
					if side_f>0.:
						indices.append_array(PackedInt32Array([i-AROUND,i,nxt-AROUND,i,nxt,nxt-AROUND]))
					else:
						indices.append_array(PackedInt32Array([i-AROUND,nxt-AROUND,i,i,nxt-AROUND,nxt]))
	return make_mesh(vertices,normals,indices)

func build_contour_straps(strap_mat: Material,trim_mat: Material,stud_mat: Material) -> void:
	# Sleek curved black elastic upper & lower retention bands + low-profile frame clips.
	for band in [[.034,.0115,-.102],[-.018,.0065,-.092]]:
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
				var mount := side_point(.62 if y_c>0. else .88,1.)
				var x := s*absf(mount.x)
				var z := lerpf(z_apex,mount.z+.002,s*s)-side_f*.0015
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
	for s in [-1.,1.]:
		var m := side_point(s*.62,1.)
		var clip := G.box(self,Vector3(m.x,m.y,m.z+.006),Vector3(.007,.028,.020),trim_mat)
		clip.rotation.y = -s*.14
		var stud := G.oval(self,Vector3(.005,.007,.007),stud_mat)
		stud.position = Vector3(m.x+s*.0035,m.y,m.z+.009)

static func cap_loop_point(a: float,v: float) -> Vector3:
	var y_top := lerpf(.139,.120,pow(v,1.35))+.003*sin(PI*v)
	var y_cut := lerpf(-.139,-.054,v)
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
		p = Vector3(c1.x*cos(rem*PI*.5),c1.y-.018*k,c1.z+.006*k)
	var dxy := Vector2(p.x,p.y-.010)
	var dl := maxf(.001,dxy.length())
	var inset := .0065
	return Vector3(p.x-dxy.x/dl*inset,p.y-dxy.y/dl*inset,p.z)

# Matte fabric cranial lining fitting 6.5 mm inside the side cage and flush with rear_arch.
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
				pos = Vector3(0.,.012,.024)
			elif r<=8:
				var u := float(r)/8.
				if r==1:
					pos = Vector3(0.,.012,.024).lerp(cap_loop_point(a,.22),.55)
				else:
					var v := lerpf(.22,1.,float(r-1)/7.)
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
	var neck := Cut.loft([[-.122,.052,.050,-.028],[-.072,.057,.055,-.028],[-.024,.054,.052,-.026]])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,neck.surface_get_arrays(0))
	return mesh

# X-Change padded bib: top edge (t = 0) slides directly out of the 34-degree
# diagonal lower channel from rear-jaw corner to chin, hanging downward in the
# full rounded vertical teardrop profile of the X-Change apron.
static func bib_mid(s: float,t: float) -> Vector3:
	var u := absf(s)
	var sgn := -1. if s<0. else 1.
	# Quadratic v_chan removes the asin(1-v) square-root cusp across the chin (s = 0).
	var v_chan := .94*u*u
	var chan := side_point(sgn,v_chan)
	var p0 := Vector3(chan.x*.976,chan.y-.0015,chan.z-.001)
	var phi1 := s*1.56
	var rx1 := lerpf(.108,.098,u*u)
	var y1 := -.240+.078*pow(u,1.95)
	var z1 := -.086+.082*cos(phi1)
	var p1 := Vector3(rx1*sin(phi1),y1,z1)
	var tx := smoothstep(.0,1.,t)*.32+t*.68
	var ty := t+.024*sin(PI*t)*(1.-.35*u*u)
	var tz := pow(t,1.04)
	var z_arch := (.009*(1.-u*u)-.007*u*u)*sin(PI*t)
	var puff := .0045*sin(PI*t)*(1.-.25*u*u)
	var phi_mid := s*lerpf(1.46,1.56,t)
	return Vector3(
		lerpf(p0.x,p1.x,tx)+puff*sin(phi_mid),
		lerpf(p0.y,p1.y,ty),
		lerpf(p0.z,p1.z,tz)+z_arch+puff*cos(phi_mid))

static func bib_relief(s: float,t: float,layer: float) -> Array:
	var u := absf(s)
	var apron_h := bib_mid(s,0.).distance_to(bib_mid(s,1.))
	var apron_w := lerpf(.128,.154,t)
	var d_bot := (1.-t)*apron_h
	var d_side := (1.-u)*apron_w
	var k := .010
	var h := maxf(k-absf(d_bot-d_side),0.)/k
	var border_d := minf(d_bot,d_side)-.25*k*h*h
	var inner_band := smoothstep(.014,.023,border_d)*(1.-smoothstep(.78,.94,1.-t))
	var qt := clampf((border_d-.015)/.088,0.,1.)
	var outer_mask := maxf(layer,0.)
	var quilt := .0011*inner_band*outer_mask*pow(absf(sin(qt*PI*3.)),.78)
	var piping := .0007*outer_mask*exp(-pow((border_d-.0075)/.0055,2.))
	var top_taper := .26+.74*smoothstep(.0,.16,t)
	var thick := .0055*top_taper+quilt+piping
	return [thick,maxf(border_d,0.)]

static func build_bib() -> ArrayMesh:
	const AROUND := 56
	const BODY_ROWS := 16
	const RIM_ROWS := 4
	const ROWS := BODY_ROWS+RIM_ROWS
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in ROWS+1:
		var t := .935*float(k)/BODY_ROWS if k<=BODY_ROWS else .935+.065*sin((PI*.5)*float(k-BODY_ROWS)/RIM_ROWS)
		var b_cos := 1. if k<=BODY_ROWS else cos((PI*.5)*float(k-BODY_ROWS)/RIM_ROWS)
		var b_sin := 0. if k<=BODY_ROWS else sin((PI*.5)*float(k-BODY_ROWS)/RIM_ROWS)
		for j in AROUND:
			var alpha := TAU*float(j)/AROUND
			var s := sin(alpha)
			var c_alpha := cos(alpha)
			var layer := c_alpha*b_cos
			var mid := bib_mid(s,t)
			var ds := .004
			var dt := .004
			var s_hi := minf(1.,s+ds)
			var s_lo := maxf(-1.,s-ds)
			var t_hi := minf(1.,t+dt)
			var t_lo := maxf(0.,t-dt)
			var ts := (bib_mid(s_hi,t)-bib_mid(s_lo,t)).normalized()
			var tt := (bib_mid(s,t_hi)-bib_mid(s,t_lo)).normalized()
			var n_out := tt.cross(ts).normalized()
			var rel := bib_relief(s,t,layer)
			var thick: float = rel[0]
			var border_d: float = rel[1]
			var thick_hi: float = bib_relief(s,t_hi,layer)[0]
			var thick_lo: float = bib_relief(s,t_lo,layer)[0]
			var slope_t := (thick_hi-thick_lo)/maxf((t_hi-t_lo)*bib_mid(s,0.).distance_to(bib_mid(s,1.)),.0005)
			var offset := n_out*(layer*thick)
			var rim_s := signf(s)*pow(maxf(0.,absf(s)-.965)/.035,2.)*.45*b_cos
			var n_vert := (n_out*layer - tt*(slope_t*maxf(layer,0.)*.65) + ts*rim_s + tt*b_sin).normalized()
			if n_vert.length_squared()<.01: n_vert = tt
			vertices.append(mid+offset)
			normals.append(n_vert)
			uvs.append(Vector2(s,t))
			uv2s.append(Vector2(border_d,layer))
			var enc := offset*50.+Vector3(.5,.5,.5)
			colors.append(Color(clampf(enc.x,0.,1.),clampf(enc.y,0.,1.),clampf(enc.z,0.,1.),1.))
			if k>0:
				var i := k*AROUND+j
				var n := k*AROUND+(j+1)%AROUND
				indices.append_array(PackedInt32Array([i-AROUND,n-AROUND,i,i,n-AROUND,n]))
	for j in range(1,AROUND/2):
		var a0 := j-1
		var a1 := j
		var b0 := (AROUND-a0)%AROUND
		var b1 := AROUND-a1
		indices.append_array(PackedInt32Array([a0,b0,a1,a1,b0,b1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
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
			var n := d_col.cross(d_row).normalized()
			if polar_center:
				n = d_row.cross(d_col).normalized()
			else:
				n = d_col.cross(d_row).normalized()
			normals[r*cols+c] = n

static func make_mesh(vertices: PackedVector3Array,normals: PackedVector3Array,indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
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
