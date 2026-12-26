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
	for spans in [16,24,32]:
		for index in [spans/4,spans/2,3*spans/4,spans]:
			section_load(test,spans,index)
	balanced_wrist(test)

# A clamped shaft under a constant transverse load. Check both sides of
# the contact and the unloaded continuation, not just the tip coordinate.
func section_load(test: Callable,n: int,index: int) -> void:
	var w := Weapon.new(1.,1.,false,n)
	w.update_frame()
	var length: float = w.cfg.blade_length
	var fraction := float(index)/n
	var dt := 1./240.
	var force := Vector2(1.,.5)
	for i in 480:
		w.impulse(Vector3(force.x,force.y,0.)*dt,fraction,dt,true)
		w.beam.integrate(dt,Vector2.ZERO)
	w.rebuild_curve()
	var worst := 0.
	var arc := 0.
	for j in range(1,n+1):
		var c := w.beam.compliance(0.,fraction*length,j*length/n)
		var expected := Vector2(force.x/w.cfg.anisotropy,force.y)*c
		var p := w.points[j]-w.guard
		worst = maxf(worst,Vector2(p.x,p.y).distance_to(expected)/expected.length())
		arc += w.points[j].distance_to(w.points[j-1])
	test.call(worst<.01 and absf(arc-length)<1e-6,"distributed flex at span %d of %d"%[index,n])
	for i in 480: w.beam.integrate(dt,Vector2.ZERO)
	w.rebuild_curve()
	test.call(not w.beam.active and w.beam.bend.length()<.001,"local flex unloads at span %d of %d"%[index,n])

# Subtract the unloaded arm's normal tremor. A wrist resisting a steady
# push must not feed its motor torque back into the blade as acceleration.
func balanced_wrist(test: Callable) -> void:
	var dt := 1./240.
	for f in [.25,.50,.75]:
		var w := Weapon.new()
		var free := Weapon.new()
		var c := Command.new()
		var mean := 0.
		for i in 960:
			c.tick = i
			for blade in [w,free]: blade.step(c,Vector3(.18,1.405,1.),0.,dt)
			w.impulse(w.right*dt,f,dt,true)
			if i>=480: mean += (w.beam.bend.x-free.beam.bend.x)/480.
		var expected: float = w.beam.compliance(0.,f*w.cfg.blade_length,w.cfg.blade_length)/w.cfg.anisotropy
		print("Balanced load ",f," tip flex mm ",snappedf(mean*1000,.01))
		test.call(absf(mean-expected)<.0001,"balanced wrist preserves tip compliance at %.2f"%f)
