extends RefCounted
const World = preload("res://simulation/world.gd")
const AI = preload("res://ai/opponent.gd")
const Command = preload("res://controllers/command.gd")

func run(check: Callable) -> void:
	var w := World.new()
	var novice := AI.new(0,2,false)
	var player := Command.new()
	var prepared := -1
	var attacked := -1
	var line := Vector2.ZERO
	var scored := false
	var held_line := true
	var second_attempt := false
	for i in 2400:
		var c := novice.sample(i,w.b,w.a,0,180)
		if novice.objective=="Prepare" and prepared<0:
			prepared = i
			line = c.aim
		if c.lunge or c.extension==1:
			if attacked<0: attacked = i
			held_line = held_line and c.aim==line
			if i>=attacked+150: second_attempt = true
		w.step(player,c)
		scored = scored or w.hits[1]>=0
		if attacked>=0 and i>=attacked+240: break
	check.call(prepared>=0 and attacked-prepared>=90,"novice visibly prepares for at least 375 ms")
	check.call(attacked>4*240 and attacked<9*240,"novice takes measured steps from the starting lines")
	check.call(held_line and not second_attempt,"novice commits to a line and leaves a recovery window")
	check.call(scored,"novice can still score with the shared physical weapon")
	novice.begin_exchange()
	var reset := novice.sample(3200,w.b,w.a,0,60)
	check.call(reset.extension==Command.GUARD_EXTENSION and not reset.lunge and novice.objective=="Measure","no stale attack after a restart")

	# Interrupt the next preparation, then begin another point well past its
	# scheduled launch. Commands from the previous point must not survive.
	w = World.new(2)
	var interrupted := false
	for i in 720:
		novice.sample(3201+i,w.b,w.a,0,60)
		if novice.objective=="Prepare":
			interrupted = true
			break
	novice.begin_exchange()
	reset = novice.sample(5000,w.b,w.a,0,60)
	check.call(interrupted and reset.extension==Command.GUARD_EXTENSION and not reset.lunge,"halt cancels a prepared attack")

	# Stationary player from the launch audit. The opening can still score.
	# A subsequent read gets a single sidestep, never a repeated held input.
	var ref := preload("res://referee/director.gd").new(1461724)
	var idle := preload("res://input/human.gd").new()
	novice = AI.new(0,1461731,true)
	w = World.new(-1,1.,false,1.,true)
	var widest := 0.
	var scores := []
	for i in 5000:
		var before := ref.phase
		var answer := Command.new()
		if before=="Fence":
			answer = novice.sample(w.tick,w.b,w.a,ref.rules.score[1]-ref.rules.score[0],ref.rules.remaining/1e6)
		ref.step(w,idle.sample(w.tick,w.a.w.extension),answer)
		widest = maxf(widest,absf(w.b.center.x))
		if ref.phase!=before and ref.phase in ["Fence","Halt"]:
			idle.begin_exchange()
			novice.begin_exchange()
			if ref.phase=="Halt": scores.append(ref.rules.score.duplicate())
			if scores.size()==2: break
	check.call(scores==[[1,0],[1,1]],"a passive stop hit and a fallible change of line both score")
	check.call(widest>=.22 and widest<=.33,"a change of line is a single short step")
