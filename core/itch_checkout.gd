extends Node
## One short-lived itch.io sign-in. The browser returns an authorization code,
## never a payment decision. Only the HTTPS ownership response can confirm it.
signal changed
signal verified(product_id: int)
enum Phase { IDLE, LOGIN, EXCHANGE, CHECK, PAYMENT }
const SCOPE := "game:view:ownership"
const API := "https://api.itch.io"
const CALLBACK := "/itch/callback"
const RETRY := "If you paid, use Restore purchase with the same itch.io account."
const MAX_REQUEST := 16384

var phase := Phase.IDLE
var message := ""
var product_id := int(ProjectSettings.get_setting("supporter/pack_id",0))
var product_url := str(ProjectSettings.get_setting("supporter/pack_url","")).strip_edges().trim_suffix("/")
var client_id := str(ProjectSettings.get_setting("supporter/client_id","")).strip_edges()
var restore_only := false
var _listener := TCPServer.new()
var _browser: StreamPeerTCP
var _buffer := PackedByteArray()
var _peer_timeout := 0
var _request: HTTPRequest
var _state := ""
var _verifier := ""
var _redirect := ""
var _token := ""
var _deadline := 0
var _next_check := 0
var _last_check := 0
var _retry_delay := 0

func _ready() -> void:
	set_process(false)

func configured() -> bool:
	var valid_url := RegEx.create_from_string("^https://[a-zA-Z0-9-]+[.]itch[.]io/[a-zA-Z0-9_-]+$")
	return product_id>0 and not client_id.is_empty() and valid_url.search(product_url)!=null

func busy() -> bool:
	return phase!=Phase.IDLE

static func base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+","-").replace("/","_").trim_suffix("=")

func _launch(url: String) -> Error:
	return OS.shell_open(url)

func begin(restore: bool) -> void:
	if busy() or not configured(): return
	restore_only = restore
	if _listener.listen(0,"127.0.0.1")!=OK:
		_finish("Could not start itch.io sign-in on this computer. Please try again.")
		return
	_redirect = "http://127.0.0.1:%d"%_listener.get_local_port()+CALLBACK
	var rng := Crypto.new()
	_state = base64url(rng.generate_random_bytes(32))
	_verifier = base64url(rng.generate_random_bytes(32))
	if _state.length()!=43 or _verifier.length()!=43:
		_finish("Could not start a secure sign-in. Please try again.")
		return
	var query := HTTPClient.new().query_string_from_dict({
		"client_id":client_id, "response_type":"code", "redirect_uri":_redirect,
		"scope":SCOPE, "state":_state, "code_challenge_method":"S256",
		"code_challenge":base64url(_verifier.sha256_buffer())})
	phase = Phase.LOGIN
	_deadline = Time.get_ticks_msec()+300000
	set_process(true)
	if _launch("https://itch.io/user/oauth?"+query)!=OK:
		_finish("Could not open your browser. Check your default browser and try again.")
		return
	message = "Sign in to itch.io in your browser. We’ll check whether you already own the pack."
	changed.emit()

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now>=_deadline:
		_finish("Purchase check timed out. "+RETRY if phase==Phase.PAYMENT else "Sign-in timed out. Please try again.")
	elif phase==Phase.LOGIN:
		_read_callback(now)
	elif phase==Phase.PAYMENT and not _request and now>=_next_check:
		_check()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and phase==Phase.PAYMENT and _retry_delay==0:
		_next_check = mini(_next_check,_last_check+1250)

func _read_callback(now: int) -> void:
	if not _browser:
		if not _listener.is_connection_available(): return
		_browser = _listener.take_connection()
		_peer_timeout = now+2500
	_browser.poll()
	if now>_peer_timeout or _browser.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
		_reply("Please return to the game and try again.")
		return
	var count := _browser.get_available_bytes()
	if not count: return
	if count+_buffer.size()>MAX_REQUEST:
		_reply("Request too long.")
		return
	var chunk := _browser.get_partial_data(count)
	if chunk[0]!=OK:
		_reply("Connection lost.")
		return
	_buffer.append_array(chunk[1])
	var header := _buffer.get_string_from_ascii()
	if not header.contains("\r\n\r\n"): return
	var params := _parse_callback(header)
	if params.is_empty():
		_reply("This request does not match the current sign-in.")
		return
	_listener.stop()
	_buffer.clear()
	_state = ""
	if params.has("error"):
		_finish("Sign-in cancelled. No changes were made.")
		return
	phase = Phase.EXCHANGE
	_deadline = now+30000
	message = "Checking your Supporter Pack…"
	changed.emit()
	var data := HTTPClient.new().query_string_from_dict({
		"grant_type":"authorization_code","client_id":client_id,"code":params.code,
		"redirect_uri":_redirect,"code_verifier":_verifier})
	_verifier = ""
	_send("/oauth/token",["Content-Type: application/x-www-form-urlencoded"],HTTPClient.METHOD_POST,data)

