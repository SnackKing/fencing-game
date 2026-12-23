extends RefCounted
const Weapon = preload("res://simulation/weapons/epee.gd")
const Command = preload("res://controllers/command.gd")
const Target = preload("res://practice/target.gd")
func run(test: Callable) -> void:
	for facing in [-1.,1.]:
		for french in [false,true]:
			var blade := Weapon.new(facing,-facing,french)
			blade.angle = Vector2(.31,.42)
			blade.update_frame()
			blade.rebuild_curve()
			test.call(blade.points[0]==blade.guard and absf(blade.guard.distance_to(blade.tip())-.90)<.00001,
					"90 cm from guard to end of button with either grip")
	var w := Weapon.new()
	var c := Command.new()
	var target := Target.new()
	var length_m: float = w.cfg.blade_length
	var flex := .200*9.80665*w.beam.compliance(length_m-.70,length_m-.03,length_m)
	print("Fixture deflection mm ",flex*1000)
	test.call(flex>=0.045 and flex<=0.07,"fixture")
	test.call(absf(flex-.050)<.0001,"BF D estimate in vertical fixture")
	c.aim.y = target.center.y
	c.extension = 1
	for i in 240:
		c.tick = i
		w.step(c,Vector3(0.18,1.405,0),0,1.0/240)
		target.step(w,1.0/240)
	test.call(target.hits==1,"target closure")
	var length := 0.0
	for i in w.beam.n: length += w.points[i].distance_to(w.points[i+1])
	test.call(absf(length-0.9)<0.00001,"arc length")
	test.call(w.extension<=1 and w.extension>0.99,"extension")
	w.beam.bend.y = 0.08
	for i in 480: w.beam.integrate(1.0/240,Vector2.ZERO)
	test.call(w.beam.bend.length()<0.002,"elastic recovery")
	test.call(w.button.sample(0.02,1,true,0.01)<0,"grounded")
