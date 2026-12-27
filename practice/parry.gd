extends RefCounted
## Lesson coordinates in metres, mirrored from the defender's weapon side.
## The markers are visual references only. Only the partner receives commands.
const World = preload("res://simulation/world.gd")
const Command = preload("res://controllers/command.gd")
const NAMES := ["Prime","Seconde","Tierce","Quarte","Quinte","Sixte","Septime","Octave","Neuvième"]
# French-school lines from Czajkowski's Table 1. Ninth uses the high
# across-mask variant from the player's reference. See docs/DECISIONS.md.
const TARGETS := ["High inside","Low outside","High outside","High inside","Low inside",
	"High outside","Low inside","Low outside","Mask"]
const LINES := [
	# Partner aim, guard marker, aim marker, end of sweep, measure, cue tick, coaching cue
	[Vector2(-.065,1.31),Vector2(.04,.34),Vector2(.10,.59),Vector2(-.29,.36),2.60,282,"High guard, point down across your body."],
	[Vector2(.08,.995),Vector2(-.285,0),Vector2(-.48,.73),Vector2(.08,0),2.54,295,"Take the low outside line, point down."],
	[Vector2(.15,1.35),Vector2(-.285,0),Vector2(-.23,1.65),Vector2(.08,0),2.54,295,"Carry the point up and out to the weapon side."],
	[Vector2(-.09,1.33),Vector2.ZERO,Vector2(.22,1.65),Vector2(-.32,0),2.60,295,"Close the inside line with the point high."],
	[Vector2(-.08,1.035),Vector2.ZERO,Vector2(0,.88),Vector2(-.30,0),2.58,292,"Slant the blade down across the body."],
	[Vector2(.15,1.35),Vector2(-.285,0),Vector2(-.40,1.68),Vector2(.05,0),2.54,286,"Close outside with the point above the guard."],
	[Vector2(-.055,1.075),Vector2.ZERO,Vector2(.32,.64),Vector2(-.29,0),2.60,288,"Protect the low inside line, point down."],
	[Vector2(.08,.995),Vector2(-.285,0),Vector2(-.44,.72),Vector2(.08,0),2.54,295,"Carry the low point out to the weapon side."],
	[Vector2(-.05,1.57),Vector2(.02,0),Vector2(-.78,.86),Vector2(.02,.46),2.60,270,"Lift above the mask, blade across the top."]
]
var number: int
var attack: Vector2
var start: Vector2
var aim: Vector2
var finish: Vector2
var distance: float
var cue: int
var tip: String
var pronate: bool
var clock := -1
var met := false
var turned := false
var cue_aim: Vector2
var cue_hand: Vector2
var cue_wrist: Vector2
var direction: Vector3

func _init(n: int,hand: float,speed: float) -> void:
	number = n
	var line: Array = LINES[n-1]
	var flip := Vector2(hand,1.)
	attack = line[0]*Vector2(-hand,1.)
	start = line[1]*flip
	aim = line[2]*flip
	finish = line[3]*flip
	distance = line[4]
	# Start a slower sweep earlier in the same attack.
	# Fraction of each sweep travelled before it intercepts the incoming line.
	var fraction: float = {1:.48,5:.33,7:.79}.get(n,.70)
	cue = line[5]-roundi(fraction*start.distance_to(finish)*(1./speed-1./1.5)/World.DT)
	tip = line[6]
	pronate = n in [1,2,3,5]
	direction = Vector3.UP if n==9 else Vector3.RIGHT*signf(finish.x-start.x)

func command(w: World) -> Command:
	var d := Command.new() if clock<0 else w.drills.step(World.DT)
	d.aim = attack
	if clock<=239: d.extension = .18
	if clock==122: d.move.y = 1.
	return d

func at_cue(c: Command) -> void:
	cue_aim = c.aim
	cue_hand = c.hand
	cue_wrist = c.wrist

func waiting(h) -> bool:
	# A linked stroke is explicit. Ignore a few pixels of mouse jitter
	# while leaving independent hand, point and wrist actions available.
	return clock==cue and h.sweep_delta==Vector2.ZERO and h.sweep_target==h.c.hand \
			and h.c.aim.distance_to(cue_aim)<.006 and h.c.hand.distance_to(cue_hand)<.006 \
			and h.c.wrist.distance_to(cue_wrist)<.006

func observe(w: World) -> void:
	if clock<0 or clock>=480: return
	if w.collision.normal_force>0.: met = true
	if not met: return
	# Grade the incoming point, not an exact hand position or the duration
	# of a bind. A short beat can be just as effective as sustained contact.
	var b := w.b.w
	var straight: Vector3 = b.guard+b.guard.direction_to(b.requested)*b.cfg.blade_length
	if (b.tip()-straight).dot(direction)>.035: turned = true

func correction() -> String:
	if not met: return "No blade contact. Meet the steel as the arm extends."
	if not turned: return "You met the blade. Carry the point farther off line."
	return ""
