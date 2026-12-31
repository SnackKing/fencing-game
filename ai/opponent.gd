extends RefCounted
const Command = preload("res://controllers/command.gd")
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const LEVELS := ["U   Novice","E   Beginner","D   Intermediate","C   Experienced","B   Advanced","A   Highly skilled"]
const STYLES := ["Attacker","Counterattacker","Technician","Absence","Distance","Opportunist"]
var rng := RandomNumberGenerator.new()
var level: int
var style: int
var delay: int
var next := 0
var history := []
var c := Command.new()
var attack_until := 0
var planned_lunge := false
var reset_until := 0
var habit := 0.0
var previous := false
var objective := "Measure"
var error := Vector2.ZERO
var pressure_samples := 0
var escape_side := 0.
var escape_until := 0
var last_margin := 0
var caution := 0
var tried_change := false

func _init(rating: int,seed_value: int,french: bool) -> void:
	level = rating
	rng.seed = seed_value
	style = rng.randi_range(0,5)
	if style==4 and not french: style = 2
	delay = [138,87,74,62,52,42][level]

func begin_exchange() -> void:
	# Keep learned habits and style. Old visual samples and motor commands expire.
	history.clear()
	tried_change = false
	c = Command.new()
	next = 0
	attack_until = 0
	planned_lunge = false
	reset_until = 0
	objective = "Measure"
	previous = false
	pressure_samples = 0
	escape_side = 0.
	escape_until = 0

func sample(tick: int,body: Athlete,other: Athlete,margin: int,seconds: float) -> Command:
	# Queue vision and the fencer's own sense of pressure together. Compare
	# the felt point displacement to the intended line, never to player input.
	if tick%4==0 or history.is_empty():
		var w := body.w
		var offset := (w.tip()-w.guard).normalized()-(w.requested-w.guard).normalized()
		var pushed := 0
		if w.contact>.5 and w.load_contact.part<0 and absf(offset.x)>.025:
			pushed = int(signf(offset.x*body.side))
		if pushed==0 or pushed*pressure_samples<0: pressure_samples = 0
		pressure_samples = clampi(pressure_samples+pushed,-6,6)
		history.append([tick,other.joints.chest,other.w.guard,other.w.tip(),other.velocity,pressure_samples,w.tip()])
	c.tick = tick
	c.fleche = false
	if not body.sprinting and body.queued_attack!="fleche": c.fleche_held = false
	c.lunge = false
	# Release the lateral input after the plant starts. A slow decision
	# interval can outlast the stride and would otherwise repeat the step.
	if objective=="Change line" and body.phase=="step": c.move.x = 0.
	if tick<next or tick-history[0][0]<delay: return c
	while history.size()>1 and tick-history[1][0]>=delay: history.pop_front()
	var obs: Array = history[0]
	if level==0:
		caution = clampi(caution+signi(last_margin-margin),0,3)
		last_margin = margin
		return novice(tick,body,obs[1],obs[3])
	next = tick+rng.randi_range(22-level*3,42-level*4)
	var chest: Vector3 = obs[1]
	var guard: Vector3 = obs[2]
	var distance := body.center.distance_to(chest)+rng.randfn(0,0.135-level*0.021)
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
	var danger: bool = obs[3].distance_to(body.joints.chest)<0.82 or obs[4].dot(body.forward)< -1.15
	if danger and not previous: habit = lerpf(habit,1,0.23)
	previous = danger
	habit *= 0.987
	var urgency := 0.18 if seconds<35 and margin<0 else 0.0
	var reach := 2.53+urgency+(0.13 if style==0 else 0.0)
	var counter := danger and (style in [1,2] or habit*level>1.5)
	var target := chest-Vector3.UP*0.135
	var line := (chest.x-body.center.x)*body.side
	c.move = Vector2.ZERO
	c.explosive = false
	c.length = rng.randf_range(0.245,0.405)
	c.hand = Vector2.ZERO
	c.wrist = Vector2.ZERO
	c.depth = clampf(distance-1.65,0.48,1.03)
	var blade: Vector3 = guard.lerp(obs[3],.5)
	var own_tip: Vector3 = obs[6]
	var across := objective=="Disengage" and (own_tip.x-blade.x)*body.side*escape_side>.10
	if try_disengage(tick,obs[5],across and own_tip.y>=blade.y):
		objective = "Disengage"
		c.extension = minf(.42,c.extension)
		# Try to clear the lower edge of the observed blade before crossing.
		# Retarget at each decision with the same latency and error as an attack.
		var below := own_tip.y<minf(guard.y,obs[3].y)-.06
		target.x = blade.x+body.side*escape_side*(.32 if below or across else -.08)
		target.y = minf(1.68,blade.y+.20) if across else clampf(minf(guard.y,obs[3].y)-.40,.55,1.05)
	elif tick<attack_until:
		objective = "Finish"
		c.extension = 1
	elif body.phase=="lunged":
		objective = "Recover"
		c.move.y = 1 if distance>2.1 else -1
		c.extension = 0.36
	elif distance<=reach and (counter or rng.randf()<0.42+0.06*level+urgency):
		objective = "Counter" if counter else "Attack"
		c.extension = 1
		c.explosive = true
		c.fleche = level>=3 and style==0 and distance>2.3 and rng.randf()<0.15
		c.fleche_held = c.fleche
		c.lunge = distance>1.89 and not c.fleche
		if level>=2 and distance>2.1 and rng.randf()<0.24: target = guard+body.forward*0.13
		attack_until = tick+rng.randi_range(102,145)
	elif danger and body.center.z*body.side<6.0 and level>=1:
		objective = "Retreat"
		c.move.y = -1
		c.explosive = true
		c.extension = 0.65
		if level>=2:
			c.hand.x = clampf((obs[3].x-body.center.x)*body.side,-0.22,0.22)
			c.wrist.x = -c.hand.x*0.7
	else:
		objective = "Measure"
		c.extension = 0.3
		c.move.y = 1 if distance>reach-0.05 else (-1 if distance<1.7 else 0)
		if level>=2: c.move.x = clampf(line,-0.25,0.25)
		if style==3: target.y -= 0.45
		if style==4: c.extension = 0.65
		if level>=3 and rng.randf()<0.25:
			target.y += 0.27
			c.extension = 0.67
	var sigma := 0.16-level*0.025
	error = error.lerp(Vector2(rng.randfn(0,sigma),rng.randfn(0,sigma)),0.72)
	c.aim = Vector2((target.x-body.center.x)*body.side,target.y)+error
	return c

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
