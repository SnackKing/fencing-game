extends Node3D
const Cut = preload("res://rendering/tailoring.gd")
const G = preload("res://rendering/geometry.gd")
var digits := []
var skin := G.material("f2bba2")
var nail := G.material("f9d1bf")
var thumb := Node3D.new()

func _init() -> void:
	# The wrist, metacarpals and knuckle line form one tapered surface.
	var palm := Cut.loft([
		[-.106,.023,.023],[-.084,.032,.028],[-.061,.03,.024],[-.046,.031,.021],
		[-.026,.038,.023],[-.003,.043,.017],[.018,.04,.014],[.027,.035,.009],
		[.03,.001,.001]],1.,.01)
	G.put(self,palm,skin)
	for i in 4:
		var base := Vector3(.029-.019*i,.017-.003*maxi(i-1,0),0)
		var length: float = [.076,.082,.077,.059][i]
		var width: float = [.01,.0104,.0098,.0087][i]
		var finger := []
		var parent: Node3D = self
		for k in 3:
			var segment := Node3D.new()
			parent.add_child(segment)
			segment.position = base
			finger.append(segment)
			var span: float = length*[.46,.29,.25][k]
			var r := width*(1.-k*.11)
			var bone := Cut.loft([
				[-r*.65,r*.49,r*.46],[0.,r,r],[span*.4,r*.94,r*.91],
				[span*.84,r*.9,r*.83],[span,r*.79,r*.73],[span+r*.5,.001,.001]])
			G.put(segment,bone,skin)
			base = Vector3.UP*span
			parent = segment
		var pad := G.oval(parent,Vector3(.009,.011,.002),nail)
		pad.position = base+Vector3(0,-.006,width*.58)
		digits.append(finger)
	add_child(thumb)
	thumb.position = Vector3(.027,-.025,-.006)
	var muscle := G.oval(thumb,Vector3(.028,.068,.027),skin)
	muscle.position = Vector3(.011,.022,-.006)
	muscle.rotation.z = -.45
	var tip := G.oval(thumb,Vector3(.021,.038,.022),skin)
	tip.position = Vector3(.025,.054,-.006)

func fit(body) -> void:
	var j: Dictionary = body.joints
	var opened: float = body.balance.hand_openness(body)
	basis = body.balance.hand_basis
	position = j.off
	thumb.rotation = Vector3(-.69,.12,-.04-.37*opened)
	for i in digits.size():
		var curl := (.72+i*.161)*(1.-.92*opened)
		digits[i][0].rotation = Vector3(-curl*.75,0,(i-1.4)*(.039+.108*opened))
		digits[i][1].rotation.x = -curl*1.25
		digits[i][2].rotation.x = -curl*.56
