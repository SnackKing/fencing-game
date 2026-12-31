extends RefCounted
## A single attempt. Completion marks are shared only within this course.
const World = preload("res://simulation/world.gd")
const Human = preload("res://input/human.gd")
const Command = preload("res://controllers/command.gd")
const Parry = preload("res://practice/parry.gd")
const BASIC := ["Point control","Reach and recover","Fine extension","Move the guard",
	"Sweep and center","Forearm rotation","Wrist angle","Distance","Side steps",
	"Short and quick steps","Bounce","Body movement","Lunge and recover","Flèche","Running finish"]
const ADVANCED := ["Double advance","Double retreat","Check step","Advance–lunge",
	"High feint","Disengage","Beat","Flick"] + Parry.NAMES + ["Forte pressure","Parry and riposte"]
const BLADE := ["Disengage","Beat","Flick","Forte pressure"]
var advanced: bool
var index: int
var passed: Dictionary
var lessons: Array
var title: String
var mode: int
var parry: Parry
var stage := 0
var hold := 0.
var origin: Vector3
var hand: float
var clock := 0.
var rate := 1.
const SUCCESS_DELAY := 1.25 # seconds of real time, even in slow motion
var done := false
var success_time := 0.
var failure := ""
var task := ""
var hint := ""
var result := ""
var marker := ""
var error := Vector2.ZERO
var tolerance := .03
var step_seen := false
var initial_tip: Vector3
var strike := false
var elapsed := 0.
var peak := 0.
var depth := 0.
var reply_aim := Vector2.ZERO
var feedback := ""
var increment := 0
var released_fleche := false
var pressed_center := false
var point_error := Vector2.ZERO
var hand_error := Vector2.ZERO
const POINT_WINDOW := .105 # m at the command plane
const HAND_WINDOW := .072 # m from the preparatory guard
const BLADE_SETTLE := .30
const SETTLE := .38 # s
var point_set := false
var hand_set := false
var contact_note := ""
var flick_aim := Vector2.ZERO

func _init(hard: bool,lesson := 0,marks := {}) -> void:
	advanced = hard
	lessons = ADVANCED if advanced else BASIC
	index = lesson
	title = lessons[index]
	passed = marks
	mode = World.Drills.ATTACK
	if title in BLADE: mode = World.Drills.BLADE_WORK
	if title=="High feint": mode = 2
	if title in ["Point control","Reach and recover","Fine extension"]: mode = 0

func setup(w: World,h: Human) -> void:
	hand = w.a.hand
	h.weapon_hand = hand
	var spacing := 7.0 if title=="Flèche" else 4.0
	if mode==0 and w.a.w.french: w.drills.target.center.z -= .05
	if title in Parry.NAMES or title=="Parry and riposte":
		var number := 4 if title=="Parry and riposte" else Parry.NAMES.find(title)+1
		parry = Parry.new(number,hand,h.sweep_speed)
		if hand!=w.b.hand and number in [3,6]:
			# The opposite arm enters the high outside line sooner.
			parry.cue -= roundi(.075*smoothstep(1.2,.75,h.sweep_speed)/World.DT)
		spacing = parry.distance+.36
		# Reaching across the centre line costs some forward reach.
		if hand!=w.b.hand and number in [1,4,5,7,9]: spacing -= .04
		# The last lesson also needs a reachable return with the guard
		# held across the line, even for a gradual point recovery.
		if title=="Parry and riposte" and hand==w.b.hand: spacing -= .06
		# Some lines share the same point and hand motion but have
		# opposite palm positions. Teach the palm as a starting grip.
		h.lesson_roll = -1.35 if parry.pronate else .52
	# Hold the position the player sets throughout the multi-part exercise.
	if parry or title in ["Flick","Forearm rotation"]: h.auto_center = false
	if mode==World.Drills.ATTACK or title in ["Flick","Disengage"]:
		if title=="Disengage": spacing = 2.28
		if title=="Flick":
			# Set distance from the intended half step and grip, before play.
			var mixed := w.b.hand!=hand
			var measure := 2.18 if mixed else (2.115 if w.a.w.french else 2.125)
			spacing = measure+(h.stride-.36)*.5
			flick_aim = Vector2((-.085 if mixed else -.23)*hand,1.70)
		var difference := spacing-(w.b.center-w.a.center).dot(w.a.forward)
		var shift := -w.b.forward*difference
		if parry or title=="Running finish": shift.x = -w.b.center.x
		w.b.center += shift
		w.b.front += shift
		w.b.rear += shift
		w.b.w.initialized = false
		w.b.step(partner(w),World.DT)
	origin = w.a.center
	coach(w,h)

