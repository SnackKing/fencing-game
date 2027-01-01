extends RefCounted
## One two-seat authoritative room. The local host also joins as a regular
## client. A separate headless server can run this same room on the internet.
const Career = preload("res://core/career.gd")
const Wire = preload("res://network/wire.gd")
const Invite = preload("res://network/invite.gd")
const Command = Wire.Command
const World = Wire.World
const Referee = Wire.Referee
const Contact = preload("res://audio/blade_contact.gd")
const Link = preload("res://network/direct_link.gd")
var allow_upgrade := false
var local_test := false
var link: Link
var socket: ENetConnection
var port := Invite.PORT
var remote_host := false
var pending := {}
var players: Array[ENetPacketPeer] = [null,null]
var outfits := [Wire.Kit.EMPTY,Wire.Kit.EMPTY]
var gear := [255,255]
var rated := true
var ratings := [0,0]
var placements := [0,0]
var token := 0
var ready := 0
var rematch := 0
var roster := 0
var loaded := 0
var skipping := 0
var world: World
var ref: Referee
var commands: Array[Command] = [Command.new(),Command.new()]
var serial := [0,0]
var clock := 0
var sounds := 0
var contact := Contact.new()
var load_deadline := 0
var latency := preload("res://network/latency.gd").new()
var timeline := preload("res://network/timeline.gd").new()

func listen(dedicated := false,local_only := false) -> Error:
	remote_host = dedicated
	socket = ENetConnection.new()
	var address := "127.0.0.1" if local_only else "*"
	var err := socket.create_host_bound(address,port,8,3)
	if err!=OK: socket = null
	return err

func stop_link() -> void:
	if link: link.close()
	link = null

func close() -> void:
	stop_link()
	if socket:
		for peer in socket.get_peers(): peer.peer_disconnect_now()
		socket.destroy()
		socket = null
	pending.clear()
	players = [null,null]

func reject(peer: ENetPacketPeer,message: String) -> void:
	pending.erase(peer)
	# Both clients can close in one network poll. ENet may already have
	# freed the second player's channels before delivering its disconnect.
	if peer.get_state()!=ENetPacketPeer.STATE_CONNECTED: return
	var data := PackedByteArray([Wire.ERROR])
	data.append_array(message.to_utf8_buffer())
	peer.send(0,data,Wire.RELIABLE)
	peer.peer_disconnect_later()

func lobby() -> void:
	for index in 2:
		if not players[index] or players[index].get_state()!=ENetPacketPeer.STATE_CONNECTED: continue
		var packet := PackedByteArray([Wire.LOBBY,index,gear[0],gear[1],ready,0,0,0,0,0,0,0,0,int(remote_host),int(rated),0,0,0,0,placements[0],placements[1]])
		packet.encode_u32(5,token)
		packet.encode_u32(9,roster)
		packet.encode_u16(15,ratings[0])
		packet.encode_u16(17,ratings[1])
		for kit in outfits: packet.append_array(Wire.Kit.encode(kit,false))
		players[index].send(0,packet,Wire.RELIABLE)
		if outfits[0].sock or outfits[1].sock:
			players[index].send(0,PackedByteArray([Wire.SOCKS,outfits[0].sock,outfits[1].sock]),Wire.RELIABLE)

func remove(peer: ENetPacketPeer) -> void:
	pending.erase(peer)
	var i := players.find(peer)
	if i<0: return
	players[i] = null
	stop_link()
	latency.reset()
	gear[i] = 255
	ratings[i] = 0
	placements[i] = 0
	outfits[i] = Wire.Kit.EMPTY
	ready = 0
	if i==1 and not world:
		lobby()
		return
	if players[1-i]:
		reject(players[1-i],"Opponent left. Create a new lobby to play again." if world else "The host closed the lobby. Ask for a new code.")
	players = [null,null]
	outfits = [Wire.Kit.EMPTY,Wire.Kit.EMPTY]
	gear = [255,255]
	ratings = [0,0]
	placements = [0,0]
	token = 0
	loaded = 0
	skipping = 0
	world = null
	ref = null
	timeline = preload("res://network/timeline.gd").new()

