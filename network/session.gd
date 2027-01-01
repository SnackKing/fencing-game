extends RefCounted
const Invite = preload("res://network/invite.gd")
const Room = preload("res://network/room.gd")
const Wire = preload("res://network/wire.gd")
const Internet = preload("res://network/internet.gd")
const Nearby = preload("res://network/nearby.gd")
const Link = Room.Link
const Career = preload("res://core/career.gd")
var career := Career.new()
var rated := true
var ratings := [0,0]
var placements := [0,0]
var rating_change := 0
var link: Link
var local_test := false
var upgrade := true
var nearby: Nearby
var allow_nearby := true
var ping_ms := -1
var leg_ms := 0
var standalone := false
var last_ping := 0
var local_deadline := 0
var prediction := preload("res://network/prediction.gd").new()
var host_time := 0
var adjust_at := 0
var recent: Array[PackedByteArray] = []
var last_fleche_held := false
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
var rematch := 0
var opponent_left := false
var roster := 0
var revision := 0
var world: Wire.World
var ref: Wire.Referee
var events := 0
var frame := 0
var counter := 0
var deadline := 0
var local_gear := 0
var local_outfit := Wire.Kit.EMPTY.duplicate()
var outfits := [Wire.Kit.EMPTY,Wire.Kit.EMPTY]
var skip_requested := false

func fail(message: String) -> void:
	close()
	state = "Error"
	error = message
	revision += 1

func close() -> void:
	if link:
		link.close()
		link = null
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
	if server:
		server.allow_upgrade = upgrade and internet.relayed
		server.local_test = local_test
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
	var route := server.link if server else link
	if route and route.active: return "Direct P2P"
	return "Relay" if internet.relayed else "Direct P2P"

func connection_step() -> String:
	if not internet: return "Contacting the host…"
	if nearby or internet.local_path: return "Looking for the host on your network…"
	if not internet.registered: return "Contacting the lobby service…"
	if seat==0: return "Creating your private lobby…"
	if internet.relayed: return "Trying a relay connection…"
	return "Trying a direct connection…"

func quality_text() -> String:
	var value := "%d ms"%ping_ms if ping_ms>=0 else "Measuring…"
	return path_name()+"   ·   "+value

func lobby_quality() -> String:
	if ping_ms<0: return quality_text()
	var grade := "Good" if ping_ms<60 else ("Fair" if ping_ms<100 else "High delay")
	return quality_text()+"   ·   "+grade

func quality_advice() -> String:
	if ping_ms<0: return "Wait a moment for a ping reading."
	if ping_ms<60: return "Low delay. You can start when both players are ready."
	if path_name()=="Relay" and upgrade and Link.available():
		return "Wait a few seconds for a direct route. It may lower your ping."
	if ping_ms>=100: return "Touches may appear late. Pause downloads or try a wired connection."
	return "Some delay is possible. Pause large downloads before you start."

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
		fail("Couldn’t open a connection. Close any other lobbies and try again.")
		return
	peer = socket.connect_to_host(ip,port,3)
	if not peer:
		fail("Host unreachable. Check the address or ask for a fresh code.")
		return
	peer.set_timeout(8,2000,7000)
	deadline = Time.get_ticks_msec()+8000
	state = "Connecting"
	revision += 1

func toggle_ready() -> void:
	if state=="Lobby" and gear[1]!=255:
		peer.send(0,Wire.vote(roster,not (ready&(1<<seat))),Wire.RELIABLE)
		socket.flush()

func toggle_rematch() -> void:
	if state!="Finished" or opponent_left or not peer: return
	peer.send(0,PackedByteArray([Wire.REMATCH,int(not (rematch&(1<<seat)))]),Wire.RELIABLE)

func ended() -> void:
	if not opponent_left:
		opponent_left = true
		revision += 1

func skip_break() -> void:
	if state=="Playing" and ref.phase=="Break":
		peer.send(0,PackedByteArray([Wire.SKIP]),Wire.RELIABLE)
		skip_requested = true

