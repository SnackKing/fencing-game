extends Node3D

const Contact = preload("res://audio/blade_contact.gd")
var contact := Contact.new()
var clips := {}
var voice := ""
var volume := 0.65
var ambient: AudioStreamPlayer3D
func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	var voices := DisplayServer.tts_get_voices_for_language("fr")
	if voices.size(): voice = voices[0]
	clips = preload("res://audio/steel.gd").bank()
	for spec in [["tip",2950,0.04,0.6],["step",112,0.12,0.52],["lunge",87,0.19,0.41],["cross",98,0.22,0.57],["box",510,0.53,0.01],["crowd",54,3.4,1.0]]:
		clips[spec[0]] = synth(spec[1],spec[2],spec[3])
	clips.crowd.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clips.crowd.loop_end = clips.crowd.data.size()/2
	ambient = play("crowd",Vector3(0,2,-5),-25)
func synth(hz: float,duration: float,noise: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(int(duration*22050)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hz)
	var hiss := 0.0
	for i in bytes.size()/2:
		var t := i/22050.0
		var phase := TAU*hz*t
		hiss = lerpf(hiss,rng.randf_range(-1,1),0.11 if noise>=0.95 else 0.85)
		var envelope := exp(-5*t/duration) if hz!=510 else minf(1,(duration-t)*30)
		if duration>3: envelope = 1
		var waveform := 0.56*sin(phase)+0.23*sin(phase*2.73)+0.13*sin(phase*4.16)
		bytes.encode_s16(i*2,int(29000*lerpf(waveform,hiss,noise)*envelope))
	stream.data = bytes
	return stream
func play(key: String,where: Vector3,db: float,pitch := 1.0) -> AudioStreamPlayer3D:
	if not clips.has(key): return null
	var p := AudioStreamPlayer3D.new()
	p.stream = clips[key]
	p.position = where
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 3.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p
func call_ref(text: String) -> void:
	if voice and volume>0 and text in ["En garde !","Prêts ?","Allez !","Halte !"]:
		DisplayServer.tts_speak(text,voice,int(90*volume),0.92,1.2,0,true)
func play_impact(impact: Contact.Impact) -> void:
	if impact: play(impact.key,impact.location,impact.db,impact.pitch)

func update(world,dt: float,live := true) -> Contact.Impact:
	if not clips: return null
	for body in [world.a,world.b]:
		if body.footfall: play("step",body.front,-11,1.0+body.velocity.length()*0.03)
		if body.elapsed==dt and body.phase in ["lunge","cross"]: play(body.phase,body.center,-9)
	# The solver has no new events during the referee's recovery.
	var impact: Contact.Impact
	if live:
		impact = contact.sample(world.collision,dt)
		play_impact(impact)
	else:
		contact.reset()
	for i in 2:
		if world.hits[i]>=0:
			play("tip",world.a.w.tip() if i==0 else world.b.w.tip(),-7)
			play("box",Vector3(2.8,1.4,0),-9)
	return impact

func network_events(world,events: int) -> void:
	if not clips: return
	for i in 2:
		var body = world.a if i==0 else world.b
		if events&(1<<i): play("step",body.front,-10)
		if events&(4<<i):
			play("tip",body.w.tip(),-7)
			play("box",Vector3(2.8,1.4,0),-9)
		if events&(16<<i): play("cross" if events&(64<<i) else "lunge",body.center,-9)
	play_impact(Contact.decode(events>>8,world.a.w.guard.lerp(world.b.w.guard,.5)))

func shutdown() -> void:
	if voice: DisplayServer.tts_stop()
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
			child.stream = null
	clips.clear()
