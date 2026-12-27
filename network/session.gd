extends RefCounted
const Invite = preload("res://network/invite.gd")
const Room = preload("res://network/room.gd")
const Wire = preload("res://network/wire.gd")
const Internet = preload("res://network/internet.gd")
const Nearby = preload("res://network/nearby.gd")
var nearby: Nearby
var allow_nearby := true
var ping_ms := -1
var leg_ms := 0
var standalone := false
var last_ping := 0
var local_deadline := 0
var prediction := preload("res://network/prediction.gd").new()
var since_frame := 0
var internet: Internet
var attempt := 0
var server: Room
var socket: ENetConnection
var peer: ENetPacketPeer
var state := "Idle"
var error := ""
var seat := 0
var code := ""
var address := ""
var port := Invite.PORT
var token := 0
var gear := [255,255]
var ready := 0
var roster := 0
var revision := 0
var world: Wire.World
var ref: Wire.Referee
var events := 0
var frame := 0
var counter := 0
var deadline := 0
var local_gear := 0
var skip_requested := false

func fail(message: String) -> void:
	close()
	state = "Error"
	error = message
	revision += 1

func close() -> void:
	if nearby:
		nearby.close()
		nearby = null
	if socket:
		if peer and peer.get_state()==ENetPacketPeer.STATE_CONNECTED:
			peer.send(0,PackedByteArray([Wire.LEAVE]),Wire.RELIABLE)
			socket.flush()
			peer.peer_disconnect_now()
		socket.destroy()
		socket = null
		peer = null
	if server:
		server.close()
		server = null
	if internet:
		internet.close()
		internet = null
	state = "Idle"

func start_internet(kit: int,other := "",region := 0) -> void:
	local_gear = kit
	seat = 0 if other.is_empty() else 1
	if not internet: internet = Internet.new()
	internet.region = region
	if other and allow_nearby:
		nearby = Nearby.new()
		nearby.open(Invite.internet(other,token,region),false)
		internet.target = other
	else: internet.start(other)
	state = "Connecting"
	revision += 1
	deadline = Time.get_ticks_msec()+15000

func rendezvous() -> void:
	# Poll DNS, registration and attempts without blocking the menu.
	if nearby:
		var found := nearby.poll(port)
		if seat==1:
			if found:
				port = found.port
				internet.local_path = true
				local_deadline = Time.get_ticks_msec()+1500
				dial(found.ip,local_gear)
			elif nearby.socket.is_bound(): return
			else: internet.start(internet.target)
			nearby = null
	if internet.local_path:
		if state=="Connecting" and Time.get_ticks_msec()>local_deadline: retry_online()
		return
	internet.tick(server.socket if server else socket,gear[1]!=255)
	if internet.error or (internet.try_until and Time.get_ticks_msec()>=internet.try_until and not internet.registered):
		if internet.next_region(): return
	if internet.error:
		fail(internet.error)
		return
	if not internet.registered: return
	if seat==0 and not server:
		server = Room.new()
		server.port = internet.local_port
		if server.listen()!=OK:
			fail("Couldn’t open a lobby. Please try again.")
			return
		port = server.port
		dial("127.0.0.1",local_gear)
	elif seat==1 and state=="Connecting" and internet.attempt!=attempt:
		# Retire an unanswered direct connection before trying the relay.
		if socket:
			socket.destroy()
			socket = null
			peer = null
		attempt = internet.attempt
		port = internet.route_port
		dial(internet.route_ip,local_gear,internet.local_port)

func retry_online() -> void:
	if socket: socket.destroy()
	socket = null
	peer = null
	internet.local_path = false
	internet.start(internet.target)
	deadline = Time.get_ticks_msec()+15000

func path_name() -> String:
	if not internet: return "Server" if standalone else "LAN"
	if internet.local_path: return "Local P2P"
	return "Relay" if internet.relayed else "Direct P2P"

func quality_text() -> String:
	var value := "%d ms"%ping_ms if ping_ms>=0 else "Measuring…"
	return path_name()+"   ·   "+value

func quality_color() -> Color:
	if ping_ms<0: return Color("adbed1")
	if ping_ms>=100: return Color("ff9588")
	return Color("ffd58a") if ping_ms>=60 else Color("56efbc")

func host(ip: String,kit: int,dedicated := false,local_only := false) -> void:
	address = ip.strip_edges()
	if not Invite.valid_ip(address):
		fail("Enter a valid IPv4 address.")
		return
	if not dedicated:
		server = Room.new()
		server.port = port
		if server.listen(false,local_only or address.begins_with("127."))!=OK:
			fail("UDP port %d is in use. Close other lobbies and retry."%port)
			return
	seat = 0
	dial("127.0.0.1" if server else address,kit)

func join(value: String,kit: int) -> void:
	var invite := Invite.decode(value)
	if invite.is_empty():
		fail("Check the lobby code and try again.")
		return
	seat = 1
	token = invite.room
	if invite.has("oid"):
		start_internet(kit,invite.oid,invite.get("region",0))
		return
	address = invite.ip
	port = invite.port
	dial(address,kit)