func send_input(c: Wire.Command) -> void:
	if state!="Playing" or ref.phase not in ["Ready","Fence"]: return
	counter += 1
	var at := host_time
	if ref.phase=="Fence":
		at += Wire.BUFFER
		prediction.predict(c,counter,at,host_time)
	recent.append(Wire.input(c,ref.sequence,counter,at))
	if recent.size()>Wire.REDUNDANCY: recent.pop_front()
	var edge := c.initiated or c.lunge or c.fleche or c.step_press!=0 or c.bounce_press
	# Send the release on its own tick, even between ordinary bundles.
	edge = edge or c.fleche_held!=last_fleche_held
	last_fleche_held = c.fleche_held
	if counter%2 and not edge: return
	var data := Wire.bundle(recent)
	if not link or not link.send(data) or edge:
		peer.send(1,data,Wire.RELIABLE if edge else 0)
	socket.flush()

# Slew one tick at a time to absorb jitter. A long stall or a new phase
# establishes a fresh anchor without changing Godot's physics rate.
func align_clock(serial: int,reset: bool) -> void:
	var estimate := serial+clampi(roundi(leg_ms*.0005/Wire.World.DT),0,48)
	if reset or estimate-host_time>12:
		host_time = estimate
	elif host_time-estimate>12:
		# On a route upgrade the new observations can suddenly be earlier.
		# Rebase outstanding samples together to preserve input order.
		var shift := host_time-estimate
		for i in prediction.stamps.size(): prediction.stamps[i] -= shift
		host_time = estimate
	elif serial>=adjust_at and absi(estimate-host_time)>1:
		host_time += signi(estimate-host_time)
		adjust_at = serial+8

func receive(data: PackedByteArray) -> void:
	if data.is_empty(): return
	if data[0]==Wire.PACKED:
		data = Wire.unpack(data)
		if data.is_empty(): return
	match data[0]:
		Wire.SIGNAL:
			if seat!=1 or not internet or not internet.relayed or not upgrade: return
			if not link and Link.available():
				link = Link.new()
				link.start(peer,false,roster,local_test)
			if link: link.signal_received(data)
		Wire.PING:
			if data.size()!=5 or not peer: return
			data[0] = Wire.PONG
			if not link or not link.send(data): peer.send(1,data,0)
		Wire.LATENCY:
			if data.size()!=5: return
			ping_ms = data.decode_u16(1)+data.decode_u16(3)
			leg_ms = data.decode_u16(1+seat*2)
			last_ping = Time.get_ticks_msec()
		Wire.ERROR:
			if state!="Finished": fail(data.slice(1,161).get_string_from_utf8())
			else: ended()
		Wire.LOBBY:
			if state not in ["Connecting","Lobby"] or data.size()!=Wire.LOBBY_BYTES+2*Wire.Kit.BYTES or data[1]!=seat: return
			if data[2]>3 or (data[3]>3 and data[3]!=255): return
			var split := Wire.LOBBY_BYTES+Wire.Kit.BYTES
			var first := Wire.Kit.decode(data.slice(Wire.LOBBY_BYTES,split))
			var second := Wire.Kit.decode(data.slice(split))
			if first.is_empty() or second.is_empty(): return
			var pair := [data.decode_u16(15),data.decode_u16(17)]
			if data[14]>1 or pair.max()>Career.MAX_RATING or pair[seat]!=career.rating: return
			var counts := [data[19],data[20]]
			if counts.max()>Career.PLACEMENTS or counts[seat]!=career.placements(): return
			placements = counts
			rated = bool(data[14])
			ratings = pair
			outfits = [first,second]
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
		Wire.SOCKS:
			if state!="Lobby" or data.size()!=3: return
			if data[1]>=Wire.Kit.SOCKS.size() or data[2]>=Wire.Kit.SOCKS.size(): return
			outfits[0].sock = data[1]
			outfits[1].sock = data[2]
		Wire.REMATCH:
			if state!="Finished" or data.size()!=2 or data[1]>3: return
			rematch = data[1]
			revision += 1
		Wire.START:
			if state not in ["Lobby","Finished"] or ready!=3 or gear[1]==255: return
			if state=="Finished" and rematch!=3: return
			# Keep the frame watermark across bouts to discard late poses.
			rating_change = 0
			rematch = 0
			events = 0
			recent.clear()
			prediction = preload("res://network/prediction.gd").new()
			skip_requested = false
			world = Wire.make_world(gear[0],gear[1])
			prediction.setup(world,seat)
			ref = Wire.Referee.new()
			state = "Playing"
			deadline = Time.get_ticks_msec()+16000
			revision += 1
			peer.send(0,PackedByteArray([Wire.LOADED]),Wire.RELIABLE)
		Wire.FRAME:
			if state!="Playing" or data.size()<5 or data.decode_u32(1)<=frame: return
			var previous := ref.sequence
			var snapshot := {}
			var rival := prediction.rival
			var prior_tick := prediction.cursor
			var old := rival.joints.duplicate()
			var points := rival.w.points.duplicate()
			if not Wire.apply(data,world,ref,seat,snapshot): return
			frame = data.decode_u32(1)
			var changed := ref.sequence!=previous
			if changed:
				prediction.clear()
				recent.clear()
			align_clock(frame,changed)
			if ref.phase=="Fence":
				var compare_tick := clampi(prior_tick,snapshot.through,maxi(snapshot.through,host_time))
				prediction.reconcile(snapshot,compare_tick)
				if not changed and compare_tick==prior_tick:
					prediction.smoothing.correct(rival,old,points)
				prediction.advance_to(host_time)
			else: prediction.clear()
			events |= data[29]
			if data[28]>>2: events = (events&255)|((data[28]>>2)<<8)
			deadline = Time.get_ticks_msec()+6000
			if ref.phase!="Break": skip_requested = false
			if ref.phase=="Finished":
				state = "Finished"
				if rated and ref.rules.winner in [0,1]: record_result()
				revision += 1

