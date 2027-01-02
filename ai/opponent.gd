extends RefCounted
const Command = preload("res://controllers/command.gd")
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const Human = preload("res://input/human.gd")
const LEVELS := ["U   Novice","E   Beginner","D   Intermediate","C   Experienced","B   Advanced","A   Highly skilled"]
const STYLES := ["Attacker","Counterattacker","Technician","Absence","Distance","Opportunist"]
const PARRY_SWEEP_SPEED := [0.95,1.05,1.32,1.44,1.54,1.65] # m/s, within Human [MIN_SWEEP_SPEED, MAX_SWEEP_SPEED]
const FEEL_DELAY := [48,32,22,17,12,9] # ticks of tactile/proprioceptive latency on own blade

var rng := RandomNumberGenerator.new()
var level: int
var style: int
var delay: int
var feel_delay: int
var next := 0
var threat_next := 0
var history := []
var seen := []
var feel_history := []
var c := Command.new()
var attack_until := 0
var planned_lunge := false
var reset_until := 0
var habit := 0.0
var direct_habit := 0.0
var line_bias := Vector2(0.0,1.28)
var has_line_bias := false
var previous := false
var objective := "Measure"
var error := Vector2.ZERO
var pressure_samples := 0
var escape_side := 0.
var escape_until := 0
var last_margin := 0
var caution := 0
var tried_change := false

# Motor interpolation state (executes chosen strokes at human hand/wrist speed without reading opponent).
var sweep_active := false
var motor_hand_speed := 1.35
var motor_aim_speed := 3.0
var goal_hand := Vector2.ZERO
var goal_aim := Command.GUARD_AIM
var goal_roll := 0.0

# Active parry & opposition riposte state.
var parry_number := 0
var parry_start := 0
var parry_until := 0
var parry_chain := 0
var parry_contacted := false
var parry_forte_base := 0.0
var parry_cooldown_until := 0
var riposte_until := 0
var riposte_extend_at := -1
var riposte_lunge_at := -1
var riposte_lunge_depth := 0.72
var posture_until := 0
var guard_hand := Vector2.ZERO
var guard_aim := Vector2(0.0,1.54)
var guard_roll := 0.18
var guard_ext := 0.40
var last_move_dir := 0

func _init(rating: int,seed_value: int,french: bool) -> void:
	level = rating
	rng.seed = seed_value
	style = rng.randi_range(0,5)
	if style==4 and not french: style = 2
	delay = [138,87,74,62,52,42][level]
	feel_delay = FEEL_DELAY[level]

func begin_exchange() -> void:
	# Keep learned habits and style. Old visual samples and motor commands expire.
	history.clear()
	seen.clear()
	feel_history.clear()
	tried_change = false
	c = Command.new()
	next = 0
	threat_next = 0
	attack_until = 0
	planned_lunge = false
	reset_until = 0
	objective = "Measure"
	previous = false
	pressure_samples = 0
	escape_side = 0.
	escape_until = 0
	sweep_active = false
	goal_hand = Vector2.ZERO
	goal_aim = Command.GUARD_AIM
	goal_roll = 0.0
	parry_number = 0
	parry_start = 0
	parry_until = 0
	parry_chain = 0
	parry_contacted = false
	parry_cooldown_until = 0
	riposte_until = 0
	riposte_extend_at = -1
	riposte_lunge_at = -1
	posture_until = 0
	last_move_dir = 0

func _apply_footwork_edges() -> Command:
	var dir := int(signf(c.move.y))
	if dir!=0 and dir!=last_move_dir:
		c.step_press = dir
	last_move_dir = dir
	return c

func _step_motor() -> void:
	if not sweep_active: return
	var dt := 1.0/240.0
	c.hand = Human.hand_limit(c.hand.move_toward(goal_hand,motor_hand_speed*dt))
	c.aim = c.aim.move_toward(goal_aim,motor_aim_speed*dt).clamp(Human.AIM_MIN,Human.AIM_MAX)
	c.roll = move_toward(c.roll,goal_roll,4.32*dt)

func _advance_perception(tick: int) -> void:
	while history.size()>1 and tick-int(history[1][0])>=delay:
		seen.append(history.pop_front())
		if seen.size()>2: seen.pop_front()
	while feel_history.size()>1 and tick-int(feel_history[1][0])>=feel_delay:
		feel_history.pop_front()

func _felt_blade_contact(tick: int) -> bool:
	if feel_history.is_empty(): return false
	var f: Array = feel_history[0]
	if tick-int(f[0])<feel_delay: return false
	# Detect sustained > 1.6 N steel deflection or forte load during an active parry sweep.
	return float(f[1])>1.6 or float(f[2])>maxf(0.16,parry_forte_base+0.06) or float(f[4])>0.024

