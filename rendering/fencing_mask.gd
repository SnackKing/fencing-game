extends Node3D
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
var bib_material := Cut.textile(Cut.BIB)
var grille := ShaderMaterial.new()
var signal_color := Color.BLACK:
	set(value):
		if signal_color==value: return
		signal_color = value
		grille.set_shader_parameter("signal_color",value)

# Unlike a ball, a fencing mask has a shallow, almost flat wire face,
# a deep side grille, a rolled binding and an open back.
func _init() -> void:
	var rubber := G.material("101318",.06)
	var edge := G.material("40454a",.32)
	grille.shader = preload("res://rendering/mesh.gdshader")
	grille.set_shader_parameter("flags",preload("res://assets/flags.png"))
	var white := G.material("dee0df")
	var side := Cut.loft([
		[-.092,.082,.106],[-.084,.097,.119],[-.057,.107,.132],
		[-.016,.111,.14],[.014,.111,.142],[.053,.109,.141],
		[.086,.105,.137],[.095,.104,.135]],1.,0.,contour)
	var face := Cut.loft([
		[.092,.105,.137],[.101,.102,.135],[.114,.097,.13],
		[.124,.09,.122],[.137,.077,.107],[.146,.063,.088],
		[.152,.044,.064],[.156,.022,.033],[.157,.0001,.0001]],1.,0.,contour)
	var rim := Cut.loft([
		[.076,.107,.139],[.078,.109,.142],[.082,.111,.145],
		[.09,.111,.145],[.101,.109,.142],[.106,.104,.138],[.108,.1,.134]],1.,0.,contour)
	var bead := Cut.loft([
		[.095,.11,.144],[.097,.1105,.1445],[.099,.11,.144]],1.,0.,contour)
	var rear := Cut.loft([
		[-.095,.083,.107],[-.091,.092,.116],[-.084,.101,.123],
		[-.075,.103,.126],[-.071,.102,.124]],1.,0.,contour)
	for layer in [[side,grille],[face,grille],[rim,rubber],[bead,edge],[rear,rubber]]:
		var item := G.put(self,layer[0],layer[1])
		item.rotation.x = PI/2
	G.put(self,build_bib(),bib_material)
	# Crown spring, white retention straps, black fabric tabs and rivets.
	var cap := G.oval(self,Vector3(.18,.241,.181),rubber)
	cap.position = Vector3(0,.008,-.068)
	for s in [-1,1]:
		var anchor := G.box(self,Vector3(s*.104,.008,-.053),Vector3(.014,.053,.059),rubber)
		anchor.rotation.x = .17
		var strap := G.box(self,Vector3(s*.096,.006,-.086),Vector3(.007,.031,.107),white)
		strap.rotation.y = s*.34
		strap.rotation.x = -.10
		var stud := G.oval(self,Vector3(.009,.012,.012),edge)
		stud.position = Vector3(s*.116,.008,-.035)
	var strap_back := Cut.loft([
		[-.015,.087,.056,-.112],[-.013,.089,.059,-.112],
		[.013,.089,.059,-.112],[.015,.087,.056,-.112]])
	G.put(self,strap_back,white)
	var tongue := G.box(self,Vector3(0,.076,-.124),Vector3(.054,.138,.018),rubber)
	tongue.rotation.x = .45

static func contour(p: Vector3,a: float) -> Vector3:
	var arc := sin(a)
	# Broader at the brow, narrowing at the chin with a raked front.
	p.x *= (1.-.047*arc)*(1.+.108*arc*arc)
	p.z *= 1.+.11*cos(a)*cos(a)
	p.y -= maxf(p.z,0.)*.168
	return p

static func bib_mid(s: float,t: float) -> Vector3:
	var u := absf(s)
	var sgn := signf(s)
	# Tuck behind the front rubber rim up to lower-cheek height, then curve
	# smoothly back across the lower side grille below the strap tab.
	var y0 := -.136+.088*smoothstep(.0,.76,u)-.013*pow(clampf((u-.75)/.25,0.,1.),2.)
	var mask_w := .1065*sqrt(maxf(.02,1.-pow(y0/.141,2.)))
	var back_run := pow(clampf((u-.52)/.48,0.,1.),1.45)
	var x0 := sgn*(mask_w+.004*back_run)*smoothstep(.0,.16,u)
	var z0 := .061+.168*y0-.101*back_run
	var phi1 := s*1.62
	var rx1 := lerpf(.118,.116,u*u)
	var p1 := Vector3(rx1*sin(phi1),-.224+.132*pow(u,1.65),-.006+.156*cos(phi1))
	var tx := smoothstep(.0,1.,t)*.35+t*.65
	var ty := t+.048*sin(PI*t)*(1.-.6*back_run)
	var tz := pow(t,1.06)
	var puff := .0055*sin(PI*t)*(1.-.25*u*u)
	var phi_mid := s*lerpf(1.40,1.62,t)
	return Vector3(
		lerpf(x0,p1.x,tx)+puff*sin(phi_mid),
		lerpf(y0,p1.y,ty),
		lerpf(z0,p1.z,tz)+puff*cos(phi_mid))

static func bib_relief(s: float,t: float,layer: float) -> Array:
	var u := absf(s)
	var apron_h := bib_mid(s,0.).distance_to(bib_mid(s,1.))
	var apron_w := lerpf(.132,.156,t)
	var d_bot := (1.-t)*apron_h
	var d_side := (1.-u)*apron_w
	var side_top := smoothstep(.52,.78,u)
	var d_top := t*apron_h if side_top>.001 else 1.
	# Smoothly rounded corner distance around the piped perimeter.
	var k := .010
	var h := maxf(k-absf(d_bot-d_side),0.)/k
	var border_d := minf(d_bot,d_side)-.25*k*h*h
	if side_top>.001:
		var d_top_blend := lerpf(.04,d_top,side_top)
		var ht := maxf(k-absf(border_d-d_top_blend),0.)/k
		border_d = minf(border_d,d_top_blend)-.25*k*ht*ht
	var inner_band := smoothstep(.014,.023,border_d)*(1.-smoothstep(.78,.94,1.-t))
	var qt := clampf((border_d-.015)/.090,0.,1.)
	var outer_mask := maxf(layer,0.)
	var quilt := .0013*inner_band*outer_mask*pow(absf(sin(qt*PI*3.)),.75)
	var piping := .0007*outer_mask*exp(-pow((border_d-.0075)/.0055,2.))
	# Taper the top attachment edge smoothly into the mask shell.
	var top_taper := .28+.72*smoothstep(.0,.18,t)
	var thick := .0056*top_taper+quilt+piping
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
	# Close the top seam tucked inside the mask rim.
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

func fit(body) -> void:
	var b = body.balance
	var yaw := PI if body.side>0 else 0.
	var tilt: float = .128+.115*b.drive+.036*b.sway+.012*b.breath
	var turn: float = body.hand*(.098-.082*b.drive+.017*b.breath)
	var roll: float = body.hand*(.065+.064*b.drive+.014*b.breath)
	basis = Basis(Vector3.UP,yaw+turn)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	position = body.joints.mask