func admit(peer: ENetPacketPeer,data: PackedByteArray) -> void:
	if not pending.has(peer): return
	if data.size()!=Wire.INTRO_BYTES+Wire.Kit.BYTES or data[1]!=Wire.VERSION or data[2]>3:
		reject(peer,"Check the NET numbers on the main menu and update both games.")
		return
	if data[7]>1 or data.decode_u16(8)>Career.MAX_RATING or data[10]>Career.PLACEMENTS:
		reject(peer,"Invalid lobby settings.")
		return
	var outfit := Wire.Kit.decode(data.slice(Wire.INTRO_BYTES))
	if outfit.is_empty():
		reject(peer,"Invalid fencer appearance.")
		return
	var seat := 0
	if data[0]==Wire.CREATE:
		if players[0] or (not remote_host and peer.get_remote_address()!="127.0.0.1"):
			reject(peer,"This server already has a host.")
			return
		token = maxi(1,Crypto.new().generate_random_bytes(4).decode_u32(0))
	elif data[0]==Wire.JOIN and players[0] and data.decode_u32(3)==token:
		seat = 1
		if players[1]:
			reject(peer,"Lobby full. Ask the host to open a new lobby.")
			return
	else:
		reject(peer,"Lobby not found. Check the code with the host.")
		return
	pending.erase(peer)
	players[seat] = peer
	if seat==0: rated = bool(data[7])
	ratings[seat] = data.decode_u16(8)
	placements[seat] = data[10]
	outfits[seat] = outfit
	gear[seat] = data[2]
	roster += 1
	ready = 0
	lobby()
	if seat==1 and allow_upgrade and Link.available():
		link = Link.new()
		link.start(peer,true,roster,local_test)

func begin() -> void:
	var sequence := ref.sequence+1 if ref else 0
	if not ref: clock = 0
	rematch = 0
	skipping = 0
	timeline = preload("res://network/timeline.gd").new()
	world = Wire.make_world(gear[0],gear[1])
	ref = Referee.new(randi())
	loaded = 0
	ref.sequence = sequence
	sounds = 0
	contact.reset()
	serial = [0,0]
	commands = [Command.new(),Command.new()]
	load_deadline = Time.get_ticks_msec()+15000
	for peer in players: peer.send(0,PackedByteArray([Wire.START]),Wire.RELIABLE)

func receive(peer: ENetPacketPeer,data: PackedByteArray) -> void:
	var i := players.find(peer)
	if i<0:
		admit(peer,data)
		return
	if data.is_empty(): return
	if data[0]==Wire.SIGNAL:
		if i==1 and link: link.signal_received(data)
		return
	if data[0]==Wire.PONG:
		latency.accept(i,data,players,link)
		return
	if data[0]==Wire.LEAVE:
		remove(peer)
		peer.peer_disconnect()
		return
	if not world:
		# One optional choice per seat, before Ready. A replacement guest
		# starts with a fresh outfit, including the white sock default.
		if data[0]==Wire.SOCKS:
			if data.size()==2 and data[1]>0 and data[1]<Wire.Kit.SOCKS.size() and not outfits[i].sock and not (ready & (1<<i)):
				outfits[i].sock = data[1]
				lobby()
			return
		# A delayed vote for a previous guest never applies to their replacement.
		if data[0]!=Wire.READY or data.size()!=6 or not players[1] or data.decode_u32(2)!=roster: return
		if data[1]==1: ready |= 1<<i
		else: ready &= ~(1<<i)
		lobby()
		if ready==3: begin()
		return
	if ref.phase=="Finished":
		if data[0]!=Wire.REMATCH or data.size()!=2: return
		if data[1]==1: rematch |= 1<<i
		else: rematch &= ~(1<<i)
		for player in players: player.send(0,PackedByteArray([Wire.REMATCH,rematch]),Wire.RELIABLE)
		if rematch==3: begin()
		return
	if data[0]==Wire.LOADED:
		loaded |= 1<<i
		return
	if data[0]==Wire.SKIP and ref.phase=="Break":
		skipping |= 1<<i
		ref.skip = skipping==3
		return
	if loaded==3 and data[0]==Wire.BUNDLE: accept_bundle(i,data)