func _parse_callback(header: String) -> Dictionary:
	var lines := header.get_slice("\r\n\r\n",0).split("\r\n")
	var request := lines[0].split(" ")
	if request.size()!=3 or request[0]!="GET" or not request[1].begins_with(CALLBACK+"?"): return {}
	var hosts := 0
	for line in lines:
		if line.to_lower().begins_with("host:"):
			hosts += 1
			if "http://"+line.substr(5).strip_edges()+CALLBACK!=_redirect: return {}
	if hosts!=1: return {}
	var params := {}
	for pair in request[1].get_slice("?",1).split("&"):
		var split := pair.find("=")
		if split<1: return {}
		var key := pair.left(split).uri_decode()
		if params.has(key): return {}
		params[key] = pair.substr(split+1).uri_decode()
	if _state.is_empty() or params.get("state","")!=_state: return {}
	if not params.has("error") and str(params.get("code","")).is_empty(): return {}
	return params

# Keep this browser tab open until the first ownership check. Existing owners
# skip checkout. A new buyer lands directly on the pack's itch.io checkout.
func _reply(text: String,checkout := false) -> bool:
	_buffer.clear()
	if not _browser: return false
	var status := "200 OK"
	if checkout: status = "303 See Other\r\nLocation: "+product_url+"/purchase"
	var body := text.to_utf8_buffer()
	var response := "HTTP/1.1 "+status+"\r\nContent-Type: text/plain; charset=utf-8\r\n"
	response += "Cache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n"
	response += "Content-Length: %d\r\n\r\n"%body.size()
	_browser.poll()
	var ok := _browser.get_status()==StreamPeerTCP.STATUS_CONNECTED and _browser.put_data(response.to_utf8_buffer()+body)==OK
	_browser.disconnect_from_host()
	_browser = null
	return ok

func _check() -> void:
	_last_check = Time.get_ticks_msec()
	_send("/games/%d/ownership"%product_id,["Authorization: Bearer "+_token,"Cache-Control: no-cache"],HTTPClient.METHOD_GET,"")

func _endpoint(path: String) -> String:
	return API+path

func _send(path: String,headers: PackedStringArray,method: int,data: String) -> void:
	_request = HTTPRequest.new()
	_request.timeout = 12.
	_request.max_redirects = 0
	_request.body_size_limit = 32768
	add_child(_request)
	_request.request_completed.connect(_received)
	if _request.request(_endpoint(path),headers,method,data)!=OK:
		_received(HTTPRequest.RESULT_CANT_CONNECT,0,[],PackedByteArray())

func _clear_request() -> void:
	if not _request: return
	_request.request_completed.disconnect(_received)
	_request.cancel_request()
	_request.queue_free()
	_request = null

func _received(result: int,status: int,_headers: PackedStringArray,body: PackedByteArray) -> void:
	_clear_request()
	if phase not in [Phase.EXCHANGE,Phase.CHECK,Phase.PAYMENT]: return
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:
		if phase==Phase.PAYMENT and (result!=HTTPRequest.RESULT_SUCCESS or status>=500 or status in [408,429]):
			_retry_delay = 60000 if status==429 else mini(60000,maxi(6000,_retry_delay*2))
			_next_check = Time.get_ticks_msec()+_retry_delay
			message = "Waiting for itch.io. We’ll check again automatically. You can keep playing."
			changed.emit()
			return
		_finish("Couldn’t verify the purchase with itch.io. "+RETRY)
		return
	var payload = JSON.parse_string(body.get_string_from_utf8())
	if not payload is Dictionary:
		_finish("Unexpected reply from itch.io. "+RETRY)
		return
	if phase==Phase.EXCHANGE:
		var access = payload.get("access_token")
		if not access is String or access.is_empty() or access.contains("\n") or access.contains("\r") or str(payload.get("token_type","")).to_lower()!="bearer":
			_finish("Sign-in failed. Please try again.")
			return
		_token = access
		phase = Phase.CHECK
		_check()
		return
	var id = payload.get("game_id")
	if typeof(id) not in [TYPE_INT,TYPE_FLOAT] or id!=product_id or typeof(payload.get("owns"))!=TYPE_BOOL:
		_finish("Couldn’t confirm the correct pack. "+RETRY)
		return
	if payload.owns:
		_reply("Your Supporter Pack is unlocked. You can return to Double Touch.")
		verified.emit(product_id)
		_finish("")
		return
	if restore_only:
		_finish("This itch.io account doesn’t own the pack. Try the account you used to buy it.")
		return
	if phase==Phase.CHECK:
		if not _reply("Opening itch.io checkout…",true):
			_finish("Your sign-in tab closed. Please try again.")
			return
		phase = Phase.PAYMENT
		_deadline = Time.get_ticks_msec()+1800000
	var notify := _retry_delay!=0 or _next_check==0
	_retry_delay = 0
	var now := Time.get_ticks_msec()
	# Check frequently during ordinary checkout, then ease off for a slow payment.
	_next_check = now+(4000 if _deadline-now>1680000 else 12000)
	message = "Finish paying on itch.io. Your pack will unlock automatically. Keep the game open."
	if notify: changed.emit()

func cancel() -> void:
	_finish("Checking stopped. This does not cancel a payment. "+RETRY if phase==Phase.PAYMENT else "")

func _finish(info: String) -> void:
	_reply(info if info else "Sign-in closed. Return to Double Touch.")
	_listener.stop()
	_clear_request()
	_state = ""
	_verifier = ""
	_redirect = ""
	_token = ""
	_next_check = 0
	_retry_delay = 0
	phase = Phase.IDLE
	message = info
	set_process(false)
	changed.emit()

func _exit_tree() -> void:
	_listener.stop()
	_clear_request()
	if _browser: _browser.disconnect_from_host()
	_token = ""