func _observe_threat(body: Athlete,obs: Array,ref_obs: Array) -> Dictionary:
	var chest: Vector3 = obs[1]
	var opp_guard: Vector3 = obs[2]
	var opp_tip: Vector3 = obs[3]
	var opp_vel: Vector3 = obs[4]
	var own_chest: Vector3 = body.joints.chest
	var has_span := int(obs[0])>int(ref_obs[0])
	var dt_obs := maxf(1.0/240.0,float(int(obs[0])-int(ref_obs[0]))/240.0)
	var tip_vel: Vector3 = (opp_tip-Vector3(ref_obs[3]))/dt_obs
	var guard_vel: Vector3 = (opp_guard-Vector3(ref_obs[2]))/dt_obs
	var tip_ahead := (opp_tip-own_chest).dot(body.forward)
	var chest_dist := (chest-own_chest).dot(body.forward)
	var opp_reach := (opp_guard-chest).dot(-body.forward)
	var prev_reach := (Vector3(ref_obs[2])-Vector3(ref_obs[1])).dot(-body.forward)
	var reach_gain := opp_reach-prev_reach if has_span else 0.0
	var tip_closing := -tip_vel.dot(body.forward)
	var guard_closing := -guard_vel.dot(body.forward)
	var body_closing := -opp_vel.dot(body.forward)
	var arm_ext_speed := guard_closing-body_closing
	var tip_rel_closing := tip_closing-body_closing

	# Distinguish a real arm extension, lunge or flèche from ordinary walking in en garde
	# (neutral 40% guard has opp_reach ~0.60 m pistol / ~0.65 m French with blade_rise ~ +0.34 m).
	var blade_rise := opp_tip.y-opp_guard.y
	var max_ahead := 1.86 if (tip_closing>1.30 or body_closing>1.45) else 1.70
	var point_dropping_in := chest_dist<2.82 and reach_gain>0.0035 and (blade_rise<0.25 or tip_vel.y< -0.90) and tip_closing>0.42
	var extending_threat := has_span and tip_ahead<max_ahead and (point_dropping_in or ((opp_reach>0.675 or arm_ext_speed>0.30) and (tip_closing>0.55 or guard_closing>0.40)))
	var rushing_threat := has_span and tip_ahead<1.82 and body_closing>1.65
	var point_in_line_close := tip_ahead<0.78 and (opp_reach>0.675 or (blade_rise<0.22 and has_span and tip_closing>0.40))
	var active := (extending_threat or rushing_threat or point_in_line_close) and tip_ahead>-0.08

	# Project both the observed blade ray and tip velocity to the defender's forte plane (~0.54 m).
	# Clamp downward velocity extrapolation while opp_tip is still in the high line (opp_tip.y >= 1.24 m)
	# so leveling out of high guard or lunging torso drop never masquerades as a low-line thrust.
	var blade_dir := (opp_tip-opp_guard).normalized()
	var guard_to_forte := clampf((opp_guard-own_chest).dot(body.forward)-0.54,0.30,1.55)
	var ray_pt := opp_guard+blade_dir*guard_to_forte
	var t_proj := clampf((tip_ahead-0.54)/maxf(1.05,tip_closing),0.0,0.22) if has_span and tip_closing>0.25 else 0.0
	var vel_pt := opp_tip+tip_vel*t_proj
	if opp_tip.y>=1.24 and tip_vel.y<0.0:
		vel_pt.y = maxf(vel_pt.y,maxf(1.22,ray_pt.y-0.03))
	var lateral_speed := tip_vel.slide(body.forward).length() if has_span else 0.0
	var vel_w := clampf(0.50+0.14*lateral_speed,0.50,0.86) if has_span else 0.0
	var proj_tip := ray_pt.lerp(vel_pt,vel_w)
	var x_out := (proj_tip.x-own_chest.x)*body.side*body.hand
	var opp_guard_x_out := (opp_guard.x-own_chest.x)*body.side*body.hand
	var cross_x_out := lerpf(opp_guard_x_out,x_out,0.64)
	var y_h := proj_tip.y
	if absf(x_out)>0.50 or y_h<0.36 or y_h>1.90:
		active = false
	return {
		"active": active,
		"x_out": x_out,
		"cross_x_out": cross_x_out,
		"y_h": y_h,
		"raw_tip_y": opp_tip.y,
		"blade_rise": blade_rise,
		"tip_vy": tip_vel.y if has_span else 0.0,
		"tip_ahead": tip_ahead,
		"chest_dist": chest_dist,
		"tip_closing": tip_closing,
		"body_closing": body_closing,
		"arm_ext_speed": arm_ext_speed
	}

