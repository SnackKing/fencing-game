extends Node3D
const G = preload("res://rendering/geometry.gd")
var steel := G.material("b3c7d6",0.62,0.13)
var leather := G.material("b9c4ce")
var dark := G.material("142438",0.25)
var glove := G.oval(self,Vector3(0.105,0.113,0.143),leather)
var cuff := G.rod(self,0.061,0.047,leather)
var seam := G.rod(self,0.062,0.061,dark)
var patch := G.rod(self,0.061,0.06,G.material("47648a"))
var liner := G.rod(self,0.059,0.059,G.material("404f5e",0.35))
var thumb := G.oval(self,Vector3(0.039,0.043,0.103),leather)
var grip := G.rod(self,0.014,0.009,dark)
var hook := G.rod(self,0.013,0.009,dark)
var bowl := G.rod(self,0.065,0.034,steel,48)
var rim := G.rod(self,0.067,0.067,dark,48)
var button := G.rod(self,0.004,0.004,steel)
var blade_mat := G.material("a6b9c9",0.54,0.26)
var blade := ImmediateMesh.new()
var surface := G.put(self,blade,blade_mat)
var fingers := []

func _init() -> void:
	for i in 4: fingers.append(G.oval(self,Vector3(0.061,0.023,0.049),leather))
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func update(w,elbow: Vector3) -> void:
	var axis: Vector3 = w.axis
	var back: Vector3 = w.guard-axis*0.045
	G.align_part(bowl,back,w.guard)
	G.align_part(rim,back-axis*0.004,back)
	G.align_part(grip,w.guard-axis*(0.195 if w.french else 0.14),back)
	hook.visible = not w.french
	G.align_part(hook,w.palm,w.palm-w.up*0.074-axis*0.045)
	glove.position = w.palm-axis*0.038
	var start: Vector3 = w.palm.lerp(elbow,0.53)
	var end: Vector3 = w.palm-axis*0.04
	G.align_part(cuff,start,end)
	G.align_part(seam,start,start.lerp(end,0.04))
	G.align_part(patch,start.lerp(end,0.07),start.lerp(end,0.13))
	G.align_part(liner,back-axis*0.007,back-axis*0.005)
	thumb.position = glove.position+w.up*0.041-w.right*0.022*w.handed
	thumb.quaternion = Quaternion(Vector3.FORWARD,axis)
	for i in 4:
		fingers[i].position = glove.position+w.up*(0.035-i*0.021)+axis*0.049
		fingers[i].quaternion = Quaternion(Vector3.UP,w.up)
	G.align_part(button,w.tip()-axis*0.017,w.tip()-axis*w.button.travel)
	blade.clear_surfaces()
	blade.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in w.beam.n:
		var r := lerpf(0.007,0.002,float(i)/w.beam.n)
		for j in 3:
			var u: Vector3 = w.up.rotated(axis,j*TAU/3)
			var v: Vector3 = w.up.rotated(axis,(j+1)*TAU/3)
			blade.surface_set_normal((u+v).normalized())
			var a: Vector3 = w.points[i]
			var b: Vector3 = w.points[i+1]
			var s: float = r-0.005/w.beam.n
			for p in [a+u*r,a+v*r,b+u*s,b+u*s,a+v*r,b+v*s]: blade.surface_add_vertex(p)
	blade.surface_end()
