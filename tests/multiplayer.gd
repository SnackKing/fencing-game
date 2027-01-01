extends SceneTree
## Real ENet sockets bound only to loopback. No external services.
const Session = preload("res://network/session.gd")
const Room = Session.Room
const Wire = Session.Wire
const Invite = Session.Invite
const Command = Wire.Command
var host := Session.new()
var guest := Session.new()
var third := Session.new()
var dedicated: Room
var errors := 0
var checks := 0

func check(ok: bool,label: String) -> bool:
	checks += 1
	if not ok:
		push_error(label)
		errors += 1
	return ok

func tick() -> void:
	if dedicated: dedicated.tick()
	host.tick()
	guest.tick()
	third.tick()

func until(condition: Callable,limit := 300) -> bool:
	for i in limit:
		tick()
		if condition.call(): return true
		OS.delay_usec(300)
	return false

func codec() -> void:
	var oid := "DhKlmnoPqr_st-9876543"
	var web := Invite.internet(oid,0xffffffff)
	check(web.length()==30 and Invite.decode(web)=={"oid":oid,"room":0xffffffff},"internet invite round trip")
	check(Invite.decode("F"+web.substr(1)).is_empty() and Invite.decode(web.left(-1)).is_empty()
			and Invite.internet("bad\n"+oid,1).is_empty(),"reject mistyped and malformed internet invitations")
	var code := Invite.encode("203.0.113.22",Invite.PORT+31,0xffffffff)
	var info := Invite.decode(code.to_lower().replace("-"," "))
	check(info.ip=="203.0.113.22" and info.port==Invite.PORT+31 and info.room==0xffffffff,"invite round trip")
	check(Invite.decode("1"+code.substr(1)).is_empty() and Invite.decode("???").is_empty(),"reject damaged codes")
	var c := Command.new()
	c.lunge = true
	c.move = Vector2(1,1)
	c.step_press = -1
	c.fleche_held = true
	c.roll = -1.
	c.hand = Vector2(20,0)
	c.speed = 80
	c.depth = 15
	var data := Wire.input(c,3,4)
	var read := Wire.read_input(data)
	check(read.lunge and read.fleche_held and read.step_press==-1 and read.roll==-1 and read.hand.x<=.32001
			and read.move.length()<=1.00001 and read.speed<=4.1 and read.depth<=1.03,"command limits and action edges")
	data.encode_float(11,NAN)
	check(not Wire.read_input(data) and not Wire.read_input(data.slice(0,5)),"reject NaN and truncated controls")
	var a := Wire.make_world(1,2)
	var b := Wire.make_world(1,2)
	var ref := Wire.Referee.new()
	var copy := Wire.Referee.new()
	ref.enter("Fence",.55,"Allez !")
	ref.rules.score = [2,4]
	var frame := Wire.frame(a,ref,9,16)
	check(frame.size()<1200 and Wire.apply(frame,b,copy) and copy.rules.score==[2,4] and copy.phase=="Fence"
			and b.a.balance.hand_basis.determinant()<0 and b.b.balance.hand_basis.determinant()>0
			and a.b.w.tip().distance_to(b.b.w.tip())<.0005,"both reflected hands, tip and referee survive replication")
	check(not Wire.apply(frame.slice(0,-1),b,copy),"reject truncated pose")
	for seat in 2:
		var live := Wire.make_world(1,2)
		var restored := Wire.make_world(1,2)
		var actor := live.a if seat==0 else live.b
		var other := restored.a if seat==0 else restored.b
		var run := Command.new()
		for tick_no in 114:
			run.fleche = tick_no==0
			run.fleche_held = tick_no<113
			run.extension = 1. if tick_no<80 else 0.
			actor.step(run,Wire.World.DT)
		var packet := Wire.frame(live,ref,114,0,seat)
		check(Wire.apply(packet,restored,copy,seat) and other.phase=="sprint" and other.stop_requested and other.lead==actor.lead,"replicate a pending brake on either seat")
		check(actor.balance.trail>.5 and is_equal_approx(actor.balance.trail,other.balance.trail),"restore free-arm follow-through during a withdrawal")
		var hand_error := 0.
		for i in 220:
			actor.step(Command.new(),Wire.World.DT)
			other.step(Command.new(),Wire.World.DT)
			hand_error = maxf(hand_error,actor.joints.off.distance_to(other.joints.off))
		check(hand_error<.005,"prediction resumes the counterarm through the same landing")
		check(actor.phase=="ready" and other.phase=="ready" and actor.center.distance_to(other.center)<.001,"restored sprint stops with the same plant")
	var listener := Session.new()
	listener.state = "Playing"
	listener.ref = Wire.Referee.new()
	listener.world = b
	listener.prediction.setup(b,0)
	ref.enter("Guard",1.,"")
	for key in Room.Contact.TYPES:
		var cue := Room.Contact.Impact.new()
		cue.key = key
		cue.db = -13.
		frame = Wire.frame(a,ref,listener.frame+1,4|(Room.Contact.encode(cue)<<8))
		listener.receive(frame)
		var heard := Room.Contact.decode(listener.events>>8,Vector3.ZERO)
		check(heard and heard.key==key and heard.pitch>.7 and heard.pitch<1.2 and absf(heard.db-cue.db)<=1. and listener.events&4 and listener.ref.rules.lights==[false,false],"confirmed sound and lights independent for "+key)
		listener.events = 0
		listener.receive(frame)
		check(listener.events==0,"duplicate frame cannot repeat "+key)