func partner(w: World) -> Command:
	if parry: return parry.command(w)
	if mode!=World.Drills.ATTACK: return w.drills.step(World.DT)
	w.drills.time += World.DT
	var d := Command.new()
	d.tick = w.tick
	if title=="Running finish" and w.a.sprinting and w.b.center.z> -4.4:
		d.move.y = -1.
		d.length = .32
	return d

func input(action: String) -> void:
	if action=="center_hand": pressed_center = true
	if action=="more": increment = 1
	if action=="less": increment = -1
	if action in ["extend","retract"]: increment = 0

func takes_tick(h: Human) -> bool:
	if done or failure: return false
	# Pause both athletes at the opening. No movement is generated here.
	if parry and parry.waiting(h):
		return false
	if title=="Parry and riposte" and parry.clock==405 and h.c.aim.distance_to(reply_aim)<.015 and not h.down.has("extend"):
		return false
	clock += rate
	if clock<1.: return false
	clock -= 1.
	return true

func next_stage() -> void:
	stage += 1
	hold = 0.
	elapsed = 0.

func steady(ok: bool,seconds := .16) -> bool:
	hold = hold+World.DT if ok else 0.
	return hold>=seconds

func complete(message: String) -> void:
	result = message
	passed[index] = true
	done = true

func guide(label: String,delta: Vector2,radius: float) -> bool:
	marker = label
	error = delta
	tolerance = radius
	return delta.length()<=radius

