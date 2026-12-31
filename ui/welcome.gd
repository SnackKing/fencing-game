extends RefCounted
## Local profile only. Neither multiplayer kit nor store authorization uses this name.
const MINT = Color("5cf0c9")
var field: LineEdit
var message: Label
var session_button: Button
var preview_buttons := {}
var original := Vector2i.ZERO

func choice(m,key: String,title: String,labels: Array) -> void:
	m.label(m.column,title,19,m.ICE)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	m.column.add_child(row)
	preview_buttons[key] = []
	for i in labels.size():
		var b: Button = m.button(row,labels[i],func():
			m.prefs.data[key] = i
			m.app.preview_fencer()
			refresh(m,key),64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		preview_buttons[key].append(b)
	refresh(m,key)

func refresh(m,key: String) -> void:
	for i in 2:
		var b: Button = preview_buttons[key][i]
		var on: bool = m.prefs.data[key]==i
		b.add_theme_stylebox_override("normal",m.style(Color("164558") if on else Color("152b43e3"),on))
		b.add_theme_color_override("font_color",MINT if on else Color.WHITE)
		b.text = ("✓   " if on else "")+b.text.trim_prefix("✓   ")

func draw(m) -> void:
	original = Vector2i(m.prefs.data.hand,m.prefs.data.grip)
	# Replay starts with the same hand as first launch. Edit profile keeps the saved hand.
	if m.page=="Welcome" and original.x!=0:
		m.prefs.data.hand = 0
		m.app.preview_fencer()
	m.label(m.column,"YOUR DISPLAY NAME",19,m.ICE)
	field = m.lobby_view.field(m,"Enter a name")
	field.max_length = 24
	field.text = m.prefs.player_name
	field.caret_blink = true
	field.caret_blink_interval = .5
	field.add_theme_color_override("caret_color",MINT)
	field.add_theme_color_override("selection_color",Color("225574"))
	field.add_theme_constant_override("caret_width",3)
	field.caret_column = field.text.length()
	field.grab_focus()
	field.edit()
	if not m.prefs.introduced: field.select_all()
	field.text_submitted.connect(func(_value): submit(m))
	m.label(m.column,"Stored on this device. Use a name or nickname.",21,m.ICE)
	m.spacer(12)
	choice(m,"hand","WEAPON HAND",["Right hand","Left hand"])
	m.spacer(8)
	choice(m,"grip","GRIP",["Pistol","French"])
	m.spacer(14)
	message = m.label(m.column,"",20,Color("ffcf80"))
	message.hide()
	m.button(m.column,"Save profile" if m.page=="Profile" else "Continue   →",submit.bind(m)).add_theme_color_override("font_color",MINT)
	if m.page=="Profile": m.button(m.column,"Cancel",cancel.bind(m),50)
	session_button = m.button(m.column,"Use these settings for this session",submit.bind(m,false),50)
	session_button.hide()

func submit(m,persist := true) -> void:
	var previous_name: String = m.prefs.player_name
	var completed: bool = m.prefs.introduced
	m.prefs.player_name = field.text.strip_edges().left(24)
	if m.prefs.player_name.is_empty(): m.prefs.player_name = m.prefs.DEFAULT_NAME
	m.prefs.introduced = true
	if persist and not m.prefs.save():
		m.prefs.introduced = completed
		m.prefs.player_name = previous_name
		message.show()
		message.text = "Couldn’t save. Retry or use these settings until you quit."
		session_button.show()
		return
	if m.page=="Profile": m.app.home()
	else: m.show_page("Path")

func cancel(m) -> void:
	if not m.prefs.introduced: return
	m.prefs.data.hand = original.x
	m.prefs.data.grip = original.y
	m.app.home()

func routes(m) -> void:
	m.label(m.column,"WELCOME, "+m.prefs.player_name.to_upper(),21,MINT).clip_text = true
	m.spacer(18)
	m.courses()
	m.spacer(22)
	m.button(m.column,"Go to main menu",m.app.home,56)