func launch(server: bool,rated := true) -> bool:
	host = Session.new()
	host.rated = rated
	guest = Session.new()
	third = Session.new()
	host.port = Invite.PORT+30
	host.local_outfit = {"mask":4,"guard":2,"shoe":5,"glove":8,"sock":2,"surname":"MARTIN","nation":"USA"}
	guest.career.rating = 1222
	guest.career.wins = 3
	guest.rated = not rated
	guest.local_outfit = {"mask":6,"guard":3,"shoe":7,"glove":2,"sock":5,"surname":"ROSSI","nation":"ITA"}
	var intro := Wire.intro(Wire.JOIN,2,1,guest.local_outfit)
	check(intro.size()==Wire.INTRO_BYTES+41 and intro[Wire.INTRO_BYTES+3]==2,"legacy lobby still reads the original glove ID")
	if server:
		dedicated = Room.new()
		dedicated.port = host.port
		if not check(dedicated.listen(true,true)==OK,"bind dedicated server"): return false
	host.host("127.0.0.1",1,server,true)
	if not check(until(func(): return host.state=="Lobby"),"create lobby"): return false
	host.toggle_ready()
	for i in 12: tick()
	check(host.ready==0 and host.world==null,"one player cannot start")
	var bad := Invite.encode("127.0.0.1",host.port,1 if host.token!=1 else 2)
	third.join(bad,0)
	check(until(func(): return third.state=="Error") and host.gear[1]==255,"wrong token rejected")
	third = Session.new()
	guest.join(host.code,2)
	if not check(until(func(): return guest.state=="Lobby" and host.gear==[1,2]),"guest joins by code"): return false
	check(host.rated==rated and guest.rated==rated and guest.ratings==[0,1222] and host.ratings==guest.ratings and host.placements==[0,3],"the host selects the mode and both see the same ratings before Ready")
	check(guest.gear==host.gear and guest.seat==1 and host.seat==0,"roles and kit")
	check(until(func(): return host.outfits==[host.local_outfit,guest.local_outfit] and guest.outfits==host.outfits),"both seats see each other's socks and kit")
	host.receive(PackedByteArray([Wire.SOCKS,3,Wire.Kit.SOCKS.size()]))
	guest.receive(PackedByteArray([Wire.SOCKS,4]))
	check(host.outfits==[host.local_outfit,guest.local_outfit] and guest.outfits==host.outfits,"ignore invalid or truncated sock selections")
	third.join(host.code,0)
	check(until(func(): return third.state=="Error") and guest.state=="Lobby","third fencer rejected")
	host.toggle_ready()
	# The two sockets can receive the roster in either order. toggle_ready
	# inverts the host's last confirmed vote, so wait for both views.
	check(until(func(): return host.ready==1 and guest.ready==1) and guest.world==null and host.world==null,"one Ready does not start the bout")
	host.toggle_ready()
	check(until(func(): return host.ready==0 and guest.ready==0),"cancel ready")
	host.toggle_ready()
	check(until(func(): return host.ready==1 and guest.ready==1),"ready again before the guest leaves")
	var previous_roster := host.roster
	guest.close()
	if not check(until(func(): return host.gear[1]==255 and host.ready==0),"leaving clears both readiness votes"): return false
	check(host.ratings==[0,0] and host.placements==[0,0],"clear departing rating and placements")
	check(host.outfits==[host.local_outfit,Wire.Kit.EMPTY],"clear the departing guest's equipment")
	guest = Session.new()
	guest.join(host.code,2)
	if not check(until(func(): return guest.state=="Lobby" and host.gear[1]==2),"replacement guest joins"): return false
	guest.peer.send(0,PackedByteArray([Wire.SOCKS,255]),Wire.RELIABLE)
	guest.peer.send(0,PackedByteArray([Wire.SOCKS,3,2]),Wire.RELIABLE)
	host.peer.send(0,Wire.vote(previous_roster,true),Wire.RELIABLE)
	for i in 12: tick()
	check(host.ready==0 and host.roster!=previous_roster,"delayed Ready cannot consent to a different opponent")
	guest.toggle_ready()
	check(until(func(): return host.ready==2) and not host.world,"guest first also waits")
	host.toggle_ready()
	return check(until(func(): return host.frame>0 and guest.frame>0) and host.ref.phase=="Salute"
			and guest.ref.phase=="Salute","both Ready start the shared referee")

