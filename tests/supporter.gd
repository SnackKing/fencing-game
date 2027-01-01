extends SceneTree
const Main = preload("res://core/main.gd")
const Pack = preload("res://core/supporter.gd")
const Kit = Pack.Kit
const Checkout = preload("res://core/itch_checkout.gd")
const PRODUCT := 783291
var checks := 0
var failures := 0

# Real loopback browser callbacks. Only the external browser and itch.io API
# are stubbed. No customer credentials, purchases or public network in tests.
class Store extends "res://core/itch_checkout.gd":
	var login := ""
	var calls: Array[Dictionary] = []

	func _init() -> void:
		product_id = PRODUCT
		product_url = "https://example.itch.io/pack"
		client_id = "public-app-id"

	func _launch(url: String) -> Error:
		login = url
		return OK

	func _send(path: String,headers: PackedStringArray,method: int,data: String) -> void:
		calls.append({"path":path,"headers":headers,"method":method,"data":data})

	func respond(payload: Dictionary,status := 200) -> void:
		_received(HTTPRequest.RESULT_SUCCESS,status,[],JSON.stringify(payload).to_utf8_buffer())

	func browser(params: String) -> StreamPeerTCP:
		var port := _listener.get_local_port()
		var peer := StreamPeerTCP.new()
		peer.connect_to_host("127.0.0.1",port)
		for i in 150:
			peer.poll()
			if peer.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_usec(200)
		var req := "GET "+CALLBACK+"?"+params+" HTTP/1.1\r\nHost: 127.0.0.1:%d\r\n\r\n"%port
		peer.put_data(req.to_ascii_buffer())
		for i in 150:
			_process(0.)
			if phase!=Phase.LOGIN or peer.get_available_bytes()>0: break
			OS.delay_usec(200)
		return peer

	func authorize() -> StreamPeerTCP:
		var peer := browser("state="+_state+"&code=itch-code")
		respond({"access_token":"access-test","token_type":"bearer","scope":SCOPE})
		return peer

	func browser_reply(peer: StreamPeerTCP) -> String:
		for i in 150:
			if peer.get_available_bytes()>0: return peer.get_string(peer.get_available_bytes())
			OS.delay_usec(200)
		return ""

