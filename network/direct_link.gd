extends RefCounted
## Optional direct path for an already admitted noray relay guest. Signaling
## and reliable control stay on ENet so a failed ICE attempt costs no seat.
const Wire = preload("res://network/wire.gd")
const Internet = preload("res://network/internet.gd")
const OFFER := 1
const ANSWER := 2
const CANDIDATE := 3
const PROBE := 4
const ECHO := 5
const RETRY_MS := 15000
const STUN := "stun:stun.cloudflare.com:3478"
var control: ENetPacketPeer
var initiator := false
var local_test := false
var roster := 0
var generation := 0
var retry_at := 0
var rtc: WebRTCPeerConnection
var channel: WebRTCDataChannel
var next_ping := 0
var last_echo := 0
var active := false
var sent := 0
var received := 0
var candidates := 0
var remote_set := false
var local_set := false
var queued: Array[String] = []

static func available() -> bool:
	return OS.has_feature("web") or ClassDB.class_exists("WebRTCLibPeerConnection")

func start(peer: ENetPacketPeer,host: bool,pair: int,fixture := false) -> void:
	control = peer
	initiator = host
	roster = pair
	local_test = fixture
	if initiator: offer()

func close() -> void:
	active = false
	if channel: channel.close()
	if rtc: rtc.close()
	channel = null
	rtc = null
	remote_set = false
	local_set = false
	queued.clear()
	candidates = 0
	last_echo = 0
	next_ping = 0

func prepare() -> bool:
	close()
	if not available(): return false
	rtc = WebRTCPeerConnection.new()
	var config := {} if local_test else {"iceServers":[{"urls":[STUN]}]}
	if rtc.initialize(config)!=OK:
		close()
		return false
	rtc.session_description_created.connect(description)
	rtc.ice_candidate_created.connect(candidate)
	channel = rtc.create_data_channel("bout",{"negotiated":true,"id":1,"ordered":false,"maxRetransmits":0})
	if not channel:
		close()
		return false
	return true

func offer() -> void:
	generation += 1
	retry_at = Time.get_ticks_msec()+RETRY_MS
	if prepare() and rtc.create_offer()!=OK: close()

func signal_peer(kind: int,value: String) -> void:
	if control.get_state()!=ENetPacketPeer.STATE_CONNECTED: return
	var data := PackedByteArray([Wire.SIGNAL,kind])
	data.resize(10)
	data.encode_u32(2,roster)
	data.encode_u32(6,generation)
	data.append_array(value.to_ascii_buffer())
	if data.size()<=4096: control.send(0,data,Wire.RELIABLE)

func description(kind: String,sdp: String) -> void:
	if rtc.set_local_description(kind,sdp)!=OK: return
	local_set = true
	signal_peer(OFFER if kind=="offer" else ANSWER,sdp)
	for line in queued: signal_peer(CANDIDATE,line)
	queued.clear()

func permitted(line: String) -> bool:
	if line.length()>512 or "\n" in line or "\r" in line: return false
	var fields := line.split(" ",false)
	if fields.size()<8 or fields[2].to_lower()!="udp" or fields[6]!="typ": return false
	var ip := fields[4]
	if not ip.is_valid_ip_address() or int(fields[5])<1024 or int(fields[5])>65535: return false
	if local_test: return true
	if ip.contains(":"): return ip.left(1) in ["2","3"] and ip.get_slice(":",0).length()==4
	return Internet.public_address(ip)

func candidate(_mid: String,_index: int,line: String) -> void:
	if not permitted(line): return
	# The far end needs the exterior candidate only.
	line = line.get_slice(" raddr ",0)
	if not local_set: queued.append(line)
	else: signal_peer(CANDIDATE,line)

func signal_received(data: PackedByteArray) -> void:
	if data.size()<=10 or data.size()>4096 or data.decode_u32(2)!=roster: return
	var gen := data.decode_u32(6)
	var value := data.slice(10).get_string_from_ascii()
	if data[1]==OFFER and not initiator and gen>generation:
		generation = gen
		if not prepare(): return
	elif gen!=generation or not rtc: return
	if data[1]==CANDIDATE:
		if remote_set and candidates<24 and permitted(value):
			candidates += 1
			rtc.add_ice_candidate("0",0,value)
		return
	if remote_set or data[1]!=(ANSWER if initiator else OFFER): return
	if value.to_lower().contains("candidate:") or not value.contains("m=application "): return
	remote_set = rtc.set_remote_description("answer" if initiator else "offer",value)==OK

func send(data: PackedByteArray) -> bool:
	if not active or not channel or channel.get_ready_state()!=WebRTCDataChannel.STATE_OPEN: return false
	if channel.get_buffered_amount()>32768 or channel.put_packet(data)!=OK: return false
	sent += 1
	return true

func poll() -> Array[PackedByteArray]:
	var packets: Array[PackedByteArray] = []
	var now := Time.get_ticks_msec()
	if initiator and not active and now>=retry_at: offer()
	if not rtc: return packets
	rtc.poll()
	if not channel or channel.get_ready_state()!=WebRTCDataChannel.STATE_OPEN:
		active = false
		return packets
	if now>=next_ping:
		var probe := PackedByteArray([PROBE,0,0,0,0])
		probe.encode_u32(1,now)
		channel.put_packet(probe)
		next_ping = now+100
	for i in mini(64,channel.get_available_packet_count()):
		var data := channel.get_packet()
		if data.is_empty() or data.size()>Wire.MAX_STATE: continue
		if data.size()==5 and data[0]==PROBE:
			data[0] = ECHO
			channel.put_packet(data)
		elif data.size()==5 and data[0]==ECHO:
			var elapsed := now-data.decode_u32(1)
			if elapsed>=0 and elapsed<450: last_echo = now
		elif data[0] in [Wire.FRAME,Wire.PACKED,Wire.BUNDLE,Wire.PING,Wire.PONG,Wire.LATENCY]:
			received += 1
			packets.append(data)
	active = last_echo>0 and now-last_echo<450
	return packets
