extends RefCounted
const Contact = preload("res://simulation/collision/blades.gd")
const Weapon = preload("res://simulation/weapons/epee.gd")
const Command = preload("res://controllers/command.gd")
func run(test: Callable) -> void:
	var solver := Contact.new()
	var hit := solver.sweep(Vector3(-1,0.05,0),Vector3(1,0.05,0),Vector3.FORWARD,Vector3.BACK,Vector3(0.04,-0.1,0),Vector3(0.04,-0.1,0),Vector3.ZERO,Vector3.ZERO,0.006)
	test.call(hit and absf(hit[0]-0.44)<0.001,"24 m/s sweep")
	test.call(hit and hit[4].slide(hit[1]).length()>0.03,"tangential sliding")
	var a := Weapon.new()
	var b := Weapon.new(-1,1,true)
	test.call(b.beam.inertia>a.beam.inertia,"grip moment")
	test.call(solver.inverse_mass(a,0.2)<solver.inverse_mass(a,0.9),"forte leverage")
	var c := Command.new()
	for i in 240:
		c.tick = i
		a.step(c,Vector3(0.18,1.4,1.12),0,1.0/240)
		b.step(c,Vector3(-0.18,1.4,-1.12),0,1.0/240)
		solver.solve(a,b,1.0/240)
	test.call(a.tip().is_finite() and b.tip().is_finite(),"paired stability")