# Rematches skip the lobby. Advance both ratings from the same pre-bout pair
# exactly once, on the first confirmed Finished frame.
func record_result() -> void:
	var other := 1-seat
	var faced: int = ratings[other]
	var won: bool = ref.rules.winner==seat
	var rival_delta := Career.delta(faced,ratings[seat],not won,placements[other])
	rating_change = career.record(faced,won,ref.rules.score[seat],ref.rules.score[other],placements[other])
	ratings[seat] = career.rating
	ratings[other] = Career.effective(faced)+rival_delta
	placements[seat] = career.placements()
	placements[other] = mini(Career.PLACEMENTS,placements[other]+1)

func tick() -> void:
	host_time += 1
	if ping_ms>=0 and Time.get_ticks_msec()-last_ping>3500: ping_ms = -1
	if internet and state in ["Connecting","Lobby"]:
		rendezvous()
	if state in ["Connecting","Playing"] and Time.get_ticks_msec()>deadline:
		if state=="Playing": fail("Bout connection lost. Start a new lobby to fence again.")
		elif internet: fail(Internet.NO_LOBBY if seat==1 else Internet.UNAVAILABLE)
		elif seat==0: fail("No response. Check the server address and try again.")
		else: fail("Host unreachable. Check the code and your network. LAN needs the same network.")
		return
	if server: server.tick()
	if link:
		for data in link.poll():
			if data[0] in [Wire.FRAME,Wire.PACKED,Wire.PING,Wire.LATENCY]: receive(data)
	if not socket: return
	for count in 48:
		var event := socket.service(0)
		match event[0]:
			ENetConnection.EVENT_NONE: break
			ENetConnection.EVENT_CONNECT:
				if internet:
					internet.fallback_at = 0
					internet.retry_at = 0
				peer.send(0,Wire.intro(Wire.CREATE if seat==0 else Wire.JOIN,local_gear,token,local_outfit,career.rating,rated,career.placements()),Wire.RELIABLE)
				if Wire.Kit.valid(local_outfit) and local_outfit.sock:
					peer.send(0,PackedByteArray([Wire.SOCKS,local_outfit.sock]),Wire.RELIABLE)
			ENetConnection.EVENT_RECEIVE: receive(peer.get_packet())
			ENetConnection.EVENT_DISCONNECT,ENetConnection.EVENT_ERROR:
				if state=="Finished":
					ended()
					return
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
				if state=="Playing": fail("Bout disconnected. Create a new lobby to play again.")
				elif seat==0: fail("Lobby disconnected. Check your connection and create a new lobby.")
				else: fail("Lost the host. Ask for a fresh code and join again.")
		if not socket: return
	socket.flush()