func check(condition: bool,description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func _initialize() -> void:
	call_deferred("exercise")

func exercise() -> void:
	var dir := "user://kit-test-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(dir)
	var look := {"mask":252,"guard":5,"shoe":8,"glove":11,"sock":5,"surname":"D'HÔTE","nation":"FRA"}
	var pack := Pack.new()
	pack.directory = dir
	pack.restore(PRODUCT)
	check(not pack.unlocked and not pack.equip(look),"preview alone cannot equip")
	check(pack.write_bytes("kit-v1.dat",Kit.encode(look)),"write fake preferences")
	pack.restore(PRODUCT)
	check(pack.equipped==Kit.EMPTY,"saved choices cannot bypass purchase")
	check(Kit.decode(Kit.encode(look))==look,"Latin lettering round-trips")
	check(Kit.decode(Kit.encode(Kit.EMPTY))==Kit.EMPTY,"standard kit round-trips")
	var legacy := look.duplicate()
	legacy.sock = 0
	var previous := Kit.encode(look,false)
	check(previous.size()==41 and previous[3]==11 and Kit.decode(previous)==legacy,"pre-sock kits keep every selection and gain white socks")
	for shade in Kit.SOCKS.size():
		var sample := look.duplicate()
		sample.sock = shade
		check(Kit.decode(Kit.encode(sample))==sample,"preserve glove and socks for "+Kit.SOCKS[shade])
	previous[3] |= Kit.SOCKS.size()<<4
	check(Kit.decode(previous).is_empty(),"reject unknown sock colors")
	for i in 4:
		var data := Kit.encode(look)
		data[i] = Kit.count(Kit.SLOTS[i])
		check(Kit.decode(data).is_empty(),"reject unknown appearance "+str(i))
	var bytes := Kit.encode(look)
	bytes[6] = 10
	check(Kit.decode(bytes).is_empty() and Kit.decode(bytes.slice(1)).is_empty(),"reject control characters and truncated kits")
	check(Kit.lettering(" éli-se 19[]").strip_edges()=="ÉLI-SE" and Kit.lettering("gb1r",true)=="GBR","filter jacket lettering")
	var game := Main.new()
	game.supporter = pack
	# Check the shipped settings before substituting the offline test store.
	check(game.checkout.configured(),"release build has an itch.io client and product")
	check(game.checkout.product_id==5835804 and game.checkout.product_url=="https://snackking.itch.io/double-touch-supporter",
		"check ownership and open checkout for the same paid project")
	check(game.checkout.CALLBACK=="/itch/callback","match the registered desktop callback path")
	game.checkout.free()
	var store := Store.new()
	game.checkout = store
	root.add_child(game)
	game.sound.voice = ""
	var ivory := Color(Kit.LEATHER[Kit.EMPTY.glove])
	check(game.player.weapon.glove.leather.get_shader_parameter("dye")==ivory,"first-person glove starts in Ivory")
	check(game.opponent.weapon.glove.leather.get_shader_parameter("dye")==ivory,"first-launch preview wears the same Ivory")
	check(not store.busy() and store.calls.is_empty() and store.login.is_empty(),"startup needs no Internet")
	store.product_url = "https://example.itch.io.invalid/pack"
	check(not store.configured(),"invalid checkout domain")
	store.product_url = "https://example.itch.io/pack"
	store.client_id = ""
	game.menu.show_page("Customize")
	var page := game.menu.custom
	page.select("sock")
	check(page.tiles.size()==Kit.SOCKS.size() and page.room.detail=="sock","sock thumbnails and close-up")
	check(not page.tiles[0][3].visible and page.tiles[5][3].visible,"white socks are standard and Royal blue is in the pack")
	page.tiles[5][0].pressed.emit()
	check(page.draft.sock==5 and pack.equipped.sock==0 and not pack.equip(page.draft),"free sock preview cannot be saved")
	for leg in page.room.fencer.legs:
		check(leg.material_override.get_shader_parameter("sock_color")==Kit.SOCK_COLORS[5],"preview applies to both socks")
	page.select("mask")
	page.choose(4)
	page.commit_kit()
	check(is_instance_valid(page.modal) and not page.purchase and not store.busy(),"no checkout without a configured OAuth client")
	page.cancel()
	store.client_id = "public-app-id"
	page.commit_kit()
	check(is_instance_valid(page.modal) and game.supporter.equipped==Kit.EMPTY,"free player sees the pack offer before equipping")
	check(page.modal.is_ancestor_of(root.gui_get_focus_owner()) and page.modal.is_ancestor_of(root.gui_get_focus_owner().find_next_valid_focus()),"the offer owns keyboard focus")
	page.cancel()
	check(page.badge.has_focus(),"focus returns when closing the offer")
	page.commit_kit()
	page.purchase.pressed.emit()
	var login := store.login
	check(login.begins_with("https://itch.io/user/oauth?") and login.contains("code_challenge_method=S256")
		and login.contains("code_challenge="+Checkout.base64url(store._verifier.sha256_buffer()))
		and not login.contains(store._verifier) and login.contains("response_type=code"),"PKCE browser login without the verifier")
	store.begin(false)
	check(store.login==login,"double-click never submits another checkout")
	var wrong := store.browser("state=mismatch&code=wrong")
	check(not store.browser_reply(wrong).contains("Location:") and store.calls.is_empty() and store.busy(),"wrong state ignored")
	var state := store._state
	var redirect := store._redirect
	var verifier := store._verifier
	var browser := store.authorize()
	check(store.calls.size()==2,"exchange followed by ownership check")
	if store.calls.size()!=2:
		quit(1)
		return
	check(store.calls[0].path=="/oauth/token" and store.calls[0].method==HTTPClient.METHOD_POST and store.calls[0].data.contains("code_verifier="+verifier)
		and store.calls[0].data.uri_decode().contains("redirect_uri="+redirect),"exact callback URI, client proof and token exchange")
	check(store.calls[1].path=="/games/%d/ownership"%PRODUCT and store.calls[1].headers.has("Authorization: Bearer access-test"),"check ownership of paid pack")
	store.respond({"owns":false,"game_id":PRODUCT})
	var reply := store.browser_reply(browser)
	check(reply.begins_with("HTTP/1.1 303") and reply.contains("Location: https://example.itch.io/pack/purchase") and not reply.contains("access-test"),"unowned pack continues in the same browser tab")
	check(store.busy() and not pack.unlocked and not store._listener.is_listening(),"opening checkout grants nothing and closes the listener")
	store._next_check = 0
	store._process(0.)
	check(store.calls.size()==3,"automatic polling while the player pays")
	store.respond({},503)
	check(store.busy() and store._next_check>Time.get_ticks_msec() and not pack.unlocked,"transient failure backs off and retries")
	store.respond({"owns":false,"game_id":PRODUCT})
	check(store.busy() and not pack.unlocked,"pending purchase stays locked")
	store.respond({"owns":true,"game_id":PRODUCT})
	check(pack.unlocked and pack.persisted and pack.equipped.mask==4 and pack.equipped.sock==5 and not is_instance_valid(page.modal),"purchase auto-equips the selected preview")
	check(not store.busy() and store._token.is_empty() and store._verifier.is_empty(),"drop browser credentials on success")
	check(pack.equip(look) and pack.equip(Kit.EMPTY),"save and reset on the same profile")
	check(pack.equip(look),"save full outfit")
	var fresh := Pack.new()
	fresh.directory = dir
	fresh.restore(PRODUCT+1)
	check(not fresh.unlocked and not fresh.notice_pending,"offline cache and confirmation bound to correct product")
	fresh.restore(PRODUCT)
	check(fresh.unlocked and fresh.equipped==look and fresh.notice_pending,"restart restores outfit and pending confirmation offline")
	game.home()
	check(game.opponent.outfit==look,"home model uses saved appearance")
	check(game.opponent.weapon.glove.leather.get_shader_parameter("dye")==Color(Kit.LEATHER[look.glove]),"saved glove overrides Ivory")
	check(is_instance_valid(game.menu.release_view.notice),"confirmation survives leaving the fitting room")
	game.menu.show_page("Settings")
	var notice := game.menu.release_view.notice
	check(is_instance_valid(notice) and notice.is_visible_in_tree(),"confirmation stays visible while navigating")
	notice.find_children("*","Button",true,false)[0].pressed.emit()
	fresh.restore(PRODUCT)
	check(not fresh.notice_pending and fresh.unlocked and fresh.equipped==look,"dismiss permanently without removing the purchase")
	game.home()
	check(not is_instance_valid(game.menu.release_view.notice),"acknowledged purchases stay quiet")
	game.prefs.data.hand = 1
	game.prefs.data.reduced = 0
	game.menu.show_page("Customize")
	page = game.menu.custom
	var initial_yaw := page.room.yaw
	page.room.tick(.5)
	check(page.room.body.hand==-1 and page.room.yaw<initial_yaw,"auto rotate the left-handed preview")
	page.toggle_spin()
	var paused_yaw := page.room.yaw
	page.room.tick(.5)
	check(page.room.yaw==paused_yaw,"pause the turntable")
	check(page.tiles.size()==1 and page.page==21,"locate equipped flag on the last page")
	page.filter("usA")
	check(page.filtered.has(4),"country search")
	page.filter("nonexistent country")
	check(page.tiles.is_empty(),"empty search")
	page.filter("")
	check(page.tiles.size()==12 and page.filtered.size()==253,"all masks available without a query")
	page.choose(5)
	check(page.room.fencer.outfit.mask==5 and game.supporter.equipped==look,"draft is isolated")
	page.select("shoe")
	check(page.tiles.size()==9,"shoe thumbnails")
	page.choose(1)
	page.select("sock")
	page.choose(3)
	check(page.draft.shoe==1 and page.draft.sock==3 and not page.tiles[3][3].visible,"supporter can mix socks and shoes")
	page.commit_kit()
	fresh.restore(PRODUCT)
	check(fresh.equipped.sock==3 and fresh.equipped.shoe==1,"saved colors persist offline")
	page.reset_kit()
	check(page.draft==Kit.EMPTY and game.supporter.equipped==fresh.equipped,"reset is previewed first")
	for leg in page.room.fencer.legs:
		check(leg.material_override.get_shader_parameter("sock_color")==Color.TRANSPARENT,"reset restores the original white knit")
	page.commit_kit()
	check(game.supporter.equipped==Kit.EMPTY,"save standard kit")
	game.home()
	game.supporter.equip(look)
	game.start(2,0)
	check(game.player.outfit==look and game.opponent.outfit==Kit.EMPTY,"drill uses own kit and leaves coach alone")
	check(game.opponent.weapon.glove.leather.get_shader_parameter("dye")==ivory,"returning to the standard kit restores the original Ivory")
	game.home()
	check(pack.write_bytes("supporter-v2.dat","truncated".to_ascii_buffer()),"simulate corrupt offline state")
	pack.restore(PRODUCT)
	check(not pack.unlocked and pack.equipped==Kit.EMPTY,"invalid offline state falls back to standard kit")
	store.begin(true)
	check(store._state!=state and store._verifier!=verifier,"each attempt has a fresh state and verifier")
	var denied := store.browser("state="+store._state+"&error=access_denied")
	check(not store.busy() and not pack.unlocked and not store.browser_reply(denied).contains("Location:"),"cancelled sign-in closes without payment")
	for invalid in [{"owns":true,"game_id":PRODUCT+1},{"owns":"true","game_id":PRODUCT},{}]:
		store.begin(false)
		browser = store.authorize()
		store.respond(invalid)
		check(not store.busy() and not pack.unlocked and not store.browser_reply(browser).contains("Location:"),"reject malformed or mismatched proof")
	store.begin(true)
	browser = store.authorize()
	store.respond({"owns":false,"game_id":PRODUCT})
	check(not store.busy() and not pack.unlocked and not store.browser_reply(browser).contains("Location:"),"restore never initiates a purchase")
	store.begin(false)
	browser = store.authorize()
	store.respond({"owns":true,"game_id":PRODUCT})
	check(pack.unlocked and pack.equipped==look and not store.browser_reply(browser).contains("Location:"),"previous buyer never sees checkout")
	DirAccess.remove_absolute(dir.path_join("supporter-v2.dat"))
	pack.restore(PRODUCT)
	game.menu.show_page("Customize")
	page = game.menu.custom
	page.show_pack()
	page.recover.pressed.emit()
	browser = store.authorize()
	page.close_modal()
	game.home()
	store.respond({"owns":true,"game_id":PRODUCT})
	check(pack.unlocked and game.opponent.outfit==look and not store.browser_reply(browser).contains("Location:"),"background restore while browsing the menu")
	check(is_instance_valid(game.menu.release_view.notice),"background confirmation reaches the current menu")
	game.menu.release_view.notice.find_children("*","Button",true,false)[0].pressed.emit()
	store.begin(false)
	browser = store.authorize()
	store.respond({"owns":false,"game_id":PRODUCT})
	store.cancel()
	check(not store.busy() and store._token.is_empty() and not store.is_processing(),"explicitly stopping does not retain a token or keep polling")
	check(store.message.contains("Restore purchase") and game.menu.release_view.problem==store.message,
			"stopping a payment check explains recovery outside the fitting room")
	store.begin(false)
	store._deadline = 0
	store._process(0.)
	check(not store.busy() and not store._listener.is_listening(),"expired sign-in cleans up the browser callback")
	for item in DirAccess.get_files_at(dir):
		check(not FileAccess.get_file_as_bytes(dir.path_join(item)).hex_encode().contains("access-test".to_ascii_buffer().hex_encode()),"no access token saved on disk")
		DirAccess.remove_absolute(dir.path_join(item))
	DirAccess.remove_absolute(dir)
	game.sound.shutdown()
	await process_frame
	game.queue_free()
	await process_frame
	print(checks," supporter checks, ",failures," failures")
	quit(int(failures>0))
