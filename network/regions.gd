extends RefCounted
## A region is an operator-approved noray instance. IDs are stable across
## releases. Never accept an arbitrary service hostname from an invitation.
const DEFAULT := "foxssake.studio"
const LIMIT_MS := 1450
var entries: Dictionary = ProjectSettings.get_setting("network/epee/regions",{})
var pending := {}
var times := {}
var stop := 0
var chosen := -1
var control_port := 8890

func _init() -> void:
	entries = entries.duplicate()
	if not entries.has(0): entries[0] = DEFAULT

func start() -> void:
	if entries.size()==1:
		chosen = 0
		return
	stop = Time.get_ticks_msec()+LIMIT_MS
	for id in entries:
		if typeof(id)!=TYPE_INT or id<0 or id>=32 or typeof(entries[id])!=TYPE_STRING: continue
		var lookup := IP.resolve_hostname_queue_item(entries[id],IP.TYPE_IPV4)
		if lookup>=0: pending[id] = {"lookup":lookup,"stream":StreamPeerTCP.new(),"began":0}

func discard(id: int) -> void:
	var item: Dictionary = pending[id]
	if item.lookup>=0: IP.erase_resolve_item(item.lookup)
	item.stream.disconnect_from_host()
	pending.erase(id)

func close() -> void:
	for id in pending.keys(): discard(id)

func best() -> int:
	var fastest := -1
	for id in times:
		if fastest<0 or times[id]<times[fastest]: fastest = id
	return fastest

func poll() -> void:
	if chosen>=0: return
	var now := Time.get_ticks_msec()
	for id in pending.keys():
		var item: Dictionary = pending[id]
		var stream: StreamPeerTCP = item.stream
		if item.lookup>=0:
			var status := IP.get_resolve_item_status(item.lookup)
			if status==IP.RESOLVER_STATUS_WAITING: continue
			if status!=IP.RESOLVER_STATUS_DONE:
				discard(id)
				continue
			var ip := IP.get_resolve_item_address(item.lookup)
			IP.erase_resolve_item(item.lookup)
			item.lookup = -1
			item.began = now
			if stream.connect_to_host(ip,control_port)!=OK: discard(id)
			continue
		stream.poll()
		if stream.get_status()==StreamPeerTCP.STATUS_CONNECTING: continue
		if stream.get_status()==StreamPeerTCP.STATUS_CONNECTED: times[id] = now-item.began
		discard(id)
	if pending.is_empty() or now>=stop:
		close()
		chosen = maxi(0,best())
