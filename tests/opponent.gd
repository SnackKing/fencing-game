extends RefCounted
const World = preload("res://simulation/world.gd")
const AI = preload("res://ai/opponent.gd")
const Command = preload("res://controllers/command.gd")
const Human = preload("res://input/human.gd")
const Rules = preload("res://rules/bout.gd")

func _run_exchange(bot: AI,enemy_hand: float,enemy_french: bool,kind: String) -> Dictionary:
	var w := World.new(-1,1.0,false,enemy_hand,enemy_french)
	var box := Rules.new()
	var c := Command.new()
	var attacked_tick := -1
	var parry_tick := -1
	var parry_num := 0
	var riposted := false
	var forte_hits := 0
	var bell_hits := 0
	var legal_commands := true

	for i in 900:
		c.tick = i
		c.lunge = false
		c.fleche = false
		var dist: float = (Vector3(w.b.joints.chest)-w.a.center).dot(w.a.forward)
		if attacked_tick<0:
			c.move.y = 1.0 if dist>2.58 else 0.0
			c.extension = 0.40
			c.aim = Vector2(0.0,1.58)
			if dist<=2.58 and i>130:
				attacked_tick = i
		else:
			var t := i-attacked_tick
			c.move.y = 0.0
			if kind=="direct_chest":
				c.aim = Vector2(0.05*enemy_hand,1.30)
				c.extension = 1.0
				c.speed = Human.RAPID_RATE
				if t==12:
					c.lunge = true
					c.depth = 0.96
			elif kind=="direct_outside":
				c.aim = Vector2(-0.13*enemy_hand,1.33)
				c.extension = 1.0
				c.speed = Human.RAPID_RATE
				if t==12:
					c.lunge = true
					c.depth = 0.96
			elif kind=="feint_disengage":
				if t<36:
					c.aim = Vector2(0.11*enemy_hand,1.35)
					c.extension = 0.82
					c.speed = 3.8
				elif t<50:
					c.aim = Vector2(-0.02*enemy_hand,0.96)
					c.extension = 0.84
				else:
					c.aim = Vector2(-0.14*enemy_hand,1.31)
					c.extension = 1.0
					c.speed = Human.RAPID_RATE
					if t==51:
						c.lunge = true
						c.depth = 0.98

		var d := bot.sample(i,w.b,w.a,0,180.0)
		if d.extension<0.0 or d.extension>1.0 or d.speed>Human.RAPID_RATE+1e-5:
			legal_commands = false
		if d.hand.distance_to(Human.hand_limit(d.hand))>1e-5 or d.aim!=d.aim.clamp(Human.AIM_MIN,Human.AIM_MAX) or absf(d.roll)>1.5:
			legal_commands = false
		if bot.objective=="Parry" and parry_tick<0:
			parry_tick = i
			parry_num = bot.parry_number
		if bot.objective=="Riposte":
			riposted = true

		w.step(c,d)
		if w.collision.normal_force>0.0 and w.b.w.guard.distance_to(w.collision.location)<0.45:
			forte_hits += 1
		if w.collision.guard_hit:
			bell_hits += 1
		var now_us := int(round(i*World.DT*1e6))
		if w.hits[0]>=0: box.signal_hit(0,now_us)
		if w.hits[1]>=0: box.signal_hit(1,now_us)
		if box.first>=0 and now_us-box.first>box.WINDOW:
			break
		if attacked_tick>=0 and i-attacked_tick>240:
			break

	if box.first>=0: box.decide()
	return {
		"attacked_tick": attacked_tick,
		"parry_tick": parry_tick,
		"parry_num": parry_num,
		"riposted": riposted,
		"forte_hits": forte_hits,
		"bell_hits": bell_hits,
		"legal": legal_commands,
		"score": box.score.duplicate()
	}

func run(check: Callable) -> void:
	var inside_bot := AI.new(5,22,false)
	var r_in := _run_exchange(inside_bot,-1.0,false,"direct_chest")
	check.call(bool(r_in.legal),"skilled opponent commands stay within shared human limits")
	check.call(int(r_in.parry_tick)>=int(r_in.attacked_tick)+inside_bot.delay,
			"skilled opponent never initiates a parry before visual perception latency")
	check.call(int(r_in.parry_num)==4 and (int(r_in.forte_hits)>0 or int(r_in.bell_hits)>0) and bool(r_in.riposted) and r_in.score==[0,1],
			"skilled opponent physically parries quarte and scores an opposition riposte")

	var same_hand_bot := AI.new(5,73,false)
	var r_same := _run_exchange(same_hand_bot,1.0,false,"direct_chest")
	check.call(bool(r_same.legal) and int(r_same.parry_tick)>=int(r_same.attacked_tick)+same_hand_bot.delay and r_same.score==[0,1],
			"same-hand skilled opponent parries direct chest lunge and lands single riposte")

	var outside_bot := AI.new(5,192,false)
	var r_out := _run_exchange(outside_bot,-1.0,false,"direct_outside")
	check.call(bool(r_out.legal) and int(r_out.parry_num) in [3,6] and r_out.score==[0,1],
			"skilled opponent parries direct outside attack in sixte or tierce and ripostes")

	# Verify intra-bout adaptation survives begin_exchange() while transient sensory/motor state clears.
	check.call(inside_bot.has_line_bias and inside_bot.direct_habit>0.0,"opponent records direct-attack habit within a bout")
	inside_bot.begin_exchange()
	check.call(inside_bot.objective=="Measure" and inside_bot.parry_number==0 and not inside_bot.sweep_active
			and inside_bot.history.is_empty() and inside_bot.seen.is_empty() and inside_bot.feel_history.is_empty()
			and inside_bot.c.extension==Command.GUARD_EXTENSION and inside_bot.has_line_bias,
			"begin_exchange clears parry and sensory buffers while retaining bout adaptation")

	# Verify parries remain fallible and physical: a crisp feint-disengage draws Quarte and scores
	# against both right-handed and left-handed A-rated opponents.
	var feint_same := _run_exchange(AI.new(5,175,false),1.0,false,"feint_disengage")
	var feint_opp := _run_exchange(AI.new(5,90,false),-1.0,false,"feint_disengage")
	check.call(int(feint_same.parry_num)==4 and feint_same.score==[1,0]
			and int(feint_opp.parry_num)==4 and feint_opp.score==[1,0],
			"crisp feint-disengage deceives delayed physical quarte parry and scores")