func dial(ip: String,kit: int,bind_port := 0) -> void:
	local_gear = kit
	socket = ENetConnection.new()
	var err := socket.create_host_bound("*",bind_port,1,3) if bind_port else socket.create_host(1,3)
	if err!=OK:
		socket = null
		fail("Could not open a network connection.")
		return
	peer = socket.connect_to_host(ip,port,3)
	if not peer:
		fail("Could not connect to this address.")
		return
	peer.set_timeout(8,2000,7000)
	deadline = Time.get_ticks_msec()+8000
	state = "Connecting"
	revision += 1

func toggle_ready() -> void:
	if state=="Lobby" and gear[1]!=255:
		peer.send(0,Wire.vote(roster,not (ready&(1<<seat))),Wire.RELIABLE)
		socket.flush()

func skip_break() -> void:
	if state=="Playing" and ref.phase=="Break":
		peer.send(0,PackedByteArray([Wire.SKIP]),Wire.RELIABLE)
		skip_requested = true

func send_input(c: Wire.Command) -> void:
	if state!="Playing" or ref.phase not in ["Ready","Fence"]: return
	counter += 1
	if ref.phase=="Fence": prediction.predict(c,counter)
	var edge := c.initiated or c.lunge or c.fleche or c.step_press!=0 or c.bounce_press
	if counter%2 and not edge: return
	var at := frame+since_frame+roundi(leg_ms*.0005/Wire.World.DT)
	peer.send(1,Wire.input(c,ref.sequence,counter,at),Wire.RELIABLE if edge else 0)
	socket.flush()

func receive(data: PackedByteArray) -> void:
	if data.is_empty(): return
	match data[0]:
		Wire.PING:
			if data.size()!=5 or not peer: return
			data[0] = Wire.PONG
			peer.send(1,data,0)
		Wire.LATENCY:
			if data.size()!=5: return
			ping_ms = data.decode_u16(1)+data.decode_u16(3)
			leg_ms = data.decode_u16(1+seat*2)
			last_ping = Time.get_ticks_msec()
		Wire.ERROR:
			if state!="Finished": fail(data.slice(1,161).get_string_from_utf8())
		Wire.LOBBY:
			if state not in ["Connecting","Lobby"] or data.size()!=14 or data[1]!=seat: return
			if data[2]>3 or (data[3]>3 and data[3]!=255): return
			gear = [data[2],data[3]]
			if gear[1]==255: ping_ms = -1
			ready = data[4]
			token = data.decode_u32(5)
			roster = data.decode_u32(9)
			standalone = bool(data[13])
			if internet:
				code = Invite.internet(internet.oid if seat==0 else internet.target,token,internet.region)
				if server and allow_nearby and not nearby:
					nearby = Nearby.new()
					nearby.open(code,true)
				if server:
					internet.local_path = false
					if server.players[1]:
						var ip := server.players[1].get_remote_address()
						internet.local_path = allow_nearby and not Internet.public_address(ip)
			else:
				code = Invite.encode(address,port,token)
			state = "Lobby"
			revision += 1
		Wire.START:
			if state!="Lobby" or ready!=3 or gear[1]==255: return
			world = Wire.make_world(gear[0],gear[1])
			prediction.setup(world,seat)
			ref = Wire.Referee.new()
			state = "Playing"
			deadline = Time.get_ticks_msec()+16000
			revision += 1
			peer.send(0,PackedByteArray([Wire.LOADED]),Wire.RELIABLE)
		Wire.FRAME:
			if state!="Playing" or data.size()<5 or data.decode_u32(1)<=frame: return
			if not Wire.apply(data,world,ref,seat): return
			since_frame = 0
			if ref.phase=="Fence":
				prediction.reconcile(data.decode_u32(data.size()-Wire.Resume.BYTES))
			else: prediction.clear()
			frame = data.decode_u32(1)
			events |= data[29]
			deadline = Time.get_ticks_msec()+6000
			if ref.phase!="Break": skip_requested = false
			if ref.phase=="Finished":
				state = "Finished"
				revision += 1

func tick() -> void:
	since_frame += 1
	if ping_ms>=0 and Time.get_ticks_msec()-last_ping>3500: ping_ms = -1
	if internet and state in ["Connecting","Lobby"]:
		rendezvous()
	if state in ["Connecting","Playing"] and Time.get_ticks_msec()>deadline:
		if state=="Playing": fail("Connection to the bout was lost.")
		elif internet: fail(Internet.NO_LOBBY if seat==1 else Internet.UNAVAILABLE)
		else: fail("No response. Check the lobby code and connection.")
		return
	if server: server.tick()
	if not socket: return
	for count in 48:
		var event := socket.service(0)
		match event[0]:
			ENetConnection.EVENT_NONE: break
			ENetConnection.EVENT_CONNECT:
				if internet:
					internet.fallback_at = 0
					internet.retry_at = 0
				peer.send(0,Wire.intro(Wire.CREATE if seat==0 else Wire.JOIN,local_gear,token),Wire.RELIABLE)
			ENetConnection.EVENT_RECEIVE: receive(peer.get_packet())
			ENetConnection.EVENT_DISCONNECT,ENetConnection.EVENT_ERROR:
				if state=="Finished": return
				if state=="Connecting" and internet and internet.local_path:
					retry_online()
					return
				if state=="Connecting" and internet and seat==1 and not internet.relayed:
					# Some routers explicitly reject a direct attempt before its timer expires.
					socket.destroy()
					socket = null
					peer = null
					internet.request_relay()
					return
				fail("Connection lost. Check that the host is still online.")
		if not socket: return
	socket.flush()