func _begin_parry(tick: int,body: Athlete,threat: Dictionary,is_counter_parry := false) -> void:
	var h := body.hand
	var line_sigma: float = [0.14,0.092,0.065,0.042,0.026,0.015][level]
	var x_est: float = float(threat.x_out)+rng.randfn(0.0,line_sigma)
	var y_est: float = float(threat.y_h)+rng.randfn(0.0,line_sigma*0.85)
	if level>=3 and has_line_bias and not is_counter_parry:
		var adapt := (0.14 if level==3 else (0.22 if level==4 else 0.28))*(1.25 if style==5 else 1.0)
		x_est = lerpf(x_est,line_bias.x,clampf(adapt*direct_habit,0.0,0.32))
		y_est = lerpf(y_est,line_bias.y,clampf(adapt*direct_habit,0.0,0.28))

	if not is_counter_parry:
		var raw_line := Vector2(clampf(float(threat.x_out),-0.35,0.35),clampf(float(threat.y_h),0.65,1.68))
		line_bias = line_bias.lerp(raw_line,0.32) if has_line_bias else raw_line
		has_line_bias = true
		if absf(float(threat.arm_ext_speed))>0.45 or float(threat.body_closing)>1.2:
			direct_habit = lerpf(direct_habit,1.0,0.22)

	var own_chest: Vector3 = body.joints.chest
	var own_guard_x := (body.w.guard.x-own_chest.x)*body.side*h
	var own_tip_x := (body.w.tip().x-own_chest.x)*body.side*h
	var blade_x := lerpf(own_guard_x,own_tip_x,0.38)
	var cross_est: float = float(threat.cross_x_out)+(x_est-float(threat.x_out))

	# Only use Neuvième when the approaching point itself stays at mask height close to the guard,
	# never on the initial +22° en garde tilt at the start of a chest or low extension.
	var know_low := level>=2 or rng.randf()<0.25
	var know_high_nine := level>=3 and float(threat.tip_ahead)<1.18 and float(threat.raw_tip_y)>=1.52 and float(threat.tip_vy)>=-0.10
	var take_outside := x_est>=0.065 or (x_est>-0.015 and cross_est>=blade_x)
	if is_counter_parry and parry_number in [4,1,7,5]: take_outside = true
	elif is_counter_parry and parry_number in [6,3,8,2]: take_outside = false
	var chosen := 4
	if know_high_nine and y_est>=1.55 and x_est<=0.12:
		chosen = 9 if (level>=4 or rng.randf()<0.65) else 4
	elif know_low and y_est<1.15 and float(threat.raw_tip_y)<1.16:
		if not take_outside:
			chosen = 5 if (level>=4 and rng.randf()<0.26) else 7
		else:
			chosen = 2 if (level>=3 and (style==0 or rng.randf()<0.38)) else 8
	else:
		if take_outside:
			chosen = 3 if (level>=3 and (style==0 or rng.randf()<0.32)) else 6
		else:
			chosen = 1 if (level>=4 and float(threat.tip_ahead)<0.96 and rng.randf()<0.20) else 4

	parry_number = chosen
	parry_start = tick
	parry_contacted = false
	parry_forte_base = float(feel_history[0][2]) if not feel_history.is_empty() else 0.0
	objective = "Parry"
	sweep_active = true
	motor_hand_speed = PARRY_SWEEP_SPEED[level]
	motor_aim_speed = motor_hand_speed*2.45

	var opp_same_side := ((Vector3(history[0][2]).x-own_chest.x)*body.side*h)>0.05
	var out_hx := 0.17 if opp_same_side else 0.11

	match chosen:
		1: # Prime (high inside, pronated, point down-across)
			goal_hand = Vector2(-0.31*h,0.34)
			goal_aim = Vector2(-0.46*h,0.60)
			goal_roll = -1.32
		2: # Seconde (low outside, pronated)
			goal_hand = Vector2(out_hx*h,-0.05)
			goal_aim = Vector2((out_hx+0.18)*h,0.68)
			goal_roll = -1.28
		3: # Tierce (high outside, pronated)
			goal_hand = Vector2(out_hx*h,-0.005)
			goal_aim = Vector2((out_hx+0.25)*h,1.60)
			goal_roll = -1.28
		4: # Quarte (high inside, supinated)
			goal_hand = Vector2(-0.32*h,-0.005)
			goal_aim = Vector2(-0.40*h,1.62)
			goal_roll = 0.46
		5: # Quinte (low inside, pronated)
			goal_hand = Vector2(-0.31*h,-0.035)
			goal_aim = Vector2(-0.48*h,0.78)
			goal_roll = -1.28
		6: # Sixte (high outside, supinated)
			goal_hand = Vector2(out_hx*h,-0.005)
			goal_aim = Vector2((out_hx+0.20)*h,1.62)
			goal_roll = 0.46
		7: # Septime (low inside, supinated)
			goal_hand = Vector2(-0.31*h,-0.055)
			goal_aim = Vector2(-0.32*h,0.62)
			goal_roll = 0.45
		8: # Octave (low outside, supinated)
			goal_hand = Vector2(out_hx*h,-0.055)
			goal_aim = Vector2((out_hx+0.18)*h,0.66)
			goal_roll = 0.45
		9: # Neuvième (high across mask)
			goal_hand = Vector2(0.02*h,0.40)
			goal_aim = Vector2(-0.38*h,1.52)
			goal_roll = 0.44

	var travel_ticks := ceili(maxf(c.hand.distance_to(goal_hand)/motor_hand_speed,c.aim.distance_to(goal_aim)/motor_aim_speed)*240.0)
	parry_until = tick+clampi(travel_ticks+6,24,58)

	# Against a true flèche sprint (> 2.65 m/s, above peak lunge torso velocity) inside close range,
	# skilled fencers counter-thrust in single-tempo opposition while leaning and angling off-line.
	if level>=3 and not is_counter_parry and float(threat.body_closing)>2.65 and float(threat.tip_ahead)<1.32:
		_begin_fleche_counter(tick,body,history[0][1],take_outside)
		return

	# Keep forte in the intercept zone in front of the guard, ready to explode into riposte.
	c.extension = clampf(body.w.extension,0.40,0.52)
	c.speed = 2.6
	c.wrist = Vector2.ZERO
	c.lunge = false
	c.fleche = false
	c.fleche_held = false
	c.lean = -1.0 if (chosen==9 or float(threat.tip_ahead)<0.95) and level>=3 else 0.0

	# Pair the parry with a compact defensive check-step when measure is closing so wide cross-body
	# parries (Quarte/Septime) have space to deflect the incoming lunge or flèche clear of the torso.
	c.move = Vector2.ZERO
	var near_end := body.center.z*body.side>5.95
	if not near_end and (float(threat.tip_ahead)<1.32 or float(threat.body_closing)>0.95 or style in [1,2,4]):
		if level>=2 or rng.randf()<0.55:
			c.move.y = -1.0
			c.step_press = -1
			c.explosive = level>=3
			c.length = 0.19 if style in [0,2] else 0.24
			if float(threat.body_closing)>2.25 and level>=3 and absf(body.center.x)<0.42:
				c.move.x = (-h*body.side)*0.65
	next = parry_until

