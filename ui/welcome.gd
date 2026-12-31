extends RefCounted
## Local profile only. Neither multiplayer kit nor store authorization uses this name.
const MINT = Color("5cf0c9")
var field: LineEdit
var message: Label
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
	m.label(m.column,"YOUR DISPLAY NAME",19,m.ICE)
	field = m.lobby_view.field(m,"Fencer")
	field.max_length = 24
	field.text = m.prefs.player_name
	field.grab_focus()
	field.text_submitted.connect(func(_value): submit(m))
	m.label(m.column,"Stored on this device. Use a name or nickname.",21,m.ICE)
	m.spacer(12)
	choice(m,"hand","WEAPON HAND",["Right hand","Left hand"])
	m.spacer(8)
	choice(m,"grip","GRIP",["Pistol","French"])
	m.spacer(14)
	message = m.label(m.column,"",20,Color("ffcf80"))
	m.button(m.column,"Save profile" if m.page=="Profile" else "Continue   →",submit.bind(m)).add_theme_color_override("font_color",MINT)
	m.button(m.column,"Cancel" if m.page=="Profile" else "Skip for now",cancel.bind(m),50)

func submit(m) -> void:
	m.prefs.player_name = field.text.strip_edges().left(24)
	if m.prefs.player_name.is_empty(): m.prefs.player_name = "Fencer"
	m.prefs.introduced = true
	if not m.prefs.save():
		message.text = "Couldn’t save. Retry or press Esc to play offline."
		return
	if m.page=="Profile": m.app.home()
	else: m.show_page("Path")

func cancel(m) -> void:
	m.prefs.data.hand = original.x
	m.prefs.data.grip = original.y
	m.app.home()

func routes(m) -> void:
	m.label(m.column,"WELCOME, "+m.prefs.player_name.to_upper(),21,MINT).clip_text = true
	m.spacer(18)
	m.courses()
	m.spacer(22)
	m.button(m.column,"Go to main menu",m.app.home,56)
