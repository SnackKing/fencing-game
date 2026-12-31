extends RefCounted
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const Command = preload("res://controllers/command.gd")
const DT := 1./240.

func run(check: Callable) -> void:
	var right := Athlete.new(-1.,1.)
	var left := Athlete.new(-1.,-1.)
	var c := Command.new()
	var max_error := 0.
	var mirror_error := 0.
	var tip_error := 0.
	var largest_jump := 0.
	var mask_error := 0.
	var toe_lift := 0.
	var previous: Vector3 = right.joints.off
	var guard_span: float = right.joints.free.distance_to(right.joints.off)
	var extension := 0.
	for i in 480:
		c.tick = i
		c.extension = 1. if i<136 else .25
		c.lunge = i==16
		c.move.y = -1. if i==150 else 0.
		right.step(c,DT)
		left.step(c,DT)
		var j := right.joints
		max_error = maxf(max_error,absf(j.free.distance_to(j.off_elbow)-right.cfg.upper_arm))
		max_error = maxf(max_error,absf(j.off.distance_to(j.off_elbow)-right.cfg.forearm))
		tip_error = maxf(tip_error,j.fingers.distance_to(right.targets[-1][1]))
		mask_error = maxf(mask_error,j.mask.distance_to(right.targets[8][0]))
		for joint in ["mask","free","off_elbow","off","fingers","ftoe","btoe"]:
			var other: Vector3 = left.joints[joint]
			other.x *= -1.
			mirror_error = maxf(mirror_error,j[joint].distance_to(other))
		largest_jump = maxf(largest_jump,previous.distance_to(j.off))
		previous = j.off
		toe_lift = maxf(toe_lift,j.ftoe.y-j.fankle.y+.03)
		if i==136: extension = j.free.distance_to(j.off)
	check.call(max_error<.0001,"counterarm keeps both bone lengths")
	check.call(mirror_error<.0001,"rear hand and feet mirror through lunge and recovery")
	check.call(mask_error<.0001,"mask target follows the tilted head")
	check.call(tip_error<.0001,"finger target follows the free hand")
	check.call(extension>guard_span+.16 and right.balance.drive<.01,"rear arm opens and returns to guard")
	check.call(largest_jump<.05,"no free-hand jumps between plants")
	check.call(toe_lift>.02 and absf(right.joints.ftoe.y-.05)<.0001,"toe clears the piste and settles flat")
	for stop in [20,80,360]: running_arm(check,stop)
	for hand in [-1.,1.]: change_reach(check,hand)

func change_reach(check: Callable,hand: float) -> void:
	var a := Athlete.new(-1.,hand)
	var c := Command.new()
	c.speed = 4.1
	var trailing := true
	var folded := true
	var partial := true
	var largest_step := 0.
	var last: Vector3 = a.joints.off-a.joints.free
	for tick in 900:
		c.fleche = tick==0
		c.fleche_held = tick<696
		if tick==0 or tick==368: c.extension = 1.
		if tick==216: c.extension = 0.
		if tick==536: c.extension = .65
		a.step(c,DT)
		var j := a.joints
		var offset: Vector3 = j.off-j.free
		var back := -offset.dot(a.forward)
		var bend: float = (j.off_elbow-j.free).angle_to(j.off-j.off_elbow)
		if tick>=140 and tick<696:
			largest_step = maxf(largest_step,last.distance_to(offset))
		last = offset
		if (tick>=140 and tick<216) or (tick>=480 and tick<536):
			trailing = trailing and a.phase=="sprint" and back>.56 and bend<.65
		if tick>=322 and tick<368:
			folded = folded and a.phase=="sprint" and back<.10 and bend>1.45
		if tick>=660 and tick<696:
			partial = partial and a.phase=="sprint" and bend>.80 and bend<1.30
	check.call(trailing and folded and partial,"a held flèche follows full, withdrawn, renewed and partial weapon reach")
	check.call(largest_step<.032 and a.phase=="ready" and absf(a.w.extension-.65)<.001,"the free hand eases through reversals and braking preserves the player's reach")

func running_arm(check: Callable,stop: int) -> void:
	var a := Athlete.new(1.,1.)
	var mirror := Athlete.new(1.,-1.)
	var c := Command.new()
	var low := INF
	var high := -INF
	var max_turn := 0.
	var matched := true
	var reached := false
	var relaxed := true
	for tick in stop+240:
		c.fleche = tick==0
		c.fleche_held = tick<stop
		if tick==stop and stop==80:
			a.limit_advance(0.)
			mirror.limit_advance(0.)
		var palm := a.balance.hand_basis
		a.step(c,DT)
		mirror.step(c,DT)
		var j := a.joints
		var offset: Vector3 = j.off-j.free
		var along := offset.dot(a.forward)
		var opened := a.balance.hand_openness(a)
		max_turn = maxf(max_turn,palm.x.angle_to(a.balance.hand_basis.x))
		max_turn = maxf(max_turn,palm.y.angle_to(a.balance.hand_basis.y))
		for key in ["off_elbow","off","fingers"]:
			var other: Vector3 = mirror.joints[key]
			other.x *= -1.
			matched = matched and j[key].distance_to(other)<.0001
		matched = matched and j.fingers==a.targets[-1][1] and (j.off_elbow-j.free).dot(a.lateral)<0.
		if a.phase=="cross" and along<-.63 and absf(offset.y)<.15 and opened>.95:
			reached = true
		if tick>=140 and tick<stop:
			low = minf(low,along)
			high = maxf(high,along)
			relaxed = relaxed and opened<.1 and offset.y<-.32 and offset.y>-.52
	check.call(reached and a.phase=="ready" and a.balance.hand_openness(a)<.1,"open through the crossover and relax into guard")
	check.call(max_turn<.13 and matched,"mirrored counterarm keeps the elbow clear and palm continuous through landing")
	if stop>140:
		check.call(relaxed and high-low>.06 and high-low<.20,"a bent arm follows the stride with a small swing beside the waist")
