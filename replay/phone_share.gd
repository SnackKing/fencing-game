extends Node
## Zero-storage "Send to Phone" highlight streamer.
## Primary mode: QR opens https://snackking.github.io/fencing-game/s/#<token> (a
## browser-trusted HTTPS Secure Context) and beams the rendered MP4 directly into
## mobile browser RAM over WebRTC DataChannel, unlocking navigator.share({ files })
## (Android & iOS native system Share Sheet -> TikTok, Instagram, YouTube with
## zero saved phone storage). Falls back to local LAN HTTP when completely offline.
const Invite = preload("res://network/invite.gd")
const DirectLink = preload("res://network/direct_link.gd")

signal clip_requested
signal url_changed
signal signal_out(cid: String,payload: Dictionary)

const HTTPS_SHARE_BASE := "https://snackking.github.io/fencing-game/s/#"
const NTFY_HTTPS := "https://ntfy.sh/"
const NTFY_WSS := "wss://ntfy.sh/"
const CHUNK_BYTES := 65536
const RTC_CHUNK_BYTES := 16000
const STUN_URLS := ["stun:stun.cloudflare.com:3478","stun:stun.l.google.com:19302"]

class ClientConn:
	var peer: StreamPeerTCP
	var req_buf := PackedByteArray()
	var send_buf := PackedByteArray()
	var send_offset := 0
	var sending := false
	var born_ms := 0

class RtcPeer:
	var cid := ""
	var rtc: WebRTCPeerConnection
	var channel: WebRTCDataChannel
	var local_sdp := ""
	var local_cands: Array = []
	var bundle_sent := false
	var bundle_deadline_ms := 0
	var remote_set := false
	var pending_remote_cands: Array = []
	var meta_sent := false
	var send_offset := 0
	var eof_sent := false
	var last_progress_sent := -1
	var born_ms := 0

var server := TCPServer.new()
var clients: Array[ClientConn] = []
var rtc_peers := {}
var ws_signal: WebSocketPeer
var ws_ever_opened := false
var ws_retries := 0
var ws_failed_offline := false
var http_poster: HTTPRequest
var post_queue: Array = []
var post_busy := false

var allow_headless_network := false
var local_rtc_test := false
var force_lan_only := false

var clip_bytes := PackedByteArray()
var clip_filename := "Double-Touch-Highlight.mp4"
var caption_text := ""
var clip_ready := false
var generating := false
var gen_progress := 0
var gen_error := ""
var token := ""
var port := 0
var active_ip := ""

func _ready() -> void:
	http_poster = HTTPRequest.new()
	http_poster.timeout = 8.0
	add_child(http_poster)
	http_poster.request_completed.connect(_on_post_completed)

func is_https_mode() -> bool:
	return DirectLink.available() and not force_lan_only and not ws_failed_offline

func is_session_open() -> bool:
	return not token.is_empty() and (server.is_listening() or is_https_mode())

func is_active() -> bool:
	return is_session_open()

func has_ready_clip() -> bool:
	return clip_ready and not clip_bytes.is_empty()

func available_ips() -> PackedStringArray:
	return Invite.addresses()

func lan_url() -> String:
	if not server.is_listening() or port<=0 or token.is_empty(): return ""
	return "http://%s:%d/%s"%[active_ip,port,token]

func current_url() -> String:
	if not is_session_open(): return ""
	if is_https_mode():
		return HTTPS_SHARE_BASE+token
	return lan_url()

func select_ip(ip: String) -> String:
	if ip.strip_edges().is_empty(): return current_url()
	active_ip = ip.strip_edges()
	return current_url()

func _should_connect_remote_signaling() -> bool:
	if not is_https_mode() or local_rtc_test: return false
	if DisplayServer.get_name()=="headless" and not allow_headless_network: return false
	return true

func _open_signaling_ws() -> void:
	if not _should_connect_remote_signaling() or token.is_empty(): return
	ws_signal = WebSocketPeer.new()
	var ws_url := "%sdt2_%s_h/ws"%[NTFY_WSS,token]
	if ws_signal.connect_to_url(ws_url)!=OK:
		ws_signal = null
		_handle_ws_failure()