func _begin_fleche_counter(tick: int,body: Athlete,obs_chest: Vector3,take_outside: bool) -> void:
	var h := body.hand
	objective = "Riposte"
	sweep_active = true
	motor_hand_speed = PARRY_SWEEP_SPEED[level]
	motor_aim_speed = 5.8
	c.extension = 1.0
	c.speed = Human.RAPID_RATE
	c.wrist = Vector2.ZERO
	c.lunge = false
	c.fleche = false
	c.fleche_held = false
	c.lean = -1.0
	goal_hand = Vector2((0.11 if take_outside else -0.24)*h,0.03)
	goal_roll = 0.46
	var rip_sigma_f: float = [0.13,0.095,0.068,0.045,0.026,0.014][level]
	var f_err := Vector2(rng.randfn(0.0,rip_sigma_f),rng.randfn(0.0,rip_sigma_f*0.8))
	var rel_x := (obs_chest.x-body.center.x)*body.side
	goal_aim = (Vector2(rel_x,clampf(obs_chest.y-0.10,1.20,1.35))+f_err).clamp(Human.AIM_MIN,Human.AIM_MAX)
	c.move = Vector2.ZERO
	if body.center.z*body.side<5.95:
		var lat := (-h*body.side)*0.80 if absf(body.center.x)<0.42 else 0.0
		c.move = Vector2(lat,-1.0).limit_length()
		c.step_press = -1
		c.explosive = true
		c.length = 0.28
	riposte_until = tick+rng.randi_range(44,64)
	attack_until = riposte_until
	parry_cooldown_until = riposte_until+10
	next = riposte_until

func _begin_riposte(tick: int,body: Athlete,obs: Array) -> void:
	var h := body.hand
	var chest: Vector3 = obs[1]
	var lead_t := (0.75 if level>=3 else 0.40)*float(delay)/240.0
	var est_chest: Vector3 = chest+Vector3(obs[4])*lead_t
	var chest_dist := (est_chest-Vector3(body.joints.chest)).dot(body.forward)
	var rel_cx := (est_chest.x-body.center.x)*body.side

	objective = "Riposte"
	sweep_active = true
	motor_hand_speed = PARRY_SWEEP_SPEED[level]
	motor_aim_speed = 5.4

	# Hold full opposition with the bell guard centered on the deflected blade's line
	# while preserving full forward arm extension reach onto the attacker's chest.
	var opp_same_side := ((Vector3(obs[2]).x-Vector3(body.joints.chest).x)*body.side*h)>0.05
	var opp_bias := 0.0
	match parry_number:
		4,7,5:
			goal_hand = Vector2(-0.32*h,-0.01 if parry_number==4 else -0.05)
			opp_bias = -0.04*h
		1:
			goal_hand = Vector2(-0.29*h,0.28)
			opp_bias = 0.08*h
		6,3,8,2:
			var out_rx := 0.17 if opp_same_side else 0.10
			goal_hand = Vector2(out_rx*h,-0.01 if parry_number in [6,3] else -0.05)
			opp_bias = (0.08 if opp_same_side else 0.02)*h
		9:
			goal_hand = Vector2(0.02*h,0.34)
			opp_bias = 0.06*h
		_:
			goal_hand = c.hand

	var rip_sigma: float = [0.13,0.095,0.068,0.045,0.026,0.014][level]
	var aim_err := Vector2(rng.randfn(0.0,rip_sigma),rng.randfn(0.0,rip_sigma*0.8))
	var target_h := clampf(est_chest.y-0.11,1.18,1.34)
	if parry_number in [2,7,8] and rng.randf()<0.30:
		target_h = clampf(est_chest.y-0.20,1.06,1.22)
	goal_aim = (Vector2(rel_cx+opp_bias,target_h)+aim_err).clamp(Human.AIM_MIN,Human.AIM_MAX)

	c.wrist = Vector2.ZERO
	riposte_extend_at = tick
	c.extension = 1.0
	c.speed = Human.RAPID_RATE
	c.move = Vector2.ZERO
	c.explosive = false
	c.lean = 1.0 if (parry_number in [1,2,8,9] or chest_dist>1.58) else 0.0
	riposte_lunge_at = -1

	var opp_retreating := maxf(0.0,Vector3(obs[4]).dot(body.forward))
	var need_reach := chest_dist+opp_retreating*0.16
	if need_reach>1.72 and not body.sprinting and body.phase!="lunged" and level>=2:
		if need_reach>1.82 and rng.randf()<0.65+0.06*level:
			# Queue the lunge so the arm straightens with braced opposition during the end
			# of any defensive check-step, then explodes forward arm-first on foot plant.
			c.lunge = true
			c.explosive = level>=3
			c.depth = clampf(need_reach-1.34,0.46,0.96)
		elif need_reach>1.76:
			c.step_press = 1
			c.move.y = 1.0
			c.explosive = true
			c.length = 0.28
	riposte_until = tick+rng.randi_range(68,94)
	attack_until = riposte_until
	parry_cooldown_until = riposte_until+14
	next = riposte_until

