extends SceneTree
const Weapon = preload("res://simulation/weapons/epee.gd")
const Blades = preload("res://simulation/collision/blades.gd")
const Command = preload("res://controllers/command.gd")
func _initialize() -> void:
	for n in [16,24,32]:
		var a := Weapon.new(1,1,false,n)
		var b := Weapon.new(-1,1,true,n)
		var solver := Blades.new()
		var c := Command.new()
		var d := Command.new()
		var times := PackedInt64Array()
		var contacts := 0
		var peak := 0.0
		for i in 5040:
			c.tick = i
			d.tick = i
			c.aim.x = sin(i*0.025)*0.32
			c.aim.y = 1.24+0.1*cos(i*0.08)
			d.aim.x = 0.19
			var start := Time.get_ticks_usec()
			a.step(c,Vector3(0.18,1.405,1.03),0,1.0/240)
			b.step(d,Vector3(-0.18,1.405,-1.03),0,1.0/240)
			if solver.solve(a,b,1.0/240): contacts += 1
			if i>=240: times.append(Time.get_ticks_usec()-start)
			peak = maxf(peak,a.beam.bend.length())
			if not a.tip().is_finite() or not b.tip().is_finite(): quit(1); return
		times.sort()
		print(n," spans | median ",times[2400]," us | p99 ",times[4752]," us | contacts ",contacts," | peak flex mm ",snappedf(peak*1000,0.1))
	quit()