func _handle_ws_failure() -> void:
	if ws_ever_opened or ws_retries<1:
		ws_retries += 1
		if is_inside_tree():
			get_tree().create_timer(0.8).timeout.connect(func():
				if is_session_open() and ws_signal==null and not ws_failed_offline:
					_open_signaling_ws())
		return
	if not ws_failed_offline and server.is_listening():
		ws_failed_offline = true
		url_changed.emit()

func ensure_session(preferred_ip := "") -> String:
	var fresh_token := token.is_empty()
	if fresh_token:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var alphabet := "abcdefghjkmnpqrstuvwxyz23456789"
		for _i in 8:
			token += alphabet[rng.randi_range(0,alphabet.length()-1)]
		ws_ever_opened = false
		ws_retries = 0
		ws_failed_offline = false

	if not server.is_listening():
		var bound := false
		for candidate_port in range(49180,49260):
			if server.listen(candidate_port,"0.0.0.0")==OK:
				port = candidate_port
				bound = true
				break
		if not bound and server.listen(0,"0.0.0.0")==OK:
			port = server.get_local_port()
			bound = port>0
		if not bound and not DirectLink.available():
			stop()
			return ""

	var ips := available_ips()
	if not preferred_ip.is_empty() and ips.has(preferred_ip):
		active_ip = preferred_ip
	elif active_ip.is_empty() or not ips.has(active_ip):
		active_ip = ips[0]

	if (fresh_token or ws_signal==null) and _should_connect_remote_signaling():
		_open_signaling_ws()
	return current_url()

func _reset_incomplete_rtc_transfers() -> void:
	for p in rtc_peers.values():
		if not p.eof_sent:
			p.meta_sent = false
			p.send_offset = 0
			p.last_progress_sent = -1

func set_pending_clip(caption: String) -> void:
	clip_bytes = PackedByteArray()
	clip_ready = false
	generating = false
	gen_progress = 0
	gen_error = ""
	caption_text = caption
	_reset_incomplete_rtc_transfers()

func set_generating_progress(pct: int) -> void:
	generating = true
	gen_error = ""
	gen_progress = clampi(pct,1,99)

func set_generation_failed(msg: String) -> void:
	generating = false
	clip_ready = false
	gen_error = msg

