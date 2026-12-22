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
