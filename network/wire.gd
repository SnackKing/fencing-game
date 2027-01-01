extends RefCounted
## Explicit, bounded packets. Only the referee's machine can send poses.
## No object or Variant deserialization on either side of the connection.
const Command = preload("res://controllers/command.gd")
const Human = preload("res://input/human.gd")
const World = preload("res://simulation/world.gd")
const Referee = preload("res://referee/director.gd")
const Resume = preload("res://network/resume_state.gd")
const Kit = preload("res://core/kit.gd")
const VERSION := 10
const INTRO_BYTES := 11
const LOBBY_BYTES := 21
enum { CREATE=1, JOIN, LOBBY, READY, START, LOADED, INPUT, FRAME, ERROR, LEAVE, SKIP, PING, PONG, LATENCY, BUNDLE, PACKED, SIGNAL, REMATCH, SOCKS }
const PHASES := ["Salute","Guard","Ready","Fence","Halt","Decision","Walk","Break","Final salute","Finished"]
const JOINTS := ["hip","chest","head","shoulder","elbow","hand","mask","free","off","off_elbow",
		"fingers","fhip","fknee","fankle","ftoe","bhip","bknee","bankle","btoe"]
const RELIABLE := ENetPacketPeer.FLAG_RELIABLE
const BUFFER := 2 # 8.33 ms for both seats
const REDUNDANCY := 6
const MAX_STATE := 4608
const INPUT_BYTES := 1+4+4+2+14*4+4
const SPANS := 24
const BODY_BYTES := (19+SPANS+1+4+1)*6+8*2

static func make_world(a: int,b: int) -> World:
	return World.new(-1,-1. if a&1 else 1.,bool(a&2),-1. if b&1 else 1.,bool(b&2))

static func intro(kind: int,gear: int,room: int,appearance := Kit.EMPTY,points := 0,rated := true,placements := 0) -> PackedByteArray:
	var data := PackedByteArray([kind,VERSION,gear,0,0,0,0,int(rated),0,0,placements])
	data.encode_u32(3,room)
	data.encode_u16(8,points)
	# The optional SOCKS message follows on the same ordered channel.
	# Older NET 10 rooms ignore it and still accept the original outfit.
	data.append_array(Kit.encode(appearance,false))
	return data

static func vote(roster: int,value: bool) -> PackedByteArray:
	var data := PackedByteArray([READY,int(value),0,0,0,0])
	data.encode_u32(2,roster)
	return data

static func input(c: Command,seq: int,serial: int,at := 0) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_u8(INPUT)
	buf.put_u32(seq)
	buf.put_u32(serial)
	var flags := int(c.initiated)|(int(c.lunge)<<1)|(int(c.fleche)<<2)|(int(c.explosive)<<3)
	flags |= (int(c.bounce)<<4)|(int(c.bounce_press)<<5)|(int(c.duck)<<6)|((c.step_press+1)<<7)
	flags |= int(c.fleche_held)<<9
	buf.put_u16(flags)
	for f in [c.aim.x,c.aim.y,c.hand.x,c.hand.y,c.wrist.x,c.wrist.y,c.roll,c.extension,c.speed,
			c.move.x,c.move.y,c.length,c.depth,c.lean]:
		buf.put_float(f)
	buf.put_u32(at)
	return buf.data_array

static func read_input(data: PackedByteArray) -> Command:
	if data.size()!=INPUT_BYTES or data[0]!=INPUT: return null
	var buf := StreamPeerBuffer.new()
	buf.data_array = data
	buf.seek(9)
	var flags := buf.get_u16()
	if flags>>10 or ((flags>>7)&3)>2: return null
	var c := Command.new()
	c.initiated = bool(flags&1)
	c.lunge = bool(flags&2)
	c.fleche = bool(flags&4)
	c.explosive = bool(flags&8)
	c.bounce = bool(flags&16)
	c.bounce_press = bool(flags&32)
	c.duck = bool(flags&64)
	c.step_press = ((flags>>7)&3)-1
	c.fleche_held = bool(flags&512)
	c.aim = Vector2(buf.get_float(),buf.get_float())
	c.hand = Vector2(buf.get_float(),buf.get_float())
	c.wrist = Vector2(buf.get_float(),buf.get_float())
	c.roll = buf.get_float()
	c.extension = buf.get_float()
	c.speed = buf.get_float()
	c.move = Vector2(buf.get_float(),buf.get_float())
	c.length = buf.get_float()
	c.depth = buf.get_float()
	c.lean = buf.get_float()
	c.tick = buf.get_u32()
	if not c.aim.is_finite() or not c.hand.is_finite() or not c.wrist.is_finite() or not c.move.is_finite(): return null
	for f in [c.roll,c.extension,c.speed,c.length,c.depth,c.lean]:
		if not is_finite(f): return null
	c.aim = c.aim.clamp(Human.AIM_MIN,Human.AIM_MAX)
	c.hand = Human.hand_limit(c.hand)
	c.wrist = c.wrist.limit_length(.55)
	c.roll = clampf(c.roll,-1.5,1.5)
	c.extension = clampf(c.extension,0.,1.)
	c.speed = clampf(c.speed,0.,Human.RAPID_RATE)
	c.move = c.move.limit_length()
	c.length = clampf(c.length,.10,.50)
	c.depth = clampf(c.depth,.42,1.03)
	c.lean = clampf(c.lean,-1.,1.)
	return c

