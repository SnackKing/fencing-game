extends RefCounted
## Original mono samples built once at startup. Short, inharmonic resonances
## model two gripped blades or a hollow guard. Frequencies (Hz) and decay
## times (s) are estimates for the game.
const RATE := 48000
const BLADE := [420.,692.,1044.,1481.,2006.,2615.,3317.,4102.,4960.,5912.,6954.,8094.,9328.]
const BELL := [386.,580.,872.,1118.,1545.,1843.,2332.,2983.,3725.,4232.,5494.,6960.,8180.]

static func bank() -> Dictionary:
	return {
		"tap": make("tap",.19,407),
		"steel": make("steel",.23,919),
		"guard": make("guard",.31,233),
		"slide": make("slide",.12,827),
	}

# Add one damped mode excited at impact. The recurrence
# avoids evaluating trigonometric functions at the sample rate.
static func resonate(pcm: PackedFloat32Array,hz: float,decay: float,gain: float,offset: int) -> void:
	var omega := TAU*hz/RATE
	var loss := exp(-1./(RATE*decay))
	var feedback := 2.*loss*cos(omega)
	var current := gain*sin(omega)
	var previous := 0.
	for i in range(offset,mini(pcm.size(),offset+int(decay*RATE*6.))):
		pcm[i] += current
		var next := feedback*current-loss*loss*previous
		previous = current
		current = next

static func make(key: String,seconds: float,seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pcm := PackedFloat32Array()
	pcm.resize(roundi(seconds*RATE))
	var scrape := key=="slide"
	var bell := key=="guard"
	var light := key=="tap"
	var low := 0.
	var high := 0.
	var band := 0.
	var grain := 0.
	# Broad initial snap, then a much smaller contact as the steel rebounds.
	# For a draw along a blade, use uneven friction with a soft onset instead.
	for i in pcm.size():
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.,1.)
		high += .78*(noise-high)
		band += (.43 if scrape else .82)*(high-band)
		low += .16*(band-low)
		var env: float
		if scrape:
			grain += .015*(rng.randf()-grain)
			env = sin(PI*t/seconds)*(.17+absf(grain-.5)*8.)*(1.+.34*sin(1140.*t+3.*sin(122.*t)))
		else:
			env = .92*exp(-t/.0019)+.29*exp(-t/.008)
			if t>.0047: env += .37*exp(-(t-.0047)/.0017)
			env *= minf(1.,t/.0001)
		pcm[i] = (band-low)*env
	if scrape:
		# Intermittent catches excite the same steel as the two blades slide.
		for i in 44:
			var offset := rng.randi_range(0,pcm.size()-1)
			var gain := rng.randf_range(.035,.135)*sin(PI*offset/pcm.size())
			resonate(pcm,BLADE[rng.randi_range(2,9)],.003,gain,offset)
	else:
		# Offset the second surface by a fraction of a millisecond. The hand
		# damps the low modes and the highest overtones die out quickly.
		for surface in 2:
			var cup := bell and surface==0
			var modes: Array = BELL if cup else BLADE
			var ratio := 1. if surface==0 else rng.randf_range(1.06,1.13)
			for hz in modes:
				var f: float = hz*ratio*rng.randf_range(.98,1.02)
				var decay := (.054 if cup else .030)*rng.randf_range(.65,1.2)/(1.+f/6500.)
				var weight := minf(1.,f/(720. if cup else 1600.))/(1.+f/5200.)
				if light: weight *= .54+f/13000.
				var gain := weight*rng.randf_range(.105,.235)*(-1. if rng.randf()<.5 else 1.)
				resonate(pcm,f,decay,gain,surface*23+rng.randi_range(0,12))
	# Quiet early reflections give the attack some space in the hall.
	for tap in [[.0143,.12],[.0231,-.085],[.0417,.053]]:
		var shift := roundi(tap[0]*RATE)
		for i in range(pcm.size()-1,shift-1,-1): pcm[i] += tap[1]*pcm[i-shift]
	var peak := 0.
	for value in pcm: peak = maxf(peak,absf(value))
	var bytes := PackedByteArray()
	bytes.resize(2*pcm.size())
	for i in pcm.size():
		var fade := minf(1.,float(pcm.size()-1-i)/240.)
		bytes.encode_s16(i*2,roundi(30000.*pcm[i]*fade/peak))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