func coach(w: World,h: Human) -> void:
	marker = ""
	var a := w.a
	var blade := a.w
	var c := h.c
	var advance := (a.center-origin).dot(a.forward)
	var side := a.center.x-origin.x
	var outside := "right" if hand>0 else "left"
	var inside := "left" if hand>0 else "right"
	elapsed += World.DT
	if parry:
		coach_parry(w,h)
		return
	match title:
		"Point control":
			task = "Move the mouse down to the target."
			hint = "The green ring follows your tip. Hold it over the centre."
			var diff := w.drills.target.center-blade.tip()
			if steady(guide("TIP",Vector2(diff.x,diff.y),.09) and absf(advance)<.02 and blade.extension<.55,.28):
				complete("Steady point. Extend along that line to score.")
		"Reach and recover":
			if stage==0:
				task = "Aim at the centre, then hold {extend}."
				hint = "Press the point into the disc. Keep your feet still."
				var diff := w.drills.target.center-blade.tip()
				guide("TIP",Vector2(diff.x,diff.y),.11)
				if w.hits[0]>=0 and blade.extension>.43 and c.extension>.45 and absf(advance)<.02: next_stage()
				elif blade.extension>.85: hint = "Missed? Hold {retract}, aim again and extend."
			else:
				task = "Touch scored. Hold {retract} to withdraw."
				hint = "Pull the tip clear to rearm the scoring button."
				if w.drills.target.ready and blade.extension<.27: complete("Touch registered and the point is free again.")
		"Fine extension":
			task = "One small extension with {more}." if stage==0 else "Retract one increment with {less}."
			hint = "Use the wheel for small changes in reach."
			if not h.rapid and c.speed==Human.WHEEL_RATE:
				if stage==0 and increment==1 and blade.extension>.46 and c.extension>.47:
					depth = c.extension
					next_stage()
				elif stage==1 and increment==-1 and c.extension<depth-.06 and blade.extension<depth-.055:
					complete("Small changes in distance keep the point on line.")
		"Move the guard":
			task = "{independent} to the "+outside+"."
			hint = "Move the bell toward your weapon side. Keep the aim still."
			if blade.offset.x*hand>.14 and c.aim.distance_to(Command.GUARD_AIM)<.04:
				complete("The hand moved independently of your aim.")
		"Sweep and center":
			if stage==0:
				task = "{linked} to the "+inside+"."
				hint = "Move as you press. Take the hand and point across together."
				if blade.offset.x*hand<-.16 and (c.aim.x-h.point_aim.x)*hand<-.27:
					pressed_center = false
					next_stage()
			else:
				task = "Press {center_hand} to return to guard."
				hint = "Centering removes the sweep and keeps your own aim."
				if (pressed_center or h.auto_center) and blade.offset.length()<.015 and c.aim.distance_to(h.point_aim)<.02:
					complete("The guard and linked point are centered.")
		"Forearm rotation":
			if h.auto_roll and not h.manual_roll:
				if stage==0:
					task = "Lower the point and raise your hand."
					hint = "Move the mouse down, then {independent} up. Your palm turns down automatically."
					guide("POINT",Vector2(0,1.)-c.aim,.15)
					if c.aim.y<1.16: guide("HAND",Vector2(0,.24)-c.hand,.075)
				else:
					task = "{independent} down and "+inside+"."
					hint = "Lift the point with the mouse. Your palm opens as you move inside."
					guide("HAND",Vector2(-.24*hand,0)-c.hand,.07)
			else:
				task = "Hold {pronate} to turn your palm down." if stage==0 else "Hold {supinate} to turn your palm up."
				hint = "Release the key to keep the rotation."
			var roll := blade.roll*hand
			if stage==0 and roll<-.85: next_stage()
			if stage==1 and roll>.38: complete("Palm down is pronation. Palm up is supination.")
		"Wrist angle":
			task = "Hold {wrist} and move the mouse down."
			hint = "Angle the blade at the wrist. Leave the hand in place."
			if c.wrist.y<-.15 and blade.offset.length()<.04 and blade.axis.y<.22:
				complete("Wrist angulation changes the point without a sweep.")
		"Distance","Side steps":
			var lateral := title=="Side steps"
			var travel := side if lateral else advance
			if stage==0:
				task = "Tap {right} to step right." if lateral else "Tap {forward} once to advance."
				hint = "Release the key and let both feet land."
				if a.phase=="ready" and a.footfall and travel>.12:
					depth = travel
					next_stage()
			else:
				task = "Tap {left} to step back left." if lateral else "Tap {back} to retreat."
				hint = "Return to where you started. Use single taps."
				if a.phase=="ready" and absf(travel)<.06: complete("Back in balance at the starting distance.")
		"Short and quick steps":
			if stage==0:
				task = "Hold {short} and tap {forward} for a short step."
				hint = "Let both feet settle at half your normal stride."
				if a.phase=="ready" and a.footfall:
					if absf(advance-.5*h.stride)<.015: next_stage()
					else: failure = "Hold the short-step key before moving."
			else:
				task = "Release {short}. Hold {quick} and tap {back}."
				hint = "Make one quick, full-length retreat."
				if a.phase=="ready" and a.footfall:
					if absf(advance+.5*h.stride)<.015 and a.duration<.23*sqrt(h.stride/.36):
						complete("You changed both the length and speed of your step.")
					else: failure = "Use a full retreat with the speed modifier."
		"Body movement":
			hint = "Keep the feet planted. Release each key before the next."
			if a.center.distance_to(origin)>.03:
				failure = "Use the upper body alone for this drill."
			elif stage==0:
				task = "Hold {lean} to lean into reach."
				if a.lean>.17: next_stage()
			elif stage==1:
				task = "Hold {away} to pull the torso away."
				if a.lean<-.17: next_stage()
			elif stage==2:
				task = "Hold {duck} to duck under a high line."
				if a.crouch>.24: next_stage()
			else:
				task = "Release to come back to guard."
				if a.crouch<.02 and absf(a.lean)<.02:
					complete("You changed reach and height without moving your feet.")
		"Bounce":
			task = "Tap {bounce} to bounce in place."
			hint = "Keep the direction keys up. Land back in guard."
			if a.phase=="hop" and a.lift>.012: step_seen = true
			if step_seen and a.phase=="ready" and a.center.distance_to(origin)<.05:
				complete("A low rebound keeps both directions available.")
		"Lunge and recover":
			if stage==0:
				task = "Tap {lunge} and let the front foot land."
				hint = "The lunge moves your feet. You control the arm separately."
				if a.phase=="lunged": next_stage()
			else:
				task = "Tap {back} to recover backward."
				hint = "Push back from the front leg and settle into guard."
				if a.phase=="ready" and absf(advance)<.06: complete("Lunge and recovery complete.")
		"Flèche":
			if w.hits[0]>=0 and (step_seen or a.sprinting):
				complete("You scored during the flèche.")
				return
			task = "Extend with {extend}, then hold {fleche}."
			hint = "Keep holding through the crossover and the first running step."
			if a.phase=="cross" and blade.extension>.65: step_seen = true
			if a.sprinting and h.c.fleche_held and not a.stop_requested and advance>1.35:
				stage = 1
				task = "Release {fleche} to brake."
				hint = "Let your feet settle back into guard."
			if (a.sprinting or a.recovering_run) and not h.c.fleche_held: released_fleche = true
			if released_fleche or a.recovering_run:
				task = "Regain your balance."
				hint = "You can still defend with your blade while braking."
				if not step_seen: failure = "Extend before the crossing step."
				elif stage!=1 or not released_fleche: failure = "Hold {fleche} until the release cue."
			if stage==1 and a.phase=="ready" and released_fleche and step_seen:
				complete("You carried the attack through and recovered on balance.")
		"Running finish":
			task = "Hold {fleche} to chase the retreating coach."
			hint = "Aim at the jacket and extend, or use {left} / {right} to pass in a clear lane."
			if a.sprinting: step_seen = true
			if step_seen and w.hits[0]>=0: complete("Your point landed during the attack.")
			elif step_seen and w.hits[1]>=0: failure = "The coach scored first. Close the line as you attack."
			elif a.center.z<w.b.center.z-.28 and step_seen and absf(a.center.x-w.b.center.x)>.34:
				complete("You passed the coach with room to spare.")
			elif step_seen and (not a.sprinting or absf(a.center.x)>.76):
				failure = "Keep running. Aim for the jacket or choose a clear passing lane."
		"High feint":
			# A threat is a short extension at the mask. Change lines without
			# drawing back, then score with the normal switch on the torso.
			if w.hits[0]>=0:
				if stage==2 and blade.load_contact.part==6 and blade.extension>.72:
					complete("You threatened the mask and scored on the jacket.")
				else: failure = "The first move is a fake. Stop in the green band, then aim down."
			elif a.center.distance_to(origin)>.03:
				failure = "Leave your feet still. Use only the point and arm."
			elif stage==0:
				task = "1 / Fake a touch to the mask."
				hint = "Draw a high parry. Use {more} 2 or 3 times and stop in the green band."
				var high := blade.tip().y>1.46 and absf(blade.tip().x)<.16
				if not high: hint = "Aim at the circle on the mask before extending."
				elif blade.extension>.80: hint = "Too far. Tap {less} to bring your arm back into the green band."
				if steady(high and blade.extension>=.53 and blade.extension<=.80,.12): next_stage()
			elif blade.extension<.46:
				stage = 0
				hold = 0.
			elif stage==1:
				task = "2 / Drop your point to the jacket."
				hint = "A high threat can draw a parry. Keep your arm out and aim below it."
				if guide("JACKET",Vector2(0,1.18)-c.aim,.135): next_stage()
			else:
				task = "3 / Finish the touch on the jacket."
				hint = "Hold {extend} to straighten the arm. Keep the point on the chest."
				guide("JACKET",Vector2(0,1.18)-c.aim,.135)
		"Double advance","Double retreat","Check step","Advance–lunge":
			tempo(a,c,advance,h.stride)
		"Disengage","Beat","Flick","Forte pressure":
			blade_work(w,h,advance,inside)

