extends Node3D
## In the grip frame +X is the back of the hand, +Y the thumb and +Z the elbow.
const G = preload("res://rendering/geometry.gd")
const Cut = preload("res://rendering/tailoring.gd")
var leather := ShaderMaterial.new()

func _init() -> void:
	leather.shader = preload("res://rendering/grip.gdshader")
	# A single shell runs from the knuckles through the wrist to the
	# folded return inside the gauntlet. The wrist has no separate joint cap.
	var rows := [
		[-.017,.001,.003],[-.014,.014,.028],[-.009,.023,.038],[-.003,.028,.044],
		[.006,.030,.046],[.014,.031,.046],[.022,.032,.045],[.031,.033,.044],
		[.04,.034,.043],[.05,.034,.042],[.057,.033,.040],[.062,.033,.039],
		[.067,.033,.039],[.070,.034,.039],[.073,.033,.038],[.075,.032,.037],
		[.078,.035,.040],[.081,.036,.041],[.084,.036,.041],[.087,.035,.040],
		[.089,.035,.040],[.091,.037,.042],[.094,.037,.042],[.097,.036,.041],
		[.101,.035,.041],[.106,.038,.043],[.113,.04,.045],[.126,.042,.047],
		[.141,.045,.049],[.158,.048,.051],[.176,.051,.054],[.197,.054,.057],
		[.215,.057,.06],[.224,.058,.061],[.227,.059,.062],[.23,.058,.061],
		[.231,.056,.059],[.228,.054,.057],[.221,.053,.056]]
	var shell := Cut.loft(rows,1.,0.,shape)
	add_panel(shell,0)
	for i in 4: add_panel(finger(i),1)
	# The thumb crosses the index and lies along the handle under the bell.
	add_panel(sweep([
		Vector3(-.004,.010,.071),Vector3(-.011,.014,.055),
		Vector3(-.018,.020,.04),Vector3(-.022,.026,.025),
		Vector3(-.021,.032,.012),Vector3(-.018,.037,.002),
		Vector3(-.012,.039,-.009),Vector3(-.007,.04,-.017),
		Vector3(-.004,.04,-.021),Vector3(-.003,.04,-.023)],
		[.005,.014,.018,.016,.014,.013,.012,.010,.007,.001],Vector3.UP),2)

func add_panel(mesh: ArrayMesh,panel: int) -> void:
	var piece := G.put(self,mesh,leather)
	piece.set_instance_shader_parameter("panel",panel)
	# Account for the full envelope of the shader-bent wrist.
	piece.custom_aabb = AABB(-Vector3.ONE*.26,Vector3.ONE*.52)

static func shape(p: Vector3,a: float) -> Vector3:
	var z := p.y
	var hand := 1.-smoothstep(.015,.077,z)
	var x := p.x*(1.+.21*hand*pow(sin(a),2))+.008*hand
	var y := -p.z*(1.+.18*hand*pow(cos(a),2))+.003*hand
	# A sloping knuckle line with the little finger set further back.
	z -= y*.28*hand
	var dorsal := smoothstep(.012,.036,x)*hand
	x += dorsal*(.0014*cos((y-.031)*299.+z*23.)+.0007)
	# The padded thumb base continues across the heel, tapering into the wrist.
	var heel := exp(-pow(1.9*(a-2.42),2.)-pow(46.*(z-.043),2.))
	x -= .004*heel
	y += .002*heel
	var tuck := exp(-pow(abs(z-.059)*39.,2))+.72*exp(-pow(abs(z-.113)*28.,2))
	var crease := .0016*tuck*sin(z*467.+sin(3.*a)+2.*a)
	crease += .0007*sin(6.*a+24.*z)+.00043*cos(9.*a-112.*z)
	return Vector3(x+crease*cos(a),y-crease*sin(a),z)

static func finger(i: int) -> ArrayMesh:
	var y := .032-.021*i
	var z := -.002+.0065*i
	var r: float = [.0117,.012,.0114,.0103][i]
	var path := [
		Vector3(.016,y,.025),Vector3(.023,y,.014),Vector3(.028,y,.003),
		Vector3(.025,y,-.009),Vector3(.016,y,-.016),Vector3(.005,y,-.019),
		Vector3(-.007,y,-.018),Vector3(-.016,y,-.013),Vector3(-.021,y,-.005),
		Vector3(-.022,y,.004),Vector3(-.019,y,.013),Vector3(-.016,y,.017),
		Vector3(-.014,y,.019)]
	var widths := [.7,1.13,1.15,1.1,1.03,1.,1.01,1.,.96,.91,.85,.61,.1]
	for k in path.size():
		var close := smoothstep(3.,10.,k)
		path[k].z += z+.007*close
		path[k].x *= 1.-.14*close
		path[k].y -= .004*smoothstep(4.,10.,k)
		widths[k] *= r
	return sweep(path,widths,Vector3.UP)

# Sweep elliptical sections normal to each curved digit, keeping the
# gusset on the same side of the finger all the way around the handle.
static func sweep(knots: Array,sizes: Array,across: Vector3) -> ArrayMesh:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in knots.size()-1:
		for j in 3:
			var t := j/3.
			points.append(knots[k].cubic_interpolate(knots[k+1],knots[maxi(0,k-1)],knots[mini(knots.size()-1,k+2)],t))
			radii.append(lerpf(sizes[k],sizes[k+1],t))
	points.append(knots[-1])
	radii.append(sizes[-1])
	var rows := []
	var frames := []
	for i in points.size():
		var tangent: Vector3 = (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		across = across.slide(tangent).normalized()
		frames.append(Basis(across,tangent,across.cross(tangent)))
		rows.append([i,radii[i],radii[i]*.94])
	return Cut.loft(rows,1.,0.,func(p: Vector3,_a: float) -> Vector3:
		var idx := int(p.y)
		return points[idx]+frames[idx]*Vector3(p.x,0.,p.z))

func fit(w,elbow: Vector3) -> void:
	fit_frame(w.right,w.up,w.axis,w.handed,w.french,w.palm,elbow)

func fit_frame(right: Vector3,up: Vector3,axis: Vector3,handed: float,french: bool,palm: Vector3,elbow: Vector3) -> void:
	transform = Transform3D(Basis(right*handed,up,-axis),palm)
	if french:
		# Fingers stack along the straight handle instead of the downturned branch.
		basis *= Basis(Vector3.RIGHT,-.72)
	var arm := basis.transposed()*(elbow-position).normalized()
	var bend := Quaternion(Vector3.BACK,arm)
	leather.set_shader_parameter("bend",Vector4(bend.x,bend.y,bend.z,bend.w))