# Newest six tick samples travel together, oldest first. A reliable
# duplicate of an action can arrive after the recovery copy.
static func bundle(samples: Array[PackedByteArray]) -> PackedByteArray:
	var data := PackedByteArray([BUNDLE])
	for sample in samples: data.append_array(sample)
	return data

static func pack(data: PackedByteArray) -> PackedByteArray:
	if data.size()<1100: return data
	var compressed := data.compress(FileAccess.COMPRESSION_FASTLZ)
	if compressed.size()+3>=data.size(): return data
	var packet := PackedByteArray([PACKED,0,0])
	packet.encode_u16(1,data.size())
	packet.append_array(compressed)
	return packet

static func unpack(data: PackedByteArray) -> PackedByteArray:
	if data.size()<4 or data.size()>MAX_STATE: return PackedByteArray()
	var size := data.decode_u16(1)
	if size<32 or size>MAX_STATE: return PackedByteArray()
	var frame_data := data.slice(3).decompress(size,FileAccess.COMPRESSION_FASTLZ)
	if frame_data.size()!=size or frame_data[0]!=FRAME: return PackedByteArray()
	return frame_data

# Half-millimetre positions keep two complete poses below one datagram.
static func put_vec(buf: StreamPeerBuffer,v: Vector3) -> void:
	buf.put_16(roundi(v.x*2000.))
	buf.put_16(roundi(v.y*2000.))
	buf.put_16(roundi(v.z*2000.))

static func get_vec(buf: StreamPeerBuffer) -> Vector3:
	return Vector3(buf.get_16(),buf.get_16(),buf.get_16())*.0005

static func put_body(buf: StreamPeerBuffer,body: World.Athlete) -> void:
	var b := body.balance
	var w := body.w
	put_vec(buf,body.center)
	for key in JOINTS: put_vec(buf,body.joints[key])
	for point in w.points: put_vec(buf,point)
	for v in [b.hand_basis.x,b.hand_basis.y,w.right,w.up]: put_vec(buf,v)
	for f in [b.drive,b.breath,b.sway,b.lunge,b.drop,w.extension,w.roll,w.button.travel*100.]:
		buf.put_16(roundi(f*10000.))

static func axes(buf: StreamPeerBuffer) -> Basis:
	var x := get_vec(buf)
	var y := get_vec(buf)
	if x.cross(y).length_squared()<.5: return Basis.IDENTITY
	return Basis(x,y,x.cross(y)).orthonormalized()

static func get_body(buf: StreamPeerBuffer,body: World.Athlete) -> void:
	var b := body.balance
	var w := body.w
	body.center = get_vec(buf)
	for key in JOINTS: body.joints[key] = get_vec(buf)
	for i in SPANS+1: w.points[i] = get_vec(buf)
	b.hand_basis = axes(buf).scaled_local(Vector3(1,1,body.hand))
	var basis := axes(buf)
	w.right = basis.x
	w.up = basis.y
	w.axis = -basis.z
	w.guard = w.points[0]
	w.palm = body.joints.hand
	b.drive = buf.get_16()*.0001
	b.breath = buf.get_16()*.0001
	b.sway = buf.get_16()*.0001
	b.lunge = buf.get_16()*.0001
	b.drop = buf.get_16()*.0001
	w.extension = buf.get_16()*.0001
	w.roll = buf.get_16()*.0001
	w.button.travel = buf.get_16()*.000001
	body.front = body.joints.fankle
	body.rear = body.joints.bankle

