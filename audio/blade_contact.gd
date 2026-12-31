extends RefCounted
## Convert actual solver contacts into distinct onsets. Separation times,
## loudness and pitch curves are audio design estimates.
const Blades = preload("res://simulation/collision/blades.gd")

class Impact:
	var key: String
	var location: Vector3
	var db: float
	var pitch: float

# Six spare bits in the scoring lights byte carry the confirmed contact.
# Zero means silence, the other codes carry a family and 11 loudness steps.
const TYPES := ["tap","steel","slide","guard"]
static func encode(cue: Impact) -> int:
	return 1+11*TYPES.find(cue.key)+clampi(roundi((cue.db+24.)*.5),0,10)

static func decode(code: int,position: Vector3) -> Impact:
	if code<1 or code>44: return null
	var cue := Impact.new()
	cue.key = TYPES[floori((code-1)/11.)]
	cue.location = position
	cue.db = -24.+2.*((code-1)%11)
	cue.pitch = 1.
	if cue.key=="slide": cue.pitch = .81+.32*clampf((cue.db+24.)/10.,0.,1.)
	elif cue.key!="guard": cue.pitch = .96+.09*pow(clampf((cue.db+21.)/17.,0.,1.),2.)
	return cue

var blade_gap := 1.
var guard_gap := 1.
var since_strike := 1.
var since_scrape := 1.
var previous_speed := 0.
var rng := RandomNumberGenerator.new()

func reset() -> void:
	blade_gap = 1.
	guard_gap = 1.
	since_strike = 1.
	since_scrape = 1.
	previous_speed = 0.

func sample(contact: Blades,dt: float) -> Impact:
	var force := contact.normal_force
	var speed := contact.closing_speed
	var slip := contact.sliding
	var on_blade := force>.35
	var on_guard := contact.guard_hit and contact.guard_force>.35
	# A beat can break a bind without a long separation. Do not count the
	# alternating contacts of the vibrating blade as a series of new beats.
	var surge := speed>1.1 and speed>previous_speed+1. and force>9. and since_strike>.09
	var strike := on_blade and (blade_gap>=.03 or surge)
	var bell := on_guard and guard_gap>=.04
	previous_speed = speed if on_blade else previous_speed*exp(-dt/.035)
	blade_gap = 0. if on_blade else blade_gap+dt
	guard_gap = 0. if on_guard else guard_gap+dt
	since_strike += dt
	since_scrape += dt
	var key := ""
	var level := 0.
	var position := contact.location
	var pitch := 1.
	if bell and since_strike>=.026:
		key = "guard"
		position = contact.guard_location
		level = -17.+12.*sqrt(minf(1.,contact.guard_force/28.))
	elif strike and since_strike>=.026 and (speed>.22 or force>4. or slip<.6):
		# Even a fast sliding motion has a sharp attack when it closes hard.
		var energy := clampf(.6*speed/2.4+.4*force/30.,0.,1.)
		key = "steel" if energy>.23 else "tap"
		level = -21.+17.*sqrt(energy)
		pitch = .96+.09*energy
	elif on_blade and slip>.6 and since_strike>.045 and since_scrape>.092:
		key = "slide"
		level = -24.+10.*minf(1.,slip/3.)
		pitch = .81+.32*minf(1.,slip/3.)
	else:
		return null
	if key=="slide": since_scrape = 0.
	else: since_strike = 0.
	var cue := Impact.new()
	cue.key = key
	cue.location = position
	cue.db = level
	cue.pitch = pitch*rng.randf_range(.94,1.06)
	return cue
