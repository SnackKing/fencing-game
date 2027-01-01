extends RefCounted
const Invite = preload("res://network/invite.gd")
const Session = preload("res://network/session.gd")
const MINT := Color("56efbc")
const MUTED := Color("adbed1")
enum { INTERNET, LAN, SERVER }
var route := INTERNET
var rated := true
var addresses := ["","",""]

func field(m,placeholder: String) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	input.custom_minimum_size.y = 56
	input.add_theme_font_size_override("font_size",25)
	input.add_theme_color_override("font_color",Color.WHITE)
	input.add_theme_color_override("font_placeholder_color",MUTED)
	input.add_theme_stylebox_override("normal",m.style(Color("0b1d32")))
	input.add_theme_stylebox_override("focus",m.style(Color("112c49"),true))
	input.max_length = 64
	input.clear_button_enabled = true
	m.column.add_child(input)
	return input

func note(m,message: String,color := MUTED) -> Label:
	var line: Label = m.label(m.column,message,21,color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line

func draw(m,page: String) -> void:
	match page:
		"Multiplayer": options(m)
		"Join":
			m.label(m.column,"ENTER THE HOST’S CODE",19,m.ICE)
			var input := field(m,"Enter lobby code")
			input.add_theme_font_size_override("font_size",23)
			input.grab_focus.call_deferred()
			var warning := note(m,"Check the code, including upper and lower case.",Color("ffb89c"))
			warning.hide()
			var submit := func():
				if Invite.decode(input.text).is_empty():
					warning.show()
					input.grab_focus()
					return
				m.app.connect_lobby(false,input.text)
			input.text_submitted.connect(func(_text): submit.call())
			input.text_changed.connect(func(_text): warning.hide())
			m.button(m.column,"Join lobby",submit)
			m.button(m.column,"Paste and join",func():
				var value := DisplayServer.clipboard_get().strip_edges()
				if value.length()>input.max_length or Invite.decode(value).is_empty():
					warning.show()
					return
				input.text = value
				submit.call(),55)
			note(m,"Join only people you trust. Direct connections can share your network address with the other player.")
			m.spacer(16)
			m.button(m.column,"Back",m.show_page.bind("Multiplayer"),55)
		"Lobby": room(m,m.app.online)

func picker_row(m,options: Array,selected: int,choose: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	m.column.add_child(row)
	for i in options.size():
		var option: Button = m.button(row,options[i],func():
			choose.call(i)
			m.network_error = ""
			m.show_page("Multiplayer"),46)
		option.alignment = HORIZONTAL_ALIGNMENT_CENTER
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if selected==i:
			option.add_theme_stylebox_override("normal",m.style(Color("21496e"),true))
			option.add_theme_color_override("font_color",MINT)

func options(m) -> void:
	if m.network_error:
		note(m,m.network_error,Color("ffb89c"))
	else:
		m.label(m.column,"1 V 1  ONLINE  &  LAN     /     FIRST TO 15",20,m.ICE)
	m.CareerView.lobby_banner(m)
	m.label(m.column,"MATCH TYPE  (WHEN YOU HOST)",18,m.ICE)
	picker_row(m,["Rated","Friendly"],int(not rated),func(i): rated = i==0)
	if not rated: note(m,"Unranked match—neither player’s Multiplayer rank changes.")
	elif m.app.career.placements()<Session.Career.PLACEMENTS: note(m,"Counts toward your 5-bout placement to reveal your starting Multiplayer rank.")
	else: note(m,"Finished bouts update both players’ 1v1 Multiplayer rank.")
	m.button(m.column,"Create lobby",func(): m.app.connect_lobby(true,addresses[route],route==SERVER,route==INTERNET),56)
	m.button(m.column,"Join lobby",m.show_page.bind("Join"),56)
	m.label(m.column,"HOST CONNECTION",18,m.ICE)
	picker_row(m,["Internet","LAN","Server"],route,func(i): route = i)
	if route==INTERNET:
		note(m,"Share the code privately. Direct play can reveal your network address to your opponent. A relay is available as a fallback.")
	elif route==LAN:
		var ips := Invite.addresses()
		if not addresses[LAN] in ips: addresses[LAN] = ips[0]
		if ips.size()>1:
			var picker := OptionButton.new()
			for ip in ips: picker.add_item(ip)
			picker.add_theme_font_size_override("font_size",22)
			picker.custom_minimum_size.y = 46
			picker.select(ips.find(addresses[LAN]))
			picker.item_selected.connect(func(i): addresses[LAN] = ips[i])
			m.column.add_child(picker)
		if addresses[LAN]=="127.0.0.1": note(m,"No LAN address found. Only this computer can join.",Color("ffb89c"))
		else: note(m,"Share your code on the same local network.")
	else:
		var input := field(m,"Game server IPv4 address")
		input.text = addresses[route]
		input.text_changed.connect(func(value): addresses[route] = value.strip_edges())
		note(m,"For clubs with a dedicated server.")
	m.button(m.column,"Back",m.app.home,50)

func room(m,s: Session) -> void:
	if s.state!="Lobby":
		var step := note(m,s.connection_step(),MINT)
		var refresh := Timer.new()
		refresh.wait_time = .2
		refresh.autostart = true
		refresh.timeout.connect(func(): step.text = s.connection_step())
		step.add_child(refresh)
		note(m,"Keep both games open. A relay will be tried if direct play is unavailable." if s.internet else "Keep both games open.")
		m.spacer(20)
		m.button(m.column,"Cancel",m.app.multiplayer_menu,54)
		return
	m.label(m.column,"LOBBY CODE     /     "+("RATED" if s.rated else "FRIENDLY"),19,MINT)
	var strip := HBoxContainer.new()
	m.column.add_child(strip)
	var size := 24 if s.internet else 32
	var font := ThemeDB.fallback_font
	while size>16 and font.get_string_size(s.code,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>430:
		size -= 1
	var code: Label = m.label(strip,s.code,size)
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var copy: Button = m.button(strip,"Copy",func(): pass,52)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(s.code)
		copy.text = "Copied")
	if s.gear[1]!=255:
		var status := note(m,s.lobby_quality(),s.quality_color())
		var advice := note(m,s.quality_advice())
		advice.custom_minimum_size.y = 60
		var timer := Timer.new()
		timer.wait_time = .5
		timer.autostart = true
		timer.timeout.connect(func():
			status.text = s.lobby_quality()
			status.add_theme_color_override("font_color",s.quality_color())
			advice.text = s.quality_advice())
		status.add_child(timer)
	elif s.internet:
		note(m,"Copy this case-sensitive code and share it privately.")
	else:
		note(m,"Share privately. This code includes the host address." if s.seat==0 else "Connected to the host.")
	m.spacer(18)
	for i in 2:
		var line := HBoxContainer.new()
		m.column.add_child(line)
		var who := ("HOST" if i==0 else "GUEST")+("    /    YOU" if i==s.seat else "")
		var name: Label = m.label(line,who,21,m.ICE)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ready := s.ready&(1<<i)
		m.label(line,"READY" if ready else ("OPEN" if s.gear[i]==255 else "NOT READY"),20,MINT if ready else MUTED)
		var kit: int = s.gear[i]
		if kit==255: note(m,"Waiting for your opponent to join…")
		else: note(m,("Left-handed" if kit&1 else "Right-handed")+"   ·   "+("French" if kit&2 else "Pistol")+" grip   ·   "+Session.Career.progress(s.ratings[i],s.placements[i]))
		m.spacer(12)
	var local_ready := s.ready&(1<<s.seat)
	var action: Button = m.button(m.column,"Cancel ready" if local_ready else "Ready",s.toggle_ready)
	action.disabled = s.gear[1]==255
	action.add_theme_stylebox_override("disabled",m.style(Color("152b4377")))
	note(m,"Both players must be ready. "+("This bout affects your rating." if s.rated else "Your rating won’t change."))
	m.button(m.column,"Leave lobby",m.app.multiplayer_menu,52)