func sample(tick: int,body: Athlete,other: Athlete,margin: int,seconds: float) -> Command:
	# Queue vision and the fencer's own sense of pressure together. Compare
	# the felt point displacement to the intended line, never to player input.
	var w := body.w
	var blade_offset := (w.tip()-w.guard).normalized()-(w.requested-w.guard).normalized()
	if tick%4==0 or history.is_empty():
		var pushed := 0
		if w.contact>.5 and w.load_contact.part<0 and absf(blade_offset.x)>.025:
			pushed = int(signf(blade_offset.x*body.side))
		if pushed==0 or pushed*pressure_samples<0: pressure_samples = 0
		pressure_samples = clampi(pressure_samples+pushed,-6,6)
		history.append([tick,other.joints.chest,other.w.guard,other.w.tip(),other.velocity,pressure_samples,w.tip()])
		feel_history.append([tick,w.contact,w.forte_load.length(),w.blade_load.length(),w.recoil_velocity.length(),blade_offset.x*body.side*body.hand])

	c.tick = tick
	c.fleche = false
	if not body.sprinting and body.queued_attack!="fleche": c.fleche_held = false
	c.lunge = false
	c.step_press = 0
	# Release the lateral input after the plant starts. A slow decision
	# interval can outlast the stride and would otherwise repeat the step.
	if objective=="Change line" and body.phase=="step": c.move.x = 0.

	_step_motor()

	if tick-int(history[0][0])<delay:
		return c
	_advance_perception(tick)
	var obs: Array = history[0]
	var ref_obs: Array = seen[0] if not seen.is_empty() else obs

	if level==0:
		if tick<next: return c
		caution = clampi(caution+signi(last_margin-margin),0,3)
		last_margin = margin
		return novice(tick,body,obs[1],obs[3])

	# Active parry monitoring: complete the sweep across the line so the incoming point
	# is carried past the silhouette before turning the point back for an opposition riposte.
	if objective=="Parry":
		if tick>=parry_start+6 and _felt_blade_contact(tick):
			parry_contacted = true
		# Early in the stroke, check delayed vision for either an explosive flèche sprint
		# (which demands immediate opposition counter-extension) or a drop into the low line.
		if level>=3 and tick<=parry_start+24:
			var adj := _observe_threat(body,obs,ref_obs)
			if bool(adj.active) and float(adj.body_closing)>2.65 and float(adj.tip_ahead)<1.28:
				_begin_fleche_counter(tick,body,obs[1],parry_number in [2,3,6,8])
				return _apply_footwork_edges()
			if parry_number in [3,4,6,9] and bool(adj.active) and float(adj.raw_tip_y)<1.15 and float(adj.y_h)<1.15:
				var h := body.hand
				parry_contacted = false
				if parry_number in [4,9]:
					parry_number = 7
					goal_hand = Vector2(-0.30*h,-0.055)
					goal_aim = Vector2(-0.30*h,0.62)
					goal_roll = 0.45
				else:
					parry_number = 8 if parry_number==6 else 2
					goal_hand = Vector2(0.11*h,-0.055)
					goal_aim = Vector2(0.28*h,0.66)
					goal_roll = 0.45 if parry_number==8 else -1.28
				var extra := ceili(maxf(c.hand.distance_to(goal_hand)/motor_hand_speed,c.aim.distance_to(goal_aim)/motor_aim_speed)*240.0)
				parry_until = maxi(parry_until,tick+clampi(extra+4,18,48))
		var hand_settled := c.hand.distance_to(goal_hand)<0.045 and tick>=parry_start+16
		if parry_contacted and (hand_settled or tick>=parry_until):
			_begin_riposte(tick,body,obs)
			return _apply_footwork_edges()
		if tick<parry_until:
			return _apply_footwork_edges()
		# Hold the closed parry line while the incoming attack is still actively closing;
		# once the lunge bottoms out in front of our guard, riposte into the exposed target.
		var follow_threat := _observe_threat(body,obs,ref_obs)
		var still_closing := bool(follow_threat.active) and (float(follow_threat.tip_closing)>0.28 or float(follow_threat.body_closing)>0.35)
		if still_closing and tick<parry_start+50:
			# Only switch to a counter-parry if delayed vision shows the point disengaged to the opposite lateral line.
			var was_outside := parry_number in [2,3,6,8]
			var now_outside := float(follow_threat.x_out)>=0.08
			var line_changed := (was_outside and float(follow_threat.x_out)< -0.05) or (not was_outside and now_outside)
			if line_changed and level>=4 and parry_chain<1 and tick>=parry_until+8 and rng.randf()<(0.34 if level==5 else 0.20):
				parry_chain += 1
				_begin_parry(tick,body,follow_threat,true)
			return _apply_footwork_edges()
		parry_chain = 0
		parry_cooldown_until = tick+(16 if level>=4 else 28)
		if float(follow_threat.chest_dist)<2.10 and body.center.z*body.side<5.95:
			objective = "Retreat"
			c.move = Vector2(0.0,-1.0)
			c.explosive = level>=3
			c.length = 0.28
			c.extension = 0.44
			c.lean = 0.0
			goal_hand = Vector2(0.03*body.hand,0.0)
			goal_aim = Vector2(0.0,1.54)
			goal_roll = 0.20
			motor_hand_speed = 1.05
			motor_aim_speed = 2.2
			next = tick+rng.randi_range(16,26)
			return _apply_footwork_edges()
		objective = "Measure"

	# Mid-interval visual threat reflex: check matured delayed frames at sensory cadence
	# instead of sleeping through an incoming lunge between footwork planning ticks.
	if tick<next:
		if objective=="Riposte":
			if tick==riposte_lunge_at and not body.sprinting and body.phase!="lunged":
				c.lunge = true
				c.explosive = level>=3
				c.depth = riposte_lunge_depth
				riposte_lunge_at = -1
			elif body.phase!="ready":
				c.move = Vector2.ZERO
			return _apply_footwork_edges()
		if tick>=threat_next and tick>=parry_cooldown_until and not body.sprinting and objective in ["Measure","Retreat","Attack"]:
			threat_next = tick+(4 if level>=2 else 8)
			var can_interrupt_attack := objective!="Attack" or (level>=3 and not (body.phase in ["lunge","lunged"]) and w.extension<0.85)
			if can_interrupt_attack and not seen.is_empty():
				var urgent := _observe_threat(body,obs,ref_obs)
				if bool(urgent.active) and _should_choose_parry(urgent):
					parry_chain = 0
					_begin_parry(tick,body,urgent,false)
					return _apply_footwork_edges()
				# Skilled fencers check any in-progress forward step immediately if the opponent's extrapolated stride enters measure.
				var stepping_fwd := c.move.y>0.0 or (body.phase=="step" and not body.checking and (body.f1-body.f0).dot(body.forward)>0.0)
				var est_dist := float(urgent.chest_dist)-float(urgent.body_closing)*float(delay)/240.0
				if level>=3 and stepping_fwd and est_dist<2.74 and float(urgent.body_closing)>0.28:
					c.move.y = -1.0 if est_dist<2.58 else 0.0
					c.length = 0.22
					last_move_dir = int(signf(c.move.y))
					c.step_press = -1
					return c
		return c

	next = tick+rng.randi_range(22-level*3,42-level*4)
	threat_next = tick+(4 if level>=2 else 8)
	var chest: Vector3 = obs[1]
	var guard: Vector3 = obs[2]
	var vel_lead := (0.90 if level>=4 else (0.70 if level>=2 else 0.35))*float(delay)/240.0
	var proj_chest: Vector3 = chest+Vector3(obs[4])*vel_lead
	var distance := body.center.distance_to(proj_chest)+rng.randfn(0,0.135-level*0.021)
	if body.sprinting:
		# Decide from the same delayed sighting as an attack. Take a lane if
		# there is room, otherwise release the flèche and brake.
		var ahead := (chest-body.center).dot(body.forward)
		var lane := signf(body.center.x-chest.x)
		if lane==0.: lane = body.hand
		c.move = Vector2.ZERO
		if ahead<1.55 and absf(body.center.x-chest.x)<.44:
			if ahead<.9 or absf(body.center.x)>.39: c.fleche_held = false
			else: c.move.x = lane*body.side
		if ahead<=0.: c.fleche_held = false
		return c

	var threat := _observe_threat(body,obs,ref_obs)
	var danger: bool = bool(threat.active) or Vector3(obs[3]).distance_to(body.joints.chest)<0.82 or (float(threat.chest_dist)<2.82 and Vector3(obs[4]).dot(body.forward)< -1.25)
	if danger and not previous: habit = lerpf(habit,1,0.23)
	previous = danger
	habit *= 0.987
	direct_habit *= 0.994

	var urgency := 0.22 if seconds<35 and margin<0 else 0.0
	var reach := (2.58 if style==0 else 2.48)+urgency
	var passive_opp := not danger and absf(float(threat.body_closing))<0.15 and absf(float(threat.tip_closing))<0.25
	var active_measure := 2.54 if style==0 else (2.72 if style in [1,4] else 2.64)
	var measure_goal := (reach-0.06) if passive_opp else active_measure
	var target := chest-Vector3.UP*0.135
	var line := (chest.x-body.center.x)*body.side
	c.move = Vector2.ZERO
	c.explosive = false
	c.length = rng.randf_range(0.245,0.405)
	c.wrist = Vector2.ZERO
	c.lean = 0.0
	c.speed = 2.8
	c.depth = clampf(distance-1.65,0.48,1.03)
	var blade: Vector3 = guard.lerp(obs[3],.5)
	var own_tip: Vector3 = obs[6]
	var across := objective=="Disengage" and (own_tip.x-blade.x)*body.side*escape_side>.10

	if try_disengage(tick,obs[5],across and own_tip.y>=blade.y):
		objective = "Disengage"
		sweep_active = false
		c.hand = Vector2.ZERO
		c.extension = minf(.42,c.extension)
		# Try to clear the lower edge of the observed blade before crossing.
		# Retarget at each decision with the same latency and error as an attack.
		var below := own_tip.y<minf(guard.y,obs[3].y)-.06
		target.x = blade.x+body.side*escape_side*(.32 if below or across else -.08)
		target.y = minf(1.68,blade.y+.20) if across else clampf(minf(guard.y,obs[3].y)-.40,.55,1.05)
		var dis_sigma := 0.16-level*0.025
		error = error.lerp(Vector2(rng.randfn(0,dis_sigma),rng.randfn(0,dis_sigma)),0.72)
		c.aim = Vector2((target.x-body.center.x)*body.side,target.y)+error
		return c

	if bool(threat.active) and tick>=parry_cooldown_until and _should_choose_parry(threat):
		parry_chain = 0
		_begin_parry(tick,body,threat,false)
		return _apply_footwork_edges()

	var counter := level>=2 and danger and (style==1 or (style==2 and rng.randf()<0.22) or (habit*level>2.4 and rng.randf()<0.28))
	if tick<attack_until:
		objective = "Finish"
		c.extension = 1.0
		c.speed = Human.RAPID_RATE
		return _apply_footwork_edges()
	elif body.phase=="lunged":
		objective = "Recover"
		c.move.y = 1 if distance>2.1 else -1
		c.extension = 0.38
		sweep_active = true
		motor_hand_speed = 1.0
		motor_aim_speed = 2.0
		goal_hand = Vector2(0.03*body.hand,0.0)
		goal_aim = Vector2(line,1.54)
		goal_roll = 0.20
		return _apply_footwork_edges()
	elif distance<=reach and (counter or (not danger and rng.randf()<(0.34 if style==0 else 0.20)+0.025*level+urgency)):
		objective = "Counter" if counter else "Attack"
		c.extension = 1.0
		c.speed = Human.RAPID_RATE
		c.explosive = true
		c.fleche = not counter and level>=3 and style==0 and distance>2.3 and rng.randf()<0.15
		c.fleche_held = c.fleche
		c.lunge = not counter and distance>1.89 and not c.fleche
		if counter:
			# Stop-hit with angulated opposition toward the incoming blade rather than a flat double.
			var h := body.hand
			var opp_x := clampf(float(threat.x_out),-0.26,0.20) if bool(threat.active) else 0.04
			sweep_active = level>=2
			motor_hand_speed = PARRY_SWEEP_SPEED[level]
			motor_aim_speed = 3.6
			goal_hand = Vector2(clampf(opp_x*0.9,-0.25,0.16)*h,0.02)
			goal_roll = 0.38
			if body.center.z*body.side<5.95:
				c.move.y = -1.0
				c.length = 0.24
				c.lean = -1.0 if level>=3 else 0.0
		else:
			sweep_active = true
			motor_hand_speed = 1.15
			motor_aim_speed = 3.4
			goal_hand = Vector2(0.02*body.hand,0.0)
			goal_roll = 0.20
			if level>=2 and distance>2.1 and rng.randf()<0.24:
				target = guard+body.forward*0.13
		attack_until = tick+rng.randi_range(88,128)
		var atk_sigma := 0.145-level*0.023
		error = error.lerp(Vector2(rng.randfn(0,atk_sigma),rng.randfn(0,atk_sigma)),0.65)
		goal_aim = (Vector2((target.x-body.center.x)*body.side,target.y)+error).clamp(Human.AIM_MIN,Human.AIM_MAX)
		if not sweep_active:
			c.hand = Vector2.ZERO
			c.aim = goal_aim
		return _apply_footwork_edges()
	elif danger and body.center.z*body.side<6.0 and level>=1:
		objective = "Retreat"
		c.move.y = -1
		c.explosive = true
		c.extension = 0.48
		sweep_active = true
		motor_hand_speed = 1.15
		motor_aim_speed = 2.4
		goal_hand = Vector2(0.04*body.hand,0.0) if level>=2 else Vector2.ZERO
		goal_aim = Vector2(line-0.02*body.hand,1.38 if level>=3 else 1.50)
		goal_roll = 0.28
		return _apply_footwork_edges()
	else:
		objective = "Measure"
		var marching := level>=3 and float(threat.body_closing)>0.55
		var hold_pad := 0.26 if (level>=2 and float(threat.body_closing)>0.28) else 0.06
		var give_margin := 0.02 if marching else -0.30
		if distance>measure_goal+hold_pad:
			c.move.y = 1
			if level>=3 and distance<measure_goal+0.48:
				c.length = rng.randf_range(0.18,0.25)
		elif distance<measure_goal+give_margin and body.center.z*body.side<5.65:
			c.move.y = -1
			c.explosive = level>=4 and float(threat.body_closing)>0.95
			c.length = rng.randf_range(0.24,0.33) if marching else rng.randf_range(0.18,0.25)
		if level>=2: c.move.x = clampf(line,-0.25,0.25)
		_update_guard_posture(tick,body,line,distance)
		c.extension = guard_ext
		c.speed = 1.5
		sweep_active = true
		motor_hand_speed = 0.62
		motor_aim_speed = 1.45
		goal_hand = guard_hand
		goal_aim = guard_aim
		goal_roll = guard_roll
		return _apply_footwork_edges()