func accept_bundle(i: int,data: PackedByteArray) -> void:
	if data.size()<=1 or (data.size()-1)%Wire.INPUT_BYTES or data.size()>1+Wire.REDUNDANCY*Wire.INPUT_BYTES: return
	for pos in range(1,data.size(),Wire.INPUT_BYTES):
		accept_input(i,data.slice(pos,pos+Wire.INPUT_BYTES))

func accept_input(i: int,data: PackedByteArray) -> void:
	if data.decode_u32(1)!=ref.sequence or ref.phase not in ["Fence","Ready"]: return
	var index := data.decode_u32(5)
	if index<=serial[i]: return
	var c := Wire.read_input(data)
	if not c: return
	if ref.phase=="Fence":
		timeline.submit(i,c,index,clock+1)
	else:
		c.merge_edges(commands[i])
		commands[i] = c
	serial[i] = index

func poll() -> void:
	for event_count in 64:
		var e := socket.service(0)
		if e[0] in [ENetConnection.EVENT_NONE,ENetConnection.EVENT_ERROR]: break
		var peer: ENetPacketPeer = e[1]
		match e[0]:
			ENetConnection.EVENT_CONNECT:
				pending[peer] = Time.get_ticks_msec()+5000
				peer.set_timeout(8,2000,7000)
			ENetConnection.EVENT_DISCONNECT: remove(peer)
			ENetConnection.EVENT_RECEIVE:
				var packet := peer.get_packet()
				if peer.get_state()==ENetPacketPeer.STATE_CONNECTED: receive(peer,packet)
	for peer in pending.keys():
		if Time.get_ticks_msec()>pending[peer]: reject(peer,"Connection expired. Ask the host for a fresh code.")

func tick() -> void:
	poll()
	if link:
		for data in link.poll():
			if data[0] in [Wire.BUNDLE,Wire.PONG]: receive(players[1],data)
	latency.poll(players,not remote_host,link)
	if world and loaded!=3 and Time.get_ticks_msec()>load_deadline:
		var waiting := players[0 if not (loaded&1) else 1]
		remove(waiting)
		waiting.peer_disconnect()
	if world and loaded==3 and ref.phase!="Finished": simulate()
	socket.flush()

func simulate() -> void:
	clock += 1
	var previous := ref.sequence
	if ref.phase=="Fence":
		if not timeline.settle(clock):
			if clock%4==0: publish(false)
			return
		commands = timeline.held
		ref.wait -= World.DT
	for c in commands: c.tick = world.tick
	ref.step(world,commands[0],commands[1])
	for c in commands: c.consume_edges()
	if previous!=ref.sequence:
		commands = [Command.new(),Command.new()]
		skipping = 0
		if ref.phase=="Fence": timeline.begin(clock,latency.samples)
	for i in 2:
		var body := world.a if i==0 else world.b
		if body.footfall: sounds |= 1<<i
		if world.hits[i]>=0: sounds |= 4<<i
		if body.elapsed==World.DT and body.phase in ["lunge","cross"]:
			sounds |= 16<<i
			if body.phase=="cross": sounds |= 64<<i
	if ref.phase=="Fence":
		var impact := contact.sample(world.collision,World.DT)
		if impact: sounds = (sounds&255)|(Contact.encode(impact)<<8)
	else: contact.reset()
	# Phase transitions are reliable. Ordinary snapshots supersede older
	# ones, including when the network drops a packet.
	var transition := previous!=ref.sequence or clock==1
	if clock%4==0 or transition: publish(transition)

func publish(transition: bool) -> void:
	timeline.shown = clock
	for i in 2:
		var frame := Wire.frame(world,ref,clock,sounds,i,timeline.ack[i],timeline)
		var data := Wire.pack(frame)
		if i==1 and link and link.send(data) and not transition: continue
		players[i].send(2,data,Wire.RELIABLE if transition else ENetPacketPeer.FLAG_UNRELIABLE_FRAGMENT)
	sounds = 0
