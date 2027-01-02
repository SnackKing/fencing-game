extends Node3D
const G = preload("res://rendering/geometry.gd")
const Kit = preload("res://rendering/equipment.gd")
var steel := ShaderMaterial.new()
var dark := G.material("14202c",0.25)
var glove := preload("res://rendering/glove.gd").new()
var grip := G.rod(self,0.014,0.009,dark)
var hook := G.put(self,preload("res://rendering/tailoring.gd").loft([
	[-.064,.0001,.0001,.032],[-.063,.007,.006,.031],[-.059,.009,.009,.028],
	[-.051,.011,.011,.022],[-.044,.012,.012,.018],[-.034,.013,.013,.015],
	[-.023,.014,.013,.011],[-.005,.014,.016,.004],[.007,.01,.012,0.]]),dark)
var finish := ShaderMaterial.new()
var bowl := G.put(self,Kit.bell(),finish)
var liner := G.rod(self,0.056,0.054,G.material("374756"),64)
var socket := G.rod(self,0.012,0.008,steel,32)
var button := G.rod(self,0.004,0.004,steel)
var blade_mat := ShaderMaterial.new()
var blade := ImmediateMesh.new()
var surface := G.put(self,blade,blade_mat)
var ring := PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var visual_palm := Vector3.ZERO

func _init() -> void:
	add_child(glove)
	steel.shader = preload("res://rendering/steel.gdshader")
	finish.shader = steel.shader
	blade_mat.shader = preload("res://rendering/blade.gdshader")

func update(w,elbow: Vector3) -> void:
	# Keep the bell, socket and grip coaxial with the forte leaving the guard.
	var axis: Vector3 = w.axis
	if w.points.size()>1 and w.points[1].distance_squared_to(w.points[0])>1e-8:
		axis = (w.points[1]-w.points[0]).normalized()
	var turn := Quaternion(w.axis,axis)
	var right: Vector3 = turn*w.right
	var up: Vector3 = turn*w.up
	visual_palm = w.guard-axis*w.grip
	bowl.transform = Transform3D(Basis(right,up,-axis),w.guard)
	G.align_part(socket,w.guard-axis*0.002,w.guard+axis*0.01)
	G.align_part(liner,w.guard-axis*0.029,w.guard-axis*0.023)
	G.align_part(grip,visual_palm-axis*.032,w.guard-axis*.024)
	hook.visible = not w.french
	hook.transform = Transform3D(bowl.basis,visual_palm)
	glove.fit_frame(right,up,axis,w.handed,w.french,visual_palm,elbow)
	var tangent: Vector3 = (w.tip()-w.points[-2]).normalized()
	G.align_part(button,w.tip()-tangent*0.017,w.tip()-tangent*w.button.travel)
	blade.clear_surfaces()
	blade.surface_begin(Mesh.PRIMITIVE_TRIANGLES,blade_mat)
	# Share a cross-section at each joint so the outside of a bend stays closed.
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
			var corners := [previous[j],previous[k],ring[j],ring[j],previous[k],ring[k]]
			for n in 6:
				blade.surface_set_uv(Vector2(1 if n==1 or n>=4 else 0,0))
				blade.surface_add_vertex(corners[n])
	blade.surface_end()