func tempo(a,c: Command,advance: float,stride: float) -> void:
	rate = .5
	if title in ["Double advance","Double retreat"]:
		var direction := 1 if title=="Double advance" else -1
		var key := "{forward}" if direction>0 else "{back}"
		task = "Tap "+key+" twice before the first step lands."
		hint = "Two distinct taps. Release after the second push."
		if a.phase=="step" and c.step_press==direction and direction*a.queued_stride.dot(a.forward)>0:
			step_seen = true
		if a.phase=="ready" and a.footfall:
			if step_seen and direction*advance>1.8*stride: complete("Two steps linked in one tempo.")
			elif not step_seen: failure = "Tap again while the first step is still moving."
	elif title=="Check step":
		task = "Tap {forward}, then {back} while moving."
		hint = "Reverse before the foot lands. Release both keys."
		if a.phase=="step" and a.checking and advance>.02: step_seen = true
		if a.phase=="ready" and a.footfall:
			if step_seen and absf(advance)<.03: complete("You checked the advance and regained your distance.")
			else: failure = "Reverse the step just as your stance opens."
	else:
		task = "Tap {forward}. Extend and tap {lunge} mid-step."
		hint = "Hold {extend} through the landing. Keep it one action."
		if a.phase=="step" and a.queued_attack=="lunge" and a.lead: step_seen = true
		if a.phase=="lunged":
			if step_seen and a.w.extension>.85 and advance>stride:
				complete("The advance flowed directly into an extended lunge.")
			else: failure = "Start extending and launch before the advance ends."
		elif a.footfall and not step_seen: failure = "Tap the lunge key before your feet come together."

