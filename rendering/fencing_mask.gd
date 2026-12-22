extends Node3D
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
var knot := Node3D.new()
var hair_mat := ShaderMaterial.new()
var grille := ShaderMaterial.new()

# Unlike a ball, a fencing mask has a shallow, almost flat wire face,
# a deep side grille, a rolled binding and an open back.
func _init() -> void:
	var rubber := G.material("101318",.06)
	var edge := G.material("40454a",.32)
	grille.shader = preload("res://rendering/mesh.gdshader")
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
	var bib := Cut.loft([
		[-.265,.014,.014,.119],[-.252,.051,.032,.105],[-.232,.086,.051,.085],
		[-.207,.113,.084,.046],[-.186,.123,.113,.015],[-.163,.12,.121,.001],
		[-.14,.127,.125,.004],[-.12,.12,.119,.006],[-.091,.113,.111,.002],
		[-.065,.11,.103,.0],[-.058,.103,.09,.0]],1.,.008,drape)
	G.put(self,bib,Cut.textile(Cut.BIB))
	# Crown spring, white retention straps, black fabric tabs and rivets.
	var cap := G.oval(self,Vector3(.176,.229,.17),rubber)
	cap.position = Vector3(0,.009,-.068)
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
	hair()

static func contour(p: Vector3,a: float) -> Vector3:
	var arc := sin(a)
	# Broader at the brow, narrowing at the chin with a raked front.
	p.x *= (1.-.047*arc)*(1.+.108*arc*arc)
	p.z *= 1.+.11*cos(a)*cos(a)
	p.y -= maxf(p.z,0.)*.168
	return p

static func drape(p: Vector3,a: float) -> Vector3:
	p.y += .043*pow(absf(cos(a)),2)*smoothstep(-.286,-.15,p.y)
	p.z -= .025*smoothstep(-.22,-.1,p.y)
	return p

func hair() -> void:
	hair_mat.shader = preload("res://rendering/hair.gdshader")
	var crown := G.oval(self,Vector3(.162,.192,.128),hair_mat)
	crown.position = Vector3(0,.04,-.104)
	add_child(knot)
	var tie := G.rod(knot,.036,.03,G.material("222736"),24)
	G.align_part(tie,Vector3(0,.092,-.142),Vector3(0,.133,-.157))
	var bun := Cut.loft([
		[-.052,.002,.002],[-.045,.033,.029],[-.032,.047,.042],[-.013,.053,.051],
		[.006,.055,.048],[.026,.049,.043],[.041,.034,.034],[.05,.015,.014],
		[.051,.001,.001]],1.,.045)
	var coil := G.put(knot,bun,hair_mat,Vector3(.012,.128,-.159))
	coil.rotation = Vector3(.3,.2,-.4)
	for i in 5:
		var angle := float(i)*2.4
		var tuft := G.oval(coil,Vector3(.032,.092,.032),hair_mat)
		tuft.position = Vector3(.037*cos(angle),.002,.034*sin(angle))
		tuft.rotation = Vector3(.32*cos(angle),angle,.52*sin(angle))

func style(tied: bool) -> void:
	knot.visible = tied
	hair_mat.set_shader_parameter("tint",Color("543321") if tied else Color("241a15"))
	grille.set_shader_parameter("skin",Color("482819") if tied else Color("351c15"))

func fit(body) -> void:
	var b = body.balance
	var yaw := PI if body.side>0 else 0.
	var tilt: float = .128+.115*b.drive+.036*b.sway+.012*b.breath
	var turn: float = body.hand*(.098-.082*b.drive+.017*b.breath)
	var roll: float = body.hand*(.065+.064*b.drive+.014*b.breath)
	basis = Basis(Vector3.UP,yaw+turn)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	position = body.joints.mask
