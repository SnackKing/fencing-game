extends Node3D
const G = preload("res://rendering/geometry.gd")
const Kit = preload("res://rendering/equipment.gd")
var steel := G.material("c2ced7",0.67,0.14)
var dark := G.material("14202c",0.25)
var glove := Kit.glove(self)
var cuff := G.rod(self,0.066,0.048,G.material("f5f4ee"),48)
var seam := G.rod(self,0.067,0.066,dark,48)
var piping := G.rod(self,0.065,0.064,G.material("be1529"),48)
var wrist := G.rod(self,0.051,0.05,dark,48)
var grip := G.rod(self,0.014,0.009,dark)
var hook := G.rod(self,0.013,0.009,dark)
var bowl := G.put(self,Kit.bell(),steel)
var liner := G.rod(self,0.056,0.054,G.material("374756"),64)
var socket := G.rod(self,0.012,0.008,steel,32)
var button := G.rod(self,0.004,0.004,steel)
var blade_mat := G.material("a6b9c9",0.54,0.26)
var blade := ImmediateMesh.new()
var surface := G.put(self,blade,blade_mat)
var ring := PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])

func _init() -> void:
	blade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func update(w,elbow: Vector3) -> void:
	var axis: Vector3 = w.axis
	bowl.transform = Transform3D(Basis(w.right,w.up,-axis),w.guard)
	G.align_part(socket,w.guard-axis*0.002,w.guard+axis*0.01)
	G.align_part(liner,w.guard-axis*0.029,w.guard-axis*0.023)
	G.align_part(grip,w.guard-axis*(0.195 if w.french else 0.14),w.guard-axis*0.024)
	hook.visible = not w.french
	G.align_part(hook,w.palm,w.palm-w.up*0.074-axis*0.045)
	glove.transform = Transform3D(Basis(w.right*w.handed,w.up,-axis),w.palm)
	var start: Vector3 = w.palm.lerp(elbow,0.62)
	var end: Vector3 = w.palm.lerp(elbow,0.10)
	G.align_part(cuff,start,end)
	G.align_part(seam,start,start.lerp(end,0.035))
	G.align_part(piping,start.lerp(end,0.1),start.lerp(end,0.17))
	G.align_part(wrist,start.lerp(end,0.9),start.lerp(end,0.97))
	var tangent: Vector3 = (w.tip()-w.points[-2]).normalized()
	G.align_part(button,w.tip()-tangent*0.017,w.tip()-tangent*w.button.travel)
	blade.clear_surfaces()
	blade.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Share a cross-section at each joint so the outside of a bend stays closed.
	var up: Vector3 = w.up
	for i in w.points.size():
		var center: Vector3 = w.points[i]
		tangent = (w.points[mini(i+1,w.beam.n)]-w.points[maxi(0,i-1)]).normalized()
		up = up.slide(tangent).normalized()
		var radius := lerpf(0.007,0.002,float(i)/w.beam.n)
		var previous := ring.duplicate()
		for j in 3:
			ring[j] = center+up.rotated(tangent,j*TAU/3)*radius
		if i==0: continue
		for j in 3:
			var k := (j+1)%3
			blade.surface_set_normal((ring[j]+ring[k]-2*center).normalized())
			for p in [previous[j],previous[k],ring[j],ring[j],previous[k],ring[k]]:
				blade.surface_add_vertex(p)
	blade.surface_end()