func blade_work(w: World,h: Human,advance: float,inside: String) -> void:
	var a := w.a.w
	var b := w.b.w
	var c := h.c
	if title=="Disengage":
		# Compare the point against the opposing blade at the point's depth.
		var t := inverse_lerp(b.guard.z,b.tip().z,a.tip().z)
		var gap := a.tip()-b.guard.lerp(b.tip(),t)
		var x := gap.x*hand
		if t<0. or t>1. or absf(advance)>.05:
			failure = "Keep your feet planted and the blades overlapping."
		elif stage>0 and (w.collision.normal_force>0. or w.collision.guard_hit):
			failure = "You touched steel. Dip lower before crossing."
		elif stage==0:
			task = "Lower the point under their blade."
			hint = "Move the mouse down. Keep the hand quiet."
			if steady(gap.y<-.115 and x>.05,.08): next_stage()
		elif stage==1:
			task = "Pass underneath to the "+inside+"."
			hint = "Trace the bottom of a small U with the tip."
			if gap.y>-.025: stage = 0
			elif steady(x<-.10,.08): next_stage()
		else:
			task = "Lift the point on the far side."
			hint = "Finish above the blade without touching it."
			if x>-.02: stage = 0
			elif gap.y>.06: complete("Clean change of line underneath the blade.")
	elif title=="Forte pressure":
		if stage==0:
			task = "Lower the point to blade height."
			hint = "Bring your strong half into line with their weak half."
			if steady(guide("AIM",Vector2(0,1.258)-c.aim,.020),BLADE_SETTLE): next_stage()
		else:
			task = "Press slowly to the "+inside+" and hold."
			hint = "Keep contact on the half nearest your guard."
			guide("PRESS",Vector2(-.255*hand,1.258)-c.aim,.046)
			var contact := w.collision.normal_force>.05 and w.collision.distance_from_guard<=.45
			if contact and c.aim.x*hand<-.13 and not w.collision.guard_hit:
				hold += World.DT
				elapsed = 0.
			elif elapsed>.04: hold = 0.
			if hold>.18: complete("You maintained blade pressure with the forte.")
	elif title=="Beat":
		if stage==0:
			task = "Lower the point to blade height."
			hint = feedback if feedback else "Use the mouse alone. Settle the dot in the ring."
			if steady(guide("AIM",Vector2(0,1.258)-c.aim,.020),BLADE_SETTLE):
				initial_tip = b.tip()
				next_stage()
		else:
			rate = .25
			task = "Beat "+inside+" with a sharp mouse stroke."
			hint = "Strike their blade, then stop. Watch their point jump."
			guide("STROKE",Vector2(-.26*hand,1.258)-c.aim,.055)
			if not strike:
				initial_tip = b.tip()
				if c.aim.x*hand<-.045:
					strike = true
					elapsed = 0.
			if strike:
				peak = maxf(peak,w.collision.normal_force)
				if w.collision.guard_hit: failure = "Strike the blade clear of the bell."
				elif peak>6. and (initial_tip.x-b.tip().x)*hand>.016 and c.aim.x*hand<-.12:
					complete("A sharp impact displaced their point off line.")
				elif elapsed>.4:
					feedback = "Try again. Return to the ring, then sweep faster."
					stage = 0
					rate = 1.
					peak = 0.
					hold = 0.
					strike = false
	else:
		var high := flick_aim
		var raised := Vector2(0,.23)
		if stage==0:
			task = "Aim above the weapon forearm."
			hint = "Move the mouse slightly up and "+inside+"."
			if steady(guide("AIM",high-c.aim,.045)): next_stage()
		elif stage==1:
			task = "{independent} up to lift the bell."
			hint = "Leave the point high. Release both controls once set."
			if steady(guide("HAND",raised-a.offset,.045)): next_stage()
		elif stage==2:
			task = "Hold {short} and tap {forward} once."
			hint = "Take one short step to bring the arm into reach."
			if w.a.phase=="ready" and w.a.footfall:
				if absf(advance-.5*h.stride)<.015: next_stage()
				else: failure = "Take a single half step. Hold {short} first."
		elif stage==3:
			task = "Hold {extend} to reach over the bell."
			hint = "Let your arm straighten before the snap."
			if steady(a.extension>.96,.23): next_stage()
		elif stage==5:
			task = "Lift your point to try the snap again."
			hint = feedback
			if a.extension<=.94: hint = "Use {extend} to straighten the arm again."
			if steady(guide("AIM",high-c.aim,.032) and a.extension>.94 and a.load_contact.part<0,.4):
				stage = 4
				peak = 0.
				strike = false
		else:
			rate = .16
			task = "Snap the mouse down and stop sharply."
			hint = "Let the flexible tip whip onto the forearm."
			guide("SNAP",high-Vector2(0,.35 if a.french else .34)-c.aim,.045)
			if not strike and c.aim.y<1.64:
				strike = true
				elapsed = 0.
			if strike:
				peak = maxf(peak,a.tip().distance_to(a.old[-1])/World.DT)
				if w.collision.guard_hit or w.collision.normal_force>0.:
					feedback = "Hit the bell. Start above the guard." if w.collision.guard_hit else "Blade contact. Raise your point above the steel."
					next_stage()
				elif w.hits[0]>=0:
					var normal := a.load_contact.normal
					# The bent end must drive appreciably more into the sleeve
					# than a straight continuation of the grip would.
					var curl := (a.axis-a.free_tangent).dot(normal)
					if a.load_contact.part==10 and -a.free_tangent.dot(normal)>.15 and curl>.18 and peak>2.:
						complete("Bent tip scored on the forearm beyond the bell.")
					else:
						feedback = "You hit a different target. Aim for the sleeve behind the bell." if a.load_contact.part!=10 else "You reached the sleeve. Stop the snap faster to bend the tip."
						next_stage()
				elif elapsed>.36:
					if absf(c.aim.x-high.x)>.02:
						var way := "left" if c.aim.x>high.x else "right"
						feedback = "Bring the point a little "+way+". Snap straight down."
					elif c.aim.y>1.415: feedback = "Snap farther down."
					elif c.aim.y<1.28: feedback = "Shorten the snap. Stop when the dot reaches the ring."
					else: feedback = "Snap faster and stop over the forearm."
					next_stage()
			if stage==5: rate = 1.
		if stage>2 and absf(advance-.5*h.stride)>.04:
			failure = "Too far away. Take one short step first." if advance<.5*h.stride else "Too close. Hold {short} before stepping."