func _should_choose_parry(threat: Dictionary) -> bool:
	if level<=0: return false
	var base: float = [0.0,0.22,0.56,0.74,0.86,0.94][level]
	if style==2: base += 0.07 # Defensive technician
	elif style==1: base -= 0.07 # Counterattacker mixes angulated stop-hits with parries
	if level>=3: base += 0.06*direct_habit
	if float(threat.tip_ahead)<0.96: base += 0.05
	return rng.randf()<clampf(base,0.12,0.98)

func _update_guard_posture(tick: int,body: Athlete,line: float,distance: float) -> void:
	var h := body.hand
	var engaged := clampf((3.12-distance)/0.58,0.0,1.0)*(1.0 if level>=3 else (0.45 if level==2 else 0.0))
	if tick>=posture_until:
		posture_until = tick+rng.randi_range(135,250)
		var calm_sigma := (0.075-level*0.012)
		error = error.lerp(Vector2(rng.randfn(0.0,calm_sigma),rng.randfn(0.0,calm_sigma)),0.45)
		guard_ext = 0.38
		guard_roll = 0.24
		if style==3: # Absence of blade: relaxed low guard inviting high attacks
			guard_hand = Vector2(0.04*h,-0.05)
			guard_aim = Vector2(line+0.08*h,1.02)+error
			guard_ext = 0.34
		elif style==4: # Distance French grip: extended threatening point in Sixte
			guard_hand = Vector2(0.03*h,0.0)
			guard_aim = Vector2(line-0.02*h,1.38)+error
			guard_ext = 0.56
		elif level>=3 and rng.randf()<0.22:
			# Deliberate inside/high invitation to draw an attack onto a prepared parry line.
			var invite_inside := not (has_line_bias and line_bias.x<-0.04)
			if invite_inside:
				guard_hand = Vector2(0.05*h,0.01)
				guard_aim = Vector2(line+0.04*h,lerpf(1.54,1.44,engaged))+error
			else:
				guard_hand = Vector2(-0.12*h,0.01)
				guard_aim = Vector2(line+0.03*h,lerpf(1.52,1.42,engaged))+error
			guard_ext = lerpf(0.40,0.45,engaged)
		else:
			# Poised classic Sixte en garde covering the weapon arm and closing line in measure.
			guard_hand = Vector2(0.03*h,0.0)
			guard_aim = Vector2(line-0.02*h,lerpf(1.52,1.37,engaged))+error
			guard_ext = lerpf(0.40,0.48,engaged) if level>=2 else 0.34
	else:
		guard_aim.x = lerpf(guard_aim.x,line+error.x,0.08)
		if level>=3 and style not in [3,4]:
			guard_aim.y = lerpf(guard_aim.y,lerpf(1.52,1.37,engaged)+error.y,0.08)
			guard_ext = lerpf(guard_ext,lerpf(0.40,0.48,engaged),0.08)