func play(server: bool) -> void:
	var room := dedicated if server else host.server
	check(host.outfits==[host.local_outfit,Wire.Kit.EMPTY] and guest.outfits==host.outfits,
			"a replacement player with standard kit sees the host's custom kit at bout start")
	if not check(until(func(): return guest.ref.phase=="Fence" and host.ref.phase=="Fence",1800),"reach live fencing"): return
	var attacker := guest if server else host
	var defender := host if server else guest
	var attack := Command.new()
	attack.move.y = 1.
	attack.extension = 1.
	attack.aim = Vector2(0.,1.25)
	var stand := Command.new()
	stand.aim = Vector2(-.78,.7)
	for i in 1300:
		attacker.send_input(attack)
		defender.send_input(stand)
		tick()
		if host.ref.phase=="Halt" and guest.ref.phase=="Halt": break
	var score := [0,1] if server else [1,0]
	check(room.ref.rules.score==score and host.ref.rules.score==score and guest.ref.rules.score==score,
			"real movement and point score for either player on both screens")
	check(host.ref.rules.lights==guest.ref.rules.lights and host.ref.rules.lights[attacker.seat],
			"same scoring light on both screens")
	check(host.world.a.center.distance_to(guest.world.a.center)<.01 and host.world.b.center.distance_to(guest.world.b.center)<.01,
			"same authoritative athlete locations")
	var old := Wire.frame(room.world,room.ref,1,0)
	guest.receive(old)
	check(guest.frame>1 and guest.ref.phase=="Halt","old poses cannot rewind the bout")
	if not check(until(func(): return host.ref.phase=="Fence" and guest.ref.phase=="Fence",2600)
			and host.ref.rules.lights==[false,false] and guest.ref.rules.score==score,
			"both fencers return to en garde and resume with the score intact"): return
	if server:
		room.ref.rules.remaining = 1000
		if not check(until(func(): return guest.ref.phase=="Break" and host.ref.phase=="Break",650),"reach period break"): return
		guest.skip_break()
		for i in 12: tick()
		check(room.skipping==2 and host.ref.phase=="Break","one player cannot skip the break")
		host.skip_break()
		check(until(func(): return guest.ref.rules.period==2 and host.ref.rules.period==2),"both players can skip together")
		room.ref.rules.score = [12,15]
		room.ref.rules.winner = 1
		room.ref.enter("Final salute",.01,"Salut")
		check(until(func(): return host.state=="Finished" and guest.state=="Finished")
				and host.ref.rules.winner==1 and guest.ref.rules.score==[12,15],"final result reaches both peers")
		var previous := Wire.frame(room.world,room.ref,room.clock,0)
		guest.receive(previous)
		check(host.ratings==[960,1040] and host.ratings==guest.ratings and host.rating_change==-40 and guest.rating_change==40,"both seats agree on first rating transfer")
		check(guest.career.wins==1 and host.career.losses==1 and guest.career.scored==15 and host.career.scored==12 and guest.career.conceded==12,"a duplicate result cannot count twice")
		host.toggle_rematch()
		check(until(func(): return guest.rematch==1 and host.rematch==1) and room.ref.phase=="Finished","one vote leaves the result intact")
		host.toggle_rematch()
		check(until(func(): return guest.rematch==0),"withdraw rematch before the second vote")
		guest.toggle_rematch()
		host.toggle_rematch()
		check(until(func(): return guest.state=="Playing" and host.state=="Playing" and room.loaded==3),"same two clients load the rematch")
		guest.receive(previous)
		check(guest.state=="Playing" and guest.ref.rules.score==[0,0] and host.rematch==0,"stale final frame cannot finish a new game")
		check(until(func(): return host.ref.phase=="Fence" and guest.ref.phase=="Fence",1300),"rematch reaches Allez")
		check(guest.rating_change==0 and guest.career.wins==1 and host.career.losses==1,"rematch votes and stale frames preserve the record")
		room.ref.rules.score = [15,9]
		room.ref.rules.winner = 0
		room.ref.enter("Final salute",.01,"Salut")
		check(until(func(): return host.state=="Finished" and guest.state=="Finished") and host.ratings==[1009,991] and guest.ratings==host.ratings and guest.career.losses==1 and host.career.wins==1,"rematch uses new ratings and awards an upset bonus")
		for bout in range(3,7):
			guest.toggle_rematch()
			host.toggle_rematch()
			if not check(until(func(): return host.state=="Playing" and guest.state=="Playing" and room.loaded==3),"load rematch "+str(bout)): return
			var before := host.ratings.duplicate()
			room.ref.rules.score = [15,8]
			room.ref.rules.winner = 0
			room.ref.enter("Final salute",.01,"Salut")
			if not check(until(func(): return host.state=="Finished" and guest.state=="Finished"),"finish rematch "+str(bout)): return
			var count := mini(bout,5)
			check(host.placements==[count,count] and guest.placements==host.placements and host.ratings==guest.ratings,"placement synchronization through bout "+str(bout))
			check((host.career.public_rating()>0)==(bout>=5) and (guest.career.public_rating()>0)==(bout>=5),"both ranks revealed at five")
			check(host.rating_change==Session.Career.delta(before[0],before[1],true,bout-1) and guest.rating_change==-host.rating_change,"matching adjustments across placement boundary")
		guest.close()
		host.close()
		check(until(func(): return not room.world and room.players==[null,null]),"both clients can leave together")
		host = Session.new()
		host.port = room.port
		host.host("127.0.0.1",0,true)
		check(until(func(): return host.state=="Lobby") and host.ready==0 and host.gear==[0,255],
				"the next host gets a fresh room on the same server")
	else:
		guest.close()
		check(until(func(): return host.state=="Error"),"disconnect ends the live bout")
		check(host.career.rating==0 and guest.career.rating==0 and host.placements==[0,0],"unfinished bouts leave no record")

func _initialize() -> void:
	codec()
	preload("res://tests/netcode.gd").new().run(check)
	for blocked in [false,true]:
		var directory := preload("res://tests/rendezvous.gd").new()
		directory.run(check,blocked)
		directory.close()
	if launch(false,false):
		host.server.ref.rules.score = [15,7]
		host.server.ref.rules.winner = 0
		host.server.ref.enter("Final salute",.01,"Salut")
		check(until(func(): return host.state=="Finished" and guest.state=="Finished") and host.career.wins==0 and guest.career.losses==0 and host.ratings==[0,0] and guest.ratings==[0,0] and host.placements==[0,0] and guest.placements==[0,0],"a completed friendly affects neither record")
	host.close()
	guest.close()
	third.close()
	for remote in [false,true]:
		if launch(remote): play(remote)
		host.close()
		guest.close()
		third.close()
		if dedicated: dedicated.close()
	print(checks," multiplayer checks, ",errors," failures")
	quit(int(errors>0))
