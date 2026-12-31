extends RefCounted
const Tip = preload("res://simulation/weapons/button.gd")
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const Director = preload("res://referee/director.gd")
const Rules = preload("res://rules/bout.gd")
func run(test: Callable) -> void:
	var tip := Tip.new()
	test.call(tip.sample(0.005,1,false,0.02)<0,"insufficient pressure")
	test.call(tip.sample(0.013,0.04,false,0.02)<0,"glancing")
	tip.last_depth = 0.01
	test.call(tip.sample(0.01,1,false,0.001999)<0,"1999 microseconds")
	test.call(tip.sample(0.01,1,false,0.000002)>=0,"2 ms switch")
	test.call(tip.sample(0.01,1,false,0.02)<0,"no contact repeat")
	var r := Rules.new()
	r.signal_hit(0,0)
	r.signal_hit(1,30000)
	r.annul(1)
	r.decide()
	test.call(r.score==[1,0],"partial double annulled")
	r.sanction(1,"2.7")
	r.sanction(1,"1.3")
	test.call(r.score==[3,0],"red before first group")
	r.sanction(0,"4.6")
	test.call(r.winner==1,"black")
	var ref := Director.new()
	var w := World.new()
	var c := Command.new()
	var d := Command.new()
	ref.enter("Ready",1,"")
	c.initiated = true
	ref.step(w,c,d)
	test.call(ref.rules.reason=="Yellow" and ref.phase=="Halt","early start")
	c.initiated = false
	ref.enter("Ready",1,"")
	d.initiated = true
	ref.step(w,c,d)
	test.call(ref.rules.cards.warned[1],"both sides can be sanctioned")
	d.initiated = false
	ref.enter("Fence",0,"")
	w.a.front.z = 7.3
	w.a.rear.z = 7.8
	ref.step(w,c,d)
	test.call(ref.rules.score==[0,1],"rear exit")
	w = World.new()
	ref.enter("Fence",0,"")
	w.a.front.x = 0.87
	ref.step(w,c,d)
	test.call(ref.reason=="Side line" and absf(ref.goals[0].z-3.41)<0.01,"metre loss")
	ref.enter("Break",60,"")
	w.a.load_state.value = 0.84
	ref.skip = true
	ref.step(w,c,d)
	test.call(ref.rules.period==2 and absf(w.a.load_state.value-0.30)<0.001,"skip recovery")
	w = World.new()
	c.fleche = true
	c.fleche_held = true
	var initial := w.a.center
	var min_speed := INF
	for i in 240:
		w.a.step(c,World.DT)
		c.fleche = false
		if i>=40 and i<98: min_speed = minf(min_speed,w.a.velocity.dot(w.a.forward))
		if i==95: test.call(initial.z-w.a.center.z>1.2,"flèche gains over 1.2 m by 400 ms")
		if i==156: test.call(w.a.phase=="sprint","flèche continues past 650 ms")
	test.call(min_speed>3.1,"no pause between flèche footfalls")
	test.call(w.a.phase=="sprint" and w.a.center.z< -0.5,"continuous running")
	c.fleche_held = false
	var brake_ticks := 0
	while w.a.phase!="ready" and brake_ticks<300:
		w.a.step(c,World.DT)
		brake_ticks += 1
	test.call(brake_ticks>=150 and brake_ticks<245,"voluntary stop has a committed recovery")
	var first := w.a.center
	c.move.y = 1
	c.bounce = true
	for i in 40: w.a.step(c,World.DT)
	test.call(w.a.center.z<first.z and w.a.front.y>0 and w.a.rear.y>0,"bounce and travel")

	# A new G from a held lunge explicitly requests recovery first.
	w = World.new()
	c = Command.new()
	c.lunge = true
	w.a.step(c,World.DT)
	c.lunge = false
	for i in 90: w.a.step(c,World.DT)
	c.fleche = true
	c.fleche_held = true
	w.a.step(c,World.DT)
	c.fleche = false
	test.call(w.a.phase=="recover","G gathers the rear foot from a held lunge")
	for i in 75: w.a.step(c,World.DT)
	test.call(w.a.phase=="cross","G continues after the recovery foot plants")
	w = World.new()
	c = Command.new()
	c.step_press = 1
	c.move.y = 1
	w.a.step(c,World.DT)
	c.step_press = 0
	for i in 25: w.a.step(c,World.DT)
	c.step_press = 1
	w.a.step(c,World.DT)
	test.call(w.a.queued_stride!=Vector3.ZERO,"second press queues a stride")
	ref.halt(w,"Test")
	test.call(w.a.queued_stride==Vector3.ZERO,"Halt clears the second step")
