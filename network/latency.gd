extends RefCounted
## Server timed probes measure each leg independently. The embedded host
## has no network leg of its own. Show both players the same path RTT.
const Wire = preload("res://network/wire.gd")
var next := 0
var samples := [-1,-1]
var waiting := [-1,-1]
var sent := [0,0]
var sequence := 0
var recent := [[],[]]

func reset() -> void:
	next = 0
	samples = [-1,-1]
	waiting = [-1,-1]
	recent = [[],[]]

func poll(players: Array,embedded: bool) -> void:
	var now := Time.get_ticks_msec()
	if now<next or not players[0] or not players[1]: return
	next = now+(350 if recent[1].size()<4 else 750)
	sequence += 1
	var ping := PackedByteArray([Wire.PING,0,0,0,0])
	ping.encode_u32(1,sequence)
	for i in 2:
		if i==0 and embedded:
			samples[0] = 0
			continue
		waiting[i] = sequence
		sent[i] = now
		players[i].send(1,ping,0)

func accept(i: int,data: PackedByteArray,players: Array) -> void:
	if data.size()!=5 or data.decode_u32(1)!=waiting[i]: return
	waiting[i] = -1
	var ms := clampi(Time.get_ticks_msec()-sent[i],1,2000)
	# The first ping can include loading or a menu rebuild. Keep an isolated
	# stall from distorting either the display or the rollback window.
	recent[i].append(ms)
	if recent[i].size()>5: recent[i].pop_front()
	var sorted: Array = recent[i].duplicate()
	sorted.sort()
	samples[i] = sorted[(sorted.size()-1)>>1]
	if samples.min()<0 or not players[0] or not players[1]: return
	var info := PackedByteArray([Wire.LATENCY,0,0,0,0])
	for j in 2: info.encode_u16(1+j*2,samples[j])
	for player in players: player.send(1,info,0)