func set_ready_clip(file_path: String,caption: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(file_path)
	if bytes.is_empty():
		set_generation_failed("Could not encode video.")
		return false
	clip_bytes = bytes
	clip_filename = file_path.get_file()
	if not clip_filename.ends_with(".mp4") and not clip_filename.ends_with(".mov"):
		clip_filename += ".mp4"
	caption_text = caption
	clip_ready = true
	generating = false
	gen_progress = 100
	gen_error = ""
	_reset_incomplete_rtc_transfers()
	return true

func serve_clip(file_path: String,caption: String,preferred_ip := "") -> String:
	var url := ensure_session(preferred_ip)
	if url.is_empty() or not set_ready_clip(file_path,caption):
		return ""
	return url

func _close_all_rtc_peers() -> void:
	for p in rtc_peers.values():
		_close_single_rtc_peer(p)
	rtc_peers.clear()

func stop() -> void:
	_close_all_rtc_peers()
	if ws_signal:
		ws_signal.close()
		ws_signal = null
	post_queue.clear()
	if http_poster and post_busy:
		http_poster.cancel_request()
		post_busy = false
	for c in clients:
		if c.peer: c.peer.disconnect_from_host()
	clients.clear()
	if server.is_listening():
		server.stop()
	port = 0
	token = ""
	clip_bytes = PackedByteArray()
	clip_ready = false
	generating = false
	gen_progress = 0
	gen_error = ""
	ws_ever_opened = false
	ws_retries = 0
	ws_failed_offline = false

func _exit_tree() -> void:
	stop()

func _on_post_completed(_result: int,_code: int,_headers: PackedStringArray,_body: PackedByteArray) -> void:
	post_busy = false
	_pump_post_queue()

func _pump_post_queue() -> void:
	if post_busy or post_queue.is_empty() or not http_poster: return
	var item: Array = post_queue.pop_front()
	var url: String = item[0]
	var body: String = item[1]
	post_busy = true
	if http_poster.request(url,["Content-Type: application/json"],HTTPClient.METHOD_POST,body)!=OK:
		post_busy = false

func _emit_signal_to_phone(cid: String,payload: Dictionary) -> void:
	signal_out.emit(cid,payload)
	if local_rtc_test or token.is_empty() or cid.is_empty(): return
	if DisplayServer.get_name()=="headless" and not allow_headless_network: return
	var url := "%sdt2_%s_%s"%[NTFY_HTTPS,token,cid]
	post_queue.append([url,JSON.stringify(payload)])
	_pump_post_queue()

func handle_signal_message(pl: Dictionary) -> void:
	var kind := str(pl.get("kind",""))
	var cid := str(pl.get("cid","")).strip_edges()
	if cid.is_empty() or cid.length()>24: return
	if kind=="ready":
		# Kick off clip rendering immediately in parallel with WebRTC ICE negotiation.
		_trigger_render_if_needed()
		_start_rtc_peer(cid)
	elif kind=="answer" and rtc_peers.has(cid):
		var p: RtcPeer = rtc_peers[cid]
		var sdp := str(pl.get("sdp",""))
		if not p.remote_set and not sdp.is_empty() and p.rtc:
			if p.rtc.set_remote_description("answer",sdp)==OK:
				p.remote_set = true
				var all_cands: Array = []
				var incoming = pl.get("cands",[])
				if typeof(incoming)==TYPE_ARRAY: all_cands.append_array(incoming)
				all_cands.append_array(p.pending_remote_cands)
				p.pending_remote_cands.clear()
				for c in all_cands:
					if typeof(c)==TYPE_ARRAY and c.size()>=3 and not str(c[2]).is_empty():
						p.rtc.add_ice_candidate(str(c[0]) if not str(c[0]).is_empty() else "0",int(c[1]),str(c[2]))
	elif kind=="ice" and rtc_peers.has(cid):
		var p: RtcPeer = rtc_peers[cid]
		var ic = pl.get("cand",[])
		if typeof(ic)==TYPE_ARRAY and ic.size()>=3 and not str(ic[2]).is_empty():
			if p.remote_set and p.rtc:
				p.rtc.add_ice_candidate(str(ic[0]) if not str(ic[0]).is_empty() else "0",int(ic[1]),str(ic[2]))
			else:
				p.pending_remote_cands.append(ic)

func _start_rtc_peer(cid: String) -> void:
	if not DirectLink.available(): return
	if rtc_peers.has(cid):
		var old: RtcPeer = rtc_peers[cid]
		_close_single_rtc_peer(old)
		rtc_peers.erase(cid)
	while rtc_peers.size()>=4:
		var oldest_key := str(rtc_peers.keys()[0])
		var old_p: RtcPeer = rtc_peers[oldest_key]
		_close_single_rtc_peer(old_p)
		rtc_peers.erase(oldest_key)

	var p := RtcPeer.new()
	p.cid = cid
	p.born_ms = Time.get_ticks_msec()
	p.rtc = WebRTCPeerConnection.new()
	var cfg := {} if local_rtc_test else {"iceServers":[{"urls":STUN_URLS}]}
	if p.rtc.initialize(cfg)!=OK:
		return
	p.channel = p.rtc.create_data_channel("clip",{"negotiated":true,"id":1,"ordered":true})
	if not p.channel:
		p.rtc.close()
		return
	var wait_ms := 15 if local_rtc_test else 220
	p.rtc.session_description_created.connect(_on_rtc_session_desc.bind(cid,wait_ms))
	p.rtc.ice_candidate_created.connect(_on_rtc_ice_cand.bind(cid,wait_ms))
	rtc_peers[cid] = p
	if p.rtc.create_offer()!=OK:
		_close_single_rtc_peer(p)
		rtc_peers.erase(cid)

func _on_rtc_session_desc(type: String,sdp: String,cid: String,wait_ms: int) -> void:
	if not rtc_peers.has(cid): return
	var p: RtcPeer = rtc_peers[cid]
	if not p.rtc or p.rtc.set_local_description(type,sdp)!=OK: return
	p.local_sdp = sdp
	if p.bundle_deadline_ms==0:
		p.bundle_deadline_ms = Time.get_ticks_msec()+wait_ms

func _on_rtc_ice_cand(mid: String,idx: int,cand: String,cid: String,wait_ms: int) -> void:
	if not rtc_peers.has(cid) or cand.is_empty(): return
	var p: RtcPeer = rtc_peers[cid]
	var item := [mid if not mid.is_empty() else "0",idx,cand]
	if not p.bundle_sent:
		p.local_cands.append(item)
		if p.bundle_deadline_ms==0:
			p.bundle_deadline_ms = Time.get_ticks_msec()+wait_ms
	else:
		_emit_signal_to_phone(cid,{"kind":"ice","cand":item})

func _close_single_rtc_peer(p: RtcPeer) -> void:
	if p.channel:
		p.channel.close()
		p.channel = null
	if p.rtc:
		p.rtc.close()
		p.rtc = null

static func _dc_send_json(ch: WebRTCDataChannel,obj: Dictionary) -> bool:
	var raw := JSON.stringify(obj).to_utf8_buffer()
	var pkt := PackedByteArray([0x10])
	pkt.append_array(raw)
	return ch.put_packet(pkt)==OK

func _poll_signaling_ws() -> void:
	if not ws_signal: return
	ws_signal.poll()
	var st := ws_signal.get_ready_state()
	if st==WebSocketPeer.STATE_OPEN:
		ws_ever_opened = true
		ws_retries = 0
		while ws_signal.get_available_packet_count()>0:
			var txt := ws_signal.get_packet().get_string_from_utf8()
			var outer = JSON.parse_string(txt)
			if typeof(outer)!=TYPE_DICTIONARY or str(outer.get("event",""))!="message":
				continue
			var pl = JSON.parse_string(str(outer.get("message","")))
			if typeof(pl)==TYPE_DICTIONARY:
				handle_signal_message(pl)
	elif st==WebSocketPeer.STATE_CLOSED:
		ws_signal = null
		_handle_ws_failure()

func _poll_rtc_peers(now: int) -> void:
	var stale: Array[String] = []
	for cid in rtc_peers.keys():
		var p: RtcPeer = rtc_peers[cid]
		if now-p.born_ms>180000:
			stale.append(cid)
			continue
		if not p.bundle_sent and not p.local_sdp.is_empty() and p.bundle_deadline_ms>0 and now>=p.bundle_deadline_ms:
			p.bundle_sent = true
			_emit_signal_to_phone(p.cid,{"kind":"offer","sdp":p.local_sdp,"cands":p.local_cands})
		if not p.rtc: continue
		p.rtc.poll()
		if not p.channel or p.channel.get_ready_state()!=WebRTCDataChannel.STATE_OPEN:
			continue
		if not has_ready_clip():
			if not gen_error.is_empty():
				if p.last_progress_sent!=-999 and _dc_send_json(p.channel,{"state":"error","error":gen_error}):
					p.last_progress_sent = -999
			else:
				_trigger_render_if_needed()
				var cur_p := maxi(2,gen_progress)
				if cur_p!=p.last_progress_sent and _dc_send_json(p.channel,{"state":"rendering","progress":cur_p,"caption":caption_text}):
					p.last_progress_sent = cur_p
		else:
			if not p.meta_sent:
				var mime := "video/quicktime" if clip_filename.ends_with(".mov") else "video/mp4"
				if _dc_send_json(p.channel,{"state":"meta","size":clip_bytes.size(),"filename":clip_filename,"mime":mime,"caption":caption_text}):
					p.meta_sent = true
					p.send_offset = 0
					p.eof_sent = false
			if p.meta_sent and not p.eof_sent:
				for _chunk_i in 32:
					if p.send_offset>=clip_bytes.size() or p.channel.get_buffered_amount()>=262144:
						break
					var end_i := mini(p.send_offset+RTC_CHUNK_BYTES,clip_bytes.size())
					var pkt := PackedByteArray([0x01])
					pkt.append_array(clip_bytes.slice(p.send_offset,end_i))
					if p.channel.put_packet(pkt)!=OK:
						break
					p.send_offset = end_i
				if p.send_offset>=clip_bytes.size() and p.channel.get_buffered_amount()==0:
					if p.channel.put_packet(PackedByteArray([0x02]))==OK:
						p.eof_sent = true
	for dead_id in stale:
		var dp: RtcPeer = rtc_peers[dead_id]
		_close_single_rtc_peer(dp)
		rtc_peers.erase(dead_id)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	_poll_signaling_ws()
	_pump_post_queue()
	if not rtc_peers.is_empty():
		_poll_rtc_peers(now)
	if not server.is_listening(): return
	while server.is_connection_available():
		var peer := server.take_connection()
		if peer:
			peer.set_no_delay(true)
			var conn := ClientConn.new()
			conn.peer = peer
			conn.born_ms = now
			clients.append(conn)

	for i in range(clients.size()-1,-1,-1):
		var c := clients[i]
		c.peer.poll()
		var st := c.peer.get_status()
		if st==StreamPeerTCP.STATUS_NONE or st==StreamPeerTCP.STATUS_ERROR or (now-c.born_ms>30000 and not c.sending):
			c.peer.disconnect_from_host()
			clients.remove_at(i)
			continue
		if st!=StreamPeerTCP.STATUS_CONNECTED:
			continue
		if not c.sending:
			var avail := c.peer.get_available_bytes()
			if avail>0:
				var pair := c.peer.get_partial_data(avail)
				if pair[0]==OK and pair[1].size()>0:
					c.req_buf.append_array(pair[1])
			var req_str := c.req_buf.get_string_from_utf8()
			var header_end := req_str.find("\r\n\r\n")
			if header_end>=0:
				c.send_buf = _build_http_response(req_str.left(header_end))
				c.send_offset = 0
				c.sending = true
		if c.sending:
			for _chunk_i in 8:
				var rem := c.send_buf.size()-c.send_offset
				if rem<=0:
					c.peer.disconnect_from_host()
					clients.remove_at(i)
					break
				var slice := c.send_buf.slice(c.send_offset,c.send_offset+mini(CHUNK_BYTES,rem))
				var res := c.peer.put_partial_data(slice)
				if res[0]!=OK:
					c.peer.disconnect_from_host()
					clients.remove_at(i)
					break
				var sent: int = int(res[1])
				c.send_offset += sent
				if sent<slice.size():
					break

func _trigger_render_if_needed() -> void:
	if not clip_ready and not generating:
		generating = true
		gen_progress = 2
		gen_error = ""
		call_deferred("emit_signal","clip_requested")

func _build_http_response(raw_headers: String) -> PackedByteArray:
	var lines := raw_headers.split("\r\n")
	if lines.is_empty(): return _simple_resp("400 Bad Request","text/plain","Bad request")
	var first := lines[0].split(" ")
	if first.size()<2: return _simple_resp("400 Bad Request","text/plain","Bad request")
	var method := first[0].to_upper()
	var path := first[1].split("?")[0]
	var base := "/"+token
	if token.is_empty() or (path!=base and not path.begins_with(base+"/")):
		return _simple_resp("404 Not Found","text/plain","Clip expired or link invalid.")

	var mime := "video/quicktime" if clip_filename.ends_with(".mov") else "video/mp4"
	if path==base:
		_trigger_render_if_needed()
		var html := _mobile_page_html(base)
		return _raw_resp("200 OK",["Content-Type: text/html; charset=utf-8","Cache-Control: no-store"],html.to_utf8_buffer(),method=="HEAD")

	if path==base+"/status":
		var payload := JSON.stringify({
			"ready": has_ready_clip(),
			"progress": 100 if has_ready_clip() else gen_progress,
			"filename": clip_filename,
			"error": gen_error
		})
		return _raw_resp("200 OK",["Content-Type: application/json; charset=utf-8","Cache-Control: no-store"],payload.to_utf8_buffer(),method=="HEAD")

	if not has_ready_clip():
		_trigger_render_if_needed()
		return _raw_resp("503 Service Unavailable",["Content-Type: text/plain; charset=utf-8","Retry-After: 1","Cache-Control: no-store"],"Preparing clip...".to_utf8_buffer(),method=="HEAD")

	if path==base+"/download":
		var hdrs := [
			"Content-Type: "+mime,
			"Content-Disposition: attachment; filename=\"%s\""%clip_filename,
			"Accept-Ranges: bytes",
			"Cache-Control: no-store"
		]
		return _raw_resp("200 OK",hdrs,clip_bytes,method=="HEAD")

	if path==base+"/video":
		var total := clip_bytes.size()
		var range_hdr := ""
		for l in lines:
			if l.to_lower().begins_with("range:"):
				range_hdr = l.substr(6).strip_edges()
				break
		if range_hdr.to_lower().begins_with("bytes="):
			var spec := range_hdr.substr(6).split(",")[0].strip_edges()
			var parts := spec.split("-")
			var start_b := 0
			var end_b := total-1
			if parts.size()==2:
				if parts[0].is_empty() and not parts[1].is_empty():
					start_b = maxi(0,total-int(parts[1]))
				else:
					start_b = clampi(int(parts[0]),0,maxi(0,total-1))
					if not parts[1].is_empty():
						end_b = clampi(int(parts[1]),start_b,total-1)
			var slice := clip_bytes.slice(start_b,end_b+1)
			var hdrs := [
				"Content-Type: "+mime,
				"Accept-Ranges: bytes",
				"Content-Range: bytes %d-%d/%d"%[start_b,end_b,total],
				"Cache-Control: no-store"
			]
			return _raw_resp("206 Partial Content",hdrs,slice,method=="HEAD")
		return _raw_resp("200 OK",["Content-Type: "+mime,"Accept-Ranges: bytes","Cache-Control: no-store"],clip_bytes,method=="HEAD")

	return _simple_resp("404 Not Found","text/plain","Not found")

static func _simple_resp(status: String,ctype: String,text: String) -> PackedByteArray:
	return _raw_resp(status,["Content-Type: "+ctype+"; charset=utf-8"],text.to_utf8_buffer(),false)

static func _raw_resp(status: String,extra_headers: Array,body: PackedByteArray,head_only: bool) -> PackedByteArray:
	var h := "HTTP/1.1 %s\r\n"%status
	for line in extra_headers:
		h += str(line)+"\r\n"
	h += "Content-Length: %d\r\nConnection: close\r\n\r\n"%body.size()
	var out := h.to_utf8_buffer()
	if not head_only:
		out.append_array(body)
	return out

static func _html_escape(s: String) -> String:
	return s.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("\"","&quot;")

func _mobile_page_html(base: String) -> String:
	var ready_now := has_ready_clip()
	var esc_cap := _html_escape(caption_text)
	var esc_file := _html_escape(clip_filename)
	var title_txt := "Double Touch  ·  Highlight Ready" if ready_now else "Double Touch  ·  Preparing Clip…"
	var prep_disp := "none" if ready_now else "block"
	var ready_disp := "block" if ready_now else "none"
	var vid_src := (base+"/video") if ready_now else ""
	var init_pct := 100 if ready_now else maxi(2,gen_progress)
	var ready_js := "true" if ready_now else "false"
	return """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<title>Double Touch — Share Highlight (Offline LAN)</title>
<style>
*{box-sizing:border-box;margin:0;padding:0;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif}
body{background:#050d18;color:#fff;padding:18px 16px 36px;max-width:460px;margin:0 auto}
.brand{color:#ffce74;font-size:13px;font-weight:700;letter-spacing:1.4px;text-transform:uppercase;text-align:center;margin-bottom:14px}
.prep{background:#091728;border:1px solid #243b54;border-radius:12px;padding:24px 18px;text-align:center;margin-bottom:14px}
.prep-title{font-size:15px;font-weight:600;color:#fff;margin-bottom:12px}
.bar{width:100%%;height:8px;background:#13263b;border-radius:4px;overflow:hidden;margin-bottom:8px}
.fill{height:100%%;background:#56efbc;transition:width .2s ease}
.prep-sub{font-size:12.5px;color:#9fb5cc}
video{width:100%%;max-height:54vh;background:#000;border-radius:12px;border:1px solid #1f354d;display:block;margin-bottom:14px}
.btn{display:flex;align-items:center;justify-content:center;width:100%%;padding:14px 16px;border-radius:10px;font-size:16px;font-weight:600;text-decoration:none;border:1px solid #3e5772;background:#0d2138;color:#fff;margin-bottom:10px;cursor:pointer}
.btn.primary{background:#183b59;border:2px solid #56efbc;color:#56efbc}
.cap{width:100%%;background:#091728;color:#c9daec;border:1px solid #243b54;border-radius:8px;padding:10px;font-size:13px;line-height:1.35;margin-bottom:8px;resize:none}
#toast{color:#56efbc;font-size:13px;text-align:center;min-height:18px;margin-bottom:4px;font-weight:600}
</style>
</head>
<body>
<div class="brand" id="hdr">%s</div>
<div class="prep" id="prepBox" style="display:%s">
  <div class="prep-title" id="prepMsg">Rendering 60 fps HD clip… %d%%</div>
  <div class="bar"><div class="fill" id="pFill" style="width:%d%%"></div></div>
  <div class="prep-sub">Video appears automatically in ~2 seconds</div>
</div>
<div id="readyBox" style="display:%s">
  <video id="vidEl" controls playsinline autoplay muted loop src="%s"></video>
  <a class="btn primary" id="dlBtn" href="%s/download" download="%s">Download Video (.mp4)</a>
</div>
<textarea id="capBox" class="cap" rows="3" readonly>%s</textarea>
<button class="btn" type="button" onclick="copyCap()">Copy Caption &amp; Game Link</button>
<div id="toast"></div>
<script>
var BASE="%s",isReady=%s;
function copyCap(){
  var el=document.getElementById('capBox');
  el.focus(); el.select(); el.setSelectionRange(0,9999);
  var ok=false;
  try{ ok=document.execCommand('copy'); }catch(e){}
  if(!ok && navigator.clipboard){ navigator.clipboard.writeText(el.value); ok=true; }
  document.getElementById('toast').textContent = ok ? 'Copied caption! Paste in your post.' : 'Tap & hold text above to copy.';
}
function poll(){
  if(isReady) return;
  fetch(BASE+'/status?t='+Date.now()).then(function(r){return r.json();}).then(function(d){
    if(d.error){ document.getElementById('prepMsg').textContent=d.error; return; }
    var p=Math.max(2,Math.min(100,d.progress||2));
    document.getElementById('pFill').style.width=p+'%%';
    document.getElementById('prepMsg').textContent='Rendering 60 fps HD clip… '+p+'%%';
    if(d.ready){
      isReady=true;
      document.getElementById('hdr').textContent='Double Touch  ·  Highlight Ready';
      document.getElementById('prepBox').style.display='none';
      var v=document.getElementById('vidEl');
      var dl=document.getElementById('dlBtn');
      if(d.filename) dl.setAttribute('download',d.filename);
      dl.href=BASE+'/download';
      v.src=BASE+'/video';
      document.getElementById('readyBox').style.display='block';
      v.load();
      var pr=v.play(); if(pr&&pr.catch) pr.catch(function(){});
    } else { setTimeout(poll,220); }
  }).catch(function(){ setTimeout(poll,400); });
}
if(!isReady) setTimeout(poll,200);
</script>
</body>
</html>""" % [title_txt,prep_disp,init_pct,init_pct,ready_disp,vid_src,base,esc_file,esc_cap,base,ready_js]