static func frame(w: World,ref: Referee,serial: int,sounds: int,seat := -1,ack := 0,timeline = null) -> PackedByteArray:
	var r := ref.rules
	var buf := StreamPeerBuffer.new()
	buf.put_u8(FRAME)
	buf.put_u32(serial)
	buf.put_u32(ref.sequence)
	buf.put_u32(w.tick)
	buf.put_u8(PHASES.find(ref.phase))
	buf.put_32(roundi(ref.wait*1000.))
	buf.put_u32(r.remaining)
	for n in [r.period,r.score[0],r.score[1],r.winner+1,r.priority+1,r.passive,
			int(r.lights[0])+2*int(r.lights[1])+((sounds>>8)&63)*4,sounds&255]:
		buf.put_u8(n)
	for label in [ref.subtitle,ref.reason]:
		var bytes: PackedByteArray = label.to_utf8_buffer().slice(0,128)
		buf.put_u8(bytes.size())
		buf.put_data(bytes)
	put_body(buf,w.a)
	put_body(buf,w.b)
	if ref.phase=="Finished":
		for value in [ref.singles[0],ref.singles[1],ref.doubles,ref.targets[0]+1,ref.targets[1]+1]: buf.put_u8(value)
	if seat>=0 and ref.phase=="Fence":
		var base: int = timeline.through if timeline else serial
		buf.put_u32(base)
		buf.put_u32(timeline.last[1-seat] if timeline else base)
		for index in [seat,1-seat]:
			var held: Command = timeline.held[index] if timeline else Command.new()
			buf.put_data(input(held,ref.sequence,0,base))
		# Convey pending opponent changes at their actual ticks. A packet
		# contains everything needed even if the preceding frame was lost.
		if timeline:
			var pending: Dictionary = timeline.pending[1-seat]
			for stamp in range(base+1,serial+1):
				if pending.has(stamp):
					buf.put_data(input(pending[stamp][0],ref.sequence,0,stamp))
		Resume.write(buf,w.a,ack if seat==0 else 0)
		Resume.write(buf,w.b,ack if seat==1 else 0)
	return buf.data_array

static func apply(data: PackedByteArray,w: World,ref: Referee,seat := -1,state := {}) -> bool:
	if data.size()<32+2*BODY_BYTES or data.size()>MAX_STATE or data[0]!=FRAME or data[13]>=PHASES.size(): return false
	var first := int(data[30])
	if first>128 or 31+first>=data.size(): return false
	var other := int(data[31+first])
	var resume: bool = seat>=0 and PHASES[data[13]]=="Fence"
	var offset := 32+first+other+2*BODY_BYTES
	if other>128 or offset>data.size(): return false
	if PHASES[data[13]]=="Finished":
		if data.size()!=offset+5 or data[-1]>World.Athlete.TARGET_NAMES.size() or data[-2]>World.Athlete.TARGET_NAMES.size(): return false
	elif not resume and data.size()!=offset: return false
	var checkpoint := data.size()-2*Resume.BYTES
	if resume:
		var size := checkpoint-offset-8
		if size<2*INPUT_BYTES or size%INPUT_BYTES or size>26*INPUT_BYTES: return false
		if not Resume.valid(data) or not Resume.valid(data.slice(0,checkpoint+Resume.BYTES)): return false
		var clock := data.decode_u32(1)
		var base := data.decode_u32(offset)
		var last := data.decode_u32(offset+4)
		if base>clock or clock-base>24 or last>base: return false
		state.through = base
		state.last = last
		state.ack = data.decode_u32(checkpoint+seat*Resume.BYTES)
		state.updates = {}
		var start := offset+8
		for pos in range(start,checkpoint,INPUT_BYTES):
			var cmd := read_input(data.slice(pos,pos+INPUT_BYTES))
			if not cmd: return false
			if pos==start: state.local = cmd
			elif pos==start+INPUT_BYTES: state.remote = cmd
			elif cmd.tick>base and cmd.tick<=clock: state.updates[cmd.tick] = cmd
			else: return false
	var buf := StreamPeerBuffer.new()
	buf.data_array = data
	buf.seek(5)
	ref.sequence = buf.get_u32()
	w.tick = buf.get_u32()
	ref.phase = PHASES[buf.get_u8()]
	ref.wait = buf.get_32()*.001
	var r := ref.rules
	r.remaining = buf.get_u32()
	r.period = buf.get_u8()
	r.score = [buf.get_u8(),buf.get_u8()]
	r.winner = buf.get_u8()-1
	r.priority = buf.get_u8()-1
	r.passive = buf.get_u8()
	var lights := buf.get_u8()
	r.lights = [bool(lights&1),bool(lights&2)]
	buf.get_u8() # Sound events are consumed once by the presentation.
	ref.subtitle = buf.get_utf8_string(buf.get_u8())
	ref.reason = buf.get_utf8_string(buf.get_u8())
	get_body(buf,w.a)
	get_body(buf,w.b)
	if ref.phase=="Finished":
		ref.singles = [buf.get_u8(),buf.get_u8()]
		ref.doubles = buf.get_u8()
		ref.targets = [buf.get_u8()-1,buf.get_u8()-1]
	if resume:
		buf.seek(checkpoint)
		Resume.read(buf,w.a)
		Resume.read(buf,w.b)
	return true
