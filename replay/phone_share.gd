extends Node
## Local Wi-Fi HTTP server for zero-account "Send to Phone" sharing.
## Starts listening immediately when Export Studio opens so the inline QR code
## is visible at 0 ms, renders on-demand with live progress if scanned before
## a desktop export, and serves HTTP 206 byte-range video for iOS Safari.
const Invite = preload("res://network/invite.gd")

signal clip_requested

const CHUNK_BYTES := 65536

class ClientConn:
	var peer: StreamPeerTCP
	var req_buf := PackedByteArray()
	var send_buf := PackedByteArray()
	var send_offset := 0
	var sending := false
	var born_ms := 0

var server := TCPServer.new()
var clients: Array[ClientConn] = []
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

func is_session_open() -> bool:
	return server.is_listening() and port>0 and not token.is_empty()

func is_active() -> bool:
	return is_session_open()

func has_ready_clip() -> bool:
	return clip_ready and not clip_bytes.is_empty()

func available_ips() -> PackedStringArray:
	return Invite.addresses()

func current_url() -> String:
	if not is_session_open(): return ""
	return "http://%s:%d/%s"%[active_ip,port,token]

func select_ip(ip: String) -> String:
	if ip.strip_edges().is_empty(): return current_url()
	active_ip = ip.strip_edges()
	return current_url()

func ensure_session(preferred_ip := "") -> String:
	if token.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var alphabet := "abcdefghjkmnpqrstuvwxyz23456789"
		for _i in 6:
			token += alphabet[rng.randi_range(0,alphabet.length()-1)]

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
		if not bound:
			stop()
			return ""

	var ips := available_ips()
	if not preferred_ip.is_empty() and ips.has(preferred_ip):
		active_ip = preferred_ip
	elif active_ip.is_empty() or not ips.has(active_ip):
		active_ip = ips[0]
	return current_url()

func set_pending_clip(caption: String) -> void:
	clip_bytes = PackedByteArray()
	clip_ready = false
	generating = false
	gen_progress = 0
	gen_error = ""
	caption_text = caption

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
	return true

func serve_clip(file_path: String,caption: String,preferred_ip := "") -> String:
	var url := ensure_session(preferred_ip)
	if url.is_empty() or not set_ready_clip(file_path,caption):
		return ""
	return url

func stop() -> void:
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

func _exit_tree() -> void:
	stop()

func _process(_dt: float) -> void:
	if not server.is_listening(): return
	while server.is_connection_available():
		var peer := server.take_connection()
		if peer:
			peer.set_no_delay(true)
			var conn := ClientConn.new()
			conn.peer = peer
			conn.born_ms = Time.get_ticks_msec()
			clients.append(conn)

	var now := Time.get_ticks_msec()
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
<title>Double Touch — Share Highlight</title>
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
.apps{display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;margin-top:6px}
.app{padding:11px 6px;border-radius:9px;background:#0b1c30;border:1px solid #2e4661;color:#fff;text-align:center;text-decoration:none;font-size:13px;font-weight:600}
.hint{color:#9fb5cc;font-size:12.5px;line-height:1.4;margin:10px 0 6px;text-align:center}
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
  <a class="btn primary" id="dlBtn" href="%s/download" download="%s">Save / Share Video (.mp4)</a>
</div>
<textarea id="capBox" class="cap" rows="3" readonly>%s</textarea>
<button class="btn" type="button" onclick="copyCap()">Copy Caption &amp; Game Link</button>
<div id="toast"></div>
<div class="hint">After saving the video to Photos/Gallery, open any app:</div>
<div class="apps">
  <a class="app" href="https://www.tiktok.com/upload">TikTok</a>
  <a class="app" href="instagram://camera">Instagram</a>
  <a class="app" href="youtube://">YouTube</a>
</div>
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
    if(d.error){
      document.getElementById('prepMsg').textContent=d.error;
      return;
    }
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
    } else {
      setTimeout(poll,220);
    }
  }).catch(function(){ setTimeout(poll,400); });
}
if(!isReady) setTimeout(poll,200);
</script>
</body>
</html>""" % [title_txt,prep_disp,init_pct,init_pct,ready_disp,vid_src,base,esc_file,esc_cap,base,ready_js]