func coach_parry(w: World,h: Human) -> void:
	var p := parry
	var a := w.a.w
	var c := h.c
	var way := "up" if p.number==9 else ("right" if p.direction.x>0 else "left")
	hint = p.tip
	if p.clock<0:
		if w.a.center.distance_to(origin)>.03 or absf(a.extension-.4)>.055:
			failure = "Stay in guard. Leave the arm bent and feet still."
			return
		# Let the player set the pieces in any order. Neither the guard nor
		# the point is snapped to the guide.
		point_error = p.aim-c.aim
		hand_error = p.start-c.hand
		# A small exit margin prevents switching the instruction back
		# and forth as the hand settles at the edge of a guide.
		point_set = point_error.length()<=POINT_WINDOW*(1.2 if point_set else 1.)
		hand_set = hand_error.length()<=HAND_WINDOW*(1.2 if hand_set else 1.)
		var rolled := a.roll*hand<-.98 if p.pronate else a.roll*hand>.28
		if not rolled and (not h.auto_roll or h.manual_roll):
			task = "Hold {pronate} to turn the palm down." if p.pronate else "Hold {supinate} to turn the palm up."
			hold = 0.
		elif not point_set:
			task = "Move the mouse to set the point."
			hint = "Move the gold dot into the Point circle. "+p.tip
			hold = 0.
		elif not hand_set:
			task = "{independent} to set the guard."
			hint = "Follow the Hand circle. The point stays where you put it."
			hold = 0.
		else:
			task = "Hold steady for the attack."
			hint = "At the pause, sweep "+way+" with {linked}."
			if steady(rolled and a.offset.distance_to(c.hand)<.035,SETTLE):
				p.clock = 0
				w.drills.time = 0.
		return
	p.observe(w)
	var contact := w.drills
	if contact.blade_distance>=0:
		contact_note = "First contact   %d cm from guard     /     %d ms total"%[roundi(contact.blade_distance*100),roundi(contact.blade_time*1000)]
	p.clock += 1
	if p.clock==p.cue: p.at_cue(c)
	if w.hits[1]>=0:
		if not p.met: failure = "No contact. Start the sweep as the arm comes forward."
		elif contact.blade_distance>.55: failure = "Caught near your tip. Move your guard across the line sooner."
		elif contact.release_to_hit>.04: failure = "Pressure broke before the hit. Keep your guard across the line."
		else: failure = "Their point got through. Carry it farther off line."
	elif title=="Parry and riposte" and p.clock>=405:
		if p.clock==405:
			failure = p.correction()
			reply_aim = c.aim
		rate = .2
		task = "Return the point and hold {extend}."
		hint = "Keep the guard inside. Move the point smoothly to the mask as you extend."
		guide("RIPOSTE",Vector2(0,1.30)-c.aim,.08)
		if w.hits[0]>=0 and a.extension>.56 and not failure:
			complete("Quarte closed the line and your riposte scored first.")
		elif p.clock>=540 and not failure: failure = "Parry made. Return your point and extend sooner to score."
	elif w.hits[0]>=0 or w.a.center.distance_to(origin)>.04:
		failure = "Stay in place. Defend with the blade alone."
	elif p.clock<p.cue:
		task = "Watch the attack. Wait for the pause."
		hint = p.TARGETS[p.number-1]+" attack. Sweep "+way+" with {linked}."
		marker = ""
	elif p.clock<=384:
		rate = .33
		task = "Sweep "+way+" with {linked}."
		hint = "Hold after contact. "+p.tip
		guide("SWEEP",p.finish-h.sweep_target,.058)
	else:
		rate = 1.
		task = "Point deflected. Hold the line." if p.turned else "Carry their point clear."
		hint = p.tip
		if title=="Parry and riposte": hint = "Prepare to return the point with the mouse."
		if p.clock>=553:
			failure = p.correction()
			if not failure: complete("Your blade turned the attack clear. No touch conceded.")
