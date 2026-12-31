extends RefCounted
## In addition to the visible skeleton, each client receives its own gait,
## arm drive and elastic state. Fixed fields only. No Variant decoding.
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const GAITS := ["ready","step","hop","lunge","lunged","recover","cross","run","brake","plant","sprint","settle"]
const MOVES := ["","lunge","fleche"]
const FEET := ["front","rear","velocity","start","origin","f0","r0","f1","r1","queued_stride"]
const MOTION := ["elapsed","duration","stride_time","step_rate","entry_rate","exit_rate","launch_speed","lunge_depth","lean","crouch","weight","lift","brake_time"]
const BALANCE := ["cycle","flight","turn_foot","turn_hips","toe_down","heel","running","trail"]
const ARM := ["recoil","recoil_velocity","last_base","base_speed"]
const WRIST := ["last_aim","last_wrist","intent_rate","offset","angle","omega","previous_rate","grip_yield","blade_load","forte_load","forte_moment"]
const SCALARS := 3*10+13+8+3*4+2*11+2*3+3*2+8
const INTERIOR := 23
const BYTES := 4+4+SCALARS*4+4*INTERIOR

static func put3(b: StreamPeerBuffer,v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)

static func get3(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(),b.get_float(),b.get_float())

static func write(b: StreamPeerBuffer,a: Athlete,ack: int) -> void:
	var w := a.w
	var load := w.load_contact
	b.put_u32(ack)
	b.put_u8(GAITS.find(a.phase))
	b.put_u8(MOVES.find(a.queued_attack))
	b.put_u8(int(a.lead)|int(a.queued_hop)<<1|int(a.checking)<<2|int(load.blocked)<<3|int(w.button.latched)<<4|int(w.beam.active)<<5|int(a.stop_requested)<<6)
	b.put_u8(load.part+1)
	for key in FEET: put3(b,a.get(key))
	for key in MOTION: b.put_float(a.get(key))
	for key in BALANCE: b.put_float(a.balance.get(key))
	for key in ARM: put3(b,w.get(key))
	for key in WRIST:
		var v: Vector2 = w.get(key)
		b.put_float(v.x)
		b.put_float(v.y)
	for v in [w.beam.bend,w.beam.velocity,w.beam.pending]:
		b.put_float(v.x)
		b.put_float(v.y)
	put3(b,load.normal)
	put3(b,load.plane)
	for f in [load.fraction,w.drive,a.load_state.value,w.button.held,w.button.last_depth,w.contact,load.sag,load.shortening]:
		b.put_float(f)
	# Local flex between the guard and point survives reconciliation.
	for curve in [w.beam.profile,w.beam.drive]:
		for i in range(1,INTERIOR+1):
			b.put_8(clampi(roundi(curve[i].x*4000.),-127,127))
			b.put_8(clampi(roundi(curve[i].y*4000.),-127,127))

static func valid(data: PackedByteArray) -> bool:
	if data.size()<BYTES: return false
	var p := data.size()-BYTES
	if data[p+4]>=GAITS.size() or data[p+5]>=MOVES.size() or data[p+6]>127 or data[p+7]>15: return false
	if data[p+4] not in [0,4] and data.decode_float(p+8+31*4)<=0.: return false
	for i in SCALARS:
		var f := data.decode_float(p+8+i*4)
		if not is_finite(f) or absf(f)>100000.: return false
	return true

static func read(b: StreamPeerBuffer,a: Athlete) -> void:
	var w := a.w
	var load := w.load_contact
	b.get_u32() # Input acknowledgement is also used to prune client history.
	a.phase = GAITS[b.get_u8()]
	a.queued_attack = MOVES[b.get_u8()]
	var flags := b.get_u8()
	a.lead = bool(flags&1)
	a.queued_hop = bool(flags&2)
	a.checking = bool(flags&4)
	load.blocked = bool(flags&8)
	w.button.latched = bool(flags&16)
	w.beam.active = bool(flags&32)
	a.stop_requested = bool(flags&64)
	load.part = b.get_u8()-1
	for key in FEET: a.set(key,get3(b))
	for key in MOTION: a.set(key,b.get_float())
	for key in BALANCE: a.balance.set(key,b.get_float())
	for key in ARM: w.set(key,get3(b))
	for key in WRIST: w.set(key,Vector2(b.get_float(),b.get_float()))
	w.beam.bend = Vector2(b.get_float(),b.get_float())
	w.beam.velocity = Vector2(b.get_float(),b.get_float())
	w.beam.pending = Vector2(b.get_float(),b.get_float())
	load.normal = get3(b)
	load.plane = get3(b)
	load.fraction = b.get_float()
	w.drive = b.get_float()
	a.load_state.value = b.get_float()
	w.button.held = b.get_float()
	w.button.last_depth = b.get_float()
	w.contact = b.get_float()
	load.sag = b.get_float()
	load.shortening = b.get_float()
	load.anchor = w.points[-1]
	for curve in [w.beam.profile,w.beam.drive]:
		for i in range(1,INTERIOR+1): curve[i] = Vector2(b.get_8(),b.get_8())*.00025
	w.initialized = true