func try_disengage(tick: int,pressure: int,clear: bool) -> bool:
	if objective=="Disengage":
		return tick<escape_until and not clear
	# Ignore isolated beats. A late read can still miss, or arrive after release.
	if absi(pressure)<3 or rng.randf()>.12+.06*level: return false
	escape_side = -signi(pressure)
	escape_until = tick+rng.randi_range(158,186)
	return true

# U fencers take one action at a time. Commit to the line they saw during
# preparation, so a change of distance or a disengagement can fool them.
func novice(tick: int,body: Athlete,chest: Vector3,point: Vector3) -> Command:
	next = tick+rng.randi_range(49,73)
	c.move = Vector2.ZERO
	if objective=="Prepare":
		objective = "Attack"
		c.lunge = planned_lunge
		c.extension = 1
		attack_until = tick+rng.randi_range(95,122)
		next = attack_until
		reset_until = attack_until+rng.randi_range(170,242)
		return c
	c.extension = 0.24
	# Let the point drift out of line between attempts.
	c.aim = Vector2(body.hand*0.24,1.06)
	if body.phase=="lunged":
		objective = "Recover"
		c.move.y = -1
		return c
	if tick<reset_until or body.phase!="ready":
		objective = "Regroup"
		return c
	var distance := (chest-body.center).slide(Vector3.UP).length()+rng.randfn(0,0.16)
	var reach := 2.04 if style==0 else 1.95
	objective = "Measure"
	# After conceding a single, a novice may notice an occupied line.
	# Only try one lateral step per exchange, with noisy visual judgment.
	if caution>0 and not tried_change and distance<2.9:
		tried_change = true
		var across := (body.center.x-point.x)*body.side+rng.randfn(0,.09)
		if point.y>.85 and absf(across)<.43 and rng.randf()<.49+.13*caution:
			objective = "Change line"
			c.length = rng.randf_range(.23,.32)
			c.move.x = signf(across)
			next = tick+85
			return c
	if distance>reach:
		c.length = rng.randf_range(0.255,0.36)
		c.move.y = 1
	elif rng.randf()<0.58:
		objective = "Prepare"
		c.extension = 0.56
		c.aim = Vector2((chest.x-body.center.x)*body.side+rng.randfn(0,0.21),chest.y-0.14+rng.randfn(0,0.19))
		planned_lunge = distance>1.45
		c.depth = clampf(distance-1.05,0.48,0.88)
		next = tick+rng.randi_range(90,132)
	return c
