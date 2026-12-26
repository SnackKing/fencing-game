extends RefCounted
const Cut = preload("res://rendering/tailoring.gd")
const G = preload("res://rendering/geometry.gd")

# Heights measured from the hip centre. The placket closes on the free
# arm side. A longer front panel wraps between the raised thighs.
static func jacket() -> ArrayMesh:
	var pattern := [
		[-.067,.179,.124,.0],[-.061,.197,.145,.0],[-.053,.202,.148,.0],
		[-.038,.203,.148,.0],[.015,.196,.145,-.005],[.065,.186,.139,-.007],
		[.112,.175,.132,-.007],[.165,.171,.129,-.009],[.22,.172,.13,-.009],
		[.265,.176,.132,-.007],[.316,.183,.136,.0],[.36,.193,.14,.002],
		[.4,.204,.142,.003],[.445,.215,.141,.003],[.477,.226,.135,.002],
		[.499,.231,.126,.0],[.53,.233,.119,-.001],[.554,.23,.113,-.003],
		[.58,.214,.108,-.006],[.598,.187,.099,-.004],[.614,.13,.086,.0],
		[.63,.089,.076,.006],[.661,.079,.074,.015],[.672,.076,.069,.018]]
	var rows := []
	for k in range(1,pattern.size()):
		var a: Array = pattern[k-1]
		var b: Array = pattern[k]
		var steps := ceili((b[0]-a[0])/.007)
		for i in steps:
			var row := []
			for axis in 4: row.append(lerpf(a[axis],b[axis],float(i)/steps))
			rows.append(row)
	rows.append(pattern[-1])
	return Cut.loft(rows,1.,.006,tailor)

static func tailor(p: Vector3,a: float) -> Vector3:
	var u := p.y
	var front := maxf(0.,sin(a))
	var side := absf(cos(a))
	var hem := 1.-smoothstep(-.04,.084,u)
	p.y += hem*(.067*side*side-.035*pow(front,5)+.012)
	# Tension lines spread from the zip and the hollow below the rib cage.
	# Varying the ridge height breaks the lathed silhouette at the waist.
	var line := u-.052*sin(2.*a+.4)-.012*sin(5.*a)
	var pleat := exp(-pow((line-.17)/.113,2))
	var ripples := sin(line*125.+.82*sin(12.*u+a))+sin(line*213.+4.*a)*.48
	var underarm := exp(-pow((u-.41)/.076,2))*side*side
	var grain := pleat*ripples*.0024+underarm*.0038*sin(u*123.-4.*a)
	p += Vector3(cos(a),0,sin(a))*grain
	p.z -= .027*hem*front*front
	p.y -= smoothstep(.48,.59,u)*side*side*.012
	return p

static func breeches() -> ArrayMesh:
	return Cut.loft([
		[-.126,.014,.021,-.003],[-.12,.097,.079,-.014],[-.101,.16,.11,-.016],
		[-.071,.178,.117,-.015],[-.036,.193,.125,-.013],[.01,.195,.129,-.008],
		[.059,.181,.124,-.004],[.099,.157,.106,.0],[.12,.121,.096,.0]],1.,.014)

static func belt(parent: Node3D) -> Node3D:
	# The side fastening, cable loop and socket move with the pelvis.
	var pack := Node3D.new()
	parent.add_child(pack)
	var metal := G.material("59616b",.68)
	var webbing := G.material("b7babe")
	var clip := G.material("31373f",.23)
	var strap := G.box(pack,Vector3(.19,.048,.008),Vector3(.018,.073,.043),webbing)
	strap.rotation.x = -.17
	G.box(pack,Vector3(.202,.033,.006),Vector3(.011,.021,.049),metal)
	var plug := G.rod(pack,.009,.011,clip,12)
	G.align_part(plug,Vector3(.2,.027,.013),Vector3(.217,-.013,.012))
	var last := Vector3(.217,-.013,.012)
	for i in range(1,13):
		var t := float(i)/12.
		var pt := Vector3(.217+.041*sin(t*PI)-.067*t*t,-.013-.126*sin(t*PI)+.066*t,.012-.106*t)
		G.align_part(G.rod(pack,.0027,.0027,webbing,6),last,pt)
		last = pt
	return pack
