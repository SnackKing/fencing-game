extends CanvasLayer
const AI = preload("res://ai/opponent.gd")
const Drills = preload("res://practice/drills.gd")
const Tutorial = preload("res://practice/tutorial.gd")
const Human = preload("res://input/human.gd")
const ACTION_NAMES := {"more":"Extend increment","less":"Retract increment","hand":"Hand position","center_hand":"Center hand","quick":"Explosive steps","fleche":"Flèche","skip":"Skip replay or break","switch_hand":"Switch opponent hand"}
const ICE := Color("a6c7ef")
const INK := Color("081321")
var app
var prefs
var root := Control.new()
var column: VBoxContainer
const WORDMARK = preload("res://assets/double-touch.svg")
const Customize = preload("res://ui/customize.gd")
var custom: Customize
var page := ""
var waiting := ""
var current: Button
var practice := false
var return_page := "Home"
var previous_coach := 0
var focus_button: Button
var network_error := ""
var lobby_view := preload("res://ui/lobby.gd").new()

func _init(game) -> void:
	app = game
	prefs = app.prefs
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func style(color: Color,edge := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.content_margin_left = 25
	box.content_margin_right = 20
	box.border_color = Color("9acaff")
	box.border_width_left = 4 if edge else 0
	return box

func label(parent: Node,value: String,size: int,color := Color.WHITE) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",color)
	parent.add_child(item)
	return item

func button(parent: Node,value: String,action: Callable,height := 72) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0,64 if page=="Home" else height)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",27 if height>=62 else 22)
	b.add_theme_stylebox_override("normal",style(Color("152b43e3")))
	b.add_theme_stylebox_override("hover",style(Color("265282"),true))
	b.add_theme_stylebox_override("pressed",style(Color("32679e"),true))
	b.add_theme_stylebox_override("focus",style(Color("21496e"),true))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func spacer(height: int) -> void:
	var node := Control.new()
	node.custom_minimum_size.y = height
	column.add_child(node)

func show_page(name: String) -> void:
	for item in root.get_children():
		root.remove_child(item)
		item.queue_free()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	page = name
	custom = null
	if name=="Customize":
		custom = Customize.new()
		root.add_child(custom)
		custom.open(app)
		return
	waiting = ""
	var backdrop := TextureRect.new()
	var tex := GradientTexture2D.new()
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0,0.32,0.71,1])
	tex.gradient.colors = PackedColorArray([Color("061121"),Color("071426f8"),Color("08122526"),Color("07152608")])
	backdrop.texture = tex
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column = VBoxContainer.new()
	column.position = Vector2(114,94)
	column.size.x = 584
	column.add_theme_constant_override("separation",10)
	root.add_child(column)
	if name=="Home":
		var header := HBoxContainer.new()
		header.alignment = BoxContainer.ALIGNMENT_CENTER
		header.add_theme_constant_override("separation",20)
		column.add_child(header)
		for color in [Color("ff4653"),Color("28efad")]:
			var lamp := ColorRect.new()
			lamp.color = color
			lamp.custom_minimum_size = Vector2(48,6)
			lamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			header.add_child(lamp)
			if header.get_child_count()==1: label(header,"F I R S T - P E R S O N    F E N C I N G",21,ICE)
		spacer(26)
	var logo := TextureRect.new()
	logo.texture = WORDMARK
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(584,78) if name=="Home" else Vector2(211,28)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(logo)
	spacer(16)
	var title := {"Start":"Opponent","Practice":"Practice","Settings":"Settings","Controls":"Controls","Pause":"Bout live" if app.online else "Paused","Results":"Victory" if app.ref and app.ref.rules.winner==app.seat else "Defeat"}
	title.merge({"Multiplayer":"Multiplayer","Lobby":"Private lobby","Join":"Join lobby"})
	title.merge({"Tutorial":"Tutorial","Lessons":"Choose a drill","Summary":"Course review"})
	if name!="Home":
		label(column,title[name],66)
		spacer(12)
	match name:
		"Home":
			network_error = ""
			spacer(56)
			button(column,"Start",func(): practice=false; show_page("Start"))
			button(column,"Multiplayer",show_page.bind("Multiplayer"))
			button(column,"Tutorial",show_page.bind("Tutorial"))
			button(column,"Practice",show_page.bind("Practice"))
			button(column,"Customize Fencer",show_page.bind("Customize"))
			button(column,"Settings",settings.bind("Home"))
			button(column,"Quit",app.shutdown)
		"Multiplayer","Lobby","Join":
			lobby_view.draw(self,name)
		"Tutorial":
			label(column,"LEARN AT YOUR OWN PACE",20,ICE)
			spacer(16)
			button(column,"Basic     /     %d drills"%Tutorial.BASIC.size(),app.start_tutorial.bind(false))
			label(column,"Control the point, arm and feet. Score a touch.",22,ICE)
			spacer(24)
			button(column,"Advanced     /     %d drills"%Tutorial.ADVANCED.size(),app.start_tutorial.bind(true))
			label(column,"Tempo, disengage, beat, flick and all nine parries.",22,ICE)
			spacer(36)
			label(column,"Press Esc during a drill to jump to any lesson.",21)
			label(column,"You can repeat or skip a drill at any time.",21)
			spacer(16)
			button(column,"Back",app.home,52)
		"Lessons","Summary":
			lesson_list(name=="Summary")
		"Start":
			label(column,"SELECT A RATING",19,ICE)
			for i in 6: button(column,AI.LEVELS[i],app.start.bind(4 if practice else -1,i))
			button(column,"Back",show_page.bind("Practice" if practice else "Home"),52)
		"Practice":
			for i in Drills.NAMES.size(): button(column,Drills.NAMES[i],select_drill.bind(i))
			button(column,"Back",show_page.bind("Home"),52)
		"Settings","Controls":
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(584,570)
			column.add_child(scroll)
			var list := VBoxContainer.new()
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(list)
			if name=="Settings":
				for row in [
					["hand","Hand",["Right","Left"]],
					["coach_hand","Coach hand",["Right","Left"]],
					["auto_roll","Forearm rotation",["Manual","Automatic"]],
					["grip","Grip",["Pistol","French"]],
					["replays","Instant replay",["Off","On"]],
					["sensitivity","Aim sensitivity",0.3,2.5,0.05],
					["reverse_wheel","Reverse wheel",["Off","On"]],
					["link_hand",key_name(prefs.keys.hand)+" + move",["Hand only","Hand + point"]],
					["sweep_sensitivity","Sweep sensitivity",Human.MIN_SWEEP_SENSITIVITY,Human.MAX_SWEEP_SENSITIVITY,0.05],
					["sweep_speed","Sweep speed · m/s",Human.MIN_SWEEP_SPEED,Human.MAX_SWEEP_SPEED,0.05],
					["auto_center","Center on release",["Off","On"]],
					["stride","Step length · m",0.2,0.5,0.02],
					["depth","Lunge · m",0.42,1.03,0.01],
					["fov","Field of view",55,95,1],
					["mask","Mask",["Off","On"]],
					["practice_info","Practice info panel",["Off","On"]],
					["reduced","Head motion",["Full","Reduced"]],
					["quality","Graphics",["Low","High"]],
					["resolution","Resolution",["1280 × 720","1600 × 900","1920 × 1080"]],
					["volume","Volume",0,1,0.05]
				]:
					setting(list,row)
				button(column,"Control bindings",show_page.bind("Controls"),55)
			else:
				label(list,hand_drag(false)+"     /     Hand only",21,ICE)
				label(list,hand_drag(true)+"     /     Hand + point",21,ICE)
				label(list,key_name(prefs.keys.hand)+" + "+key_name(prefs.keys.extend)+"     /     Extend",21,ICE)
				for key in prefs.keys:
					var title_text: String = ACTION_NAMES.get(key,key.capitalize())
					var b := button(list,title_text+"     /     "+key_name(prefs.keys[key]),func(): pass,53)
					b.pressed.connect(listen.bind(key,b))
			button(column,"Done",done,55)
		"Pause":
			if app.online:
				label(column,"The clock keeps running while you are away.",23,ICE)
				spacer(22)
				button(column,"Resume",app.resume)
				button(column,"Leave bout",app.multiplayer_menu)
				return
			if app.tutorial:
				lesson_pause()
			else:
				button(column,"Resume",app.resume)
			if app.mode>=2:
				var next_hand := "left" if app.world.b.hand>0 else "right"
				button(column,"Switch coach to "+next_hand+" hand",app.switch_opponent_hand,56)
			if not app.tutorial:
				button(column,"Settings",settings.bind("Pause"))
				button(column,"Restart",app.restart)
			button(column,"Main menu",app.home)
		"Results":
			var scores: Array = app.ref.rules.score
			label(column,"%02d   —   %02d"%[scores[app.seat],scores[1-app.seat]],64)
			label(column,app.ref.reason,24,ICE)
			spacer(42)
			if app.online: button(column,"Multiplayer",app.multiplayer_menu)
			else: button(column,"Rematch",app.restart)
			button(column,"Main menu",app.home)
	var foot := label(root,"PISTE  01       /       INDIVIDUAL ÉPÉE",18,ICE)
	foot.position = Vector2(114,1000)

func lesson_pause() -> void:
	var t: Tutorial = app.tutorial
	label(column,"%02d    /    %s"%[t.index+1,t.title],22,ICE)
	button(column,"Resume",app.resume,60)
	button(column,"Retry drill",app.restart,60)
	if t.index>0: button(column,"Previous drill",app.open_lesson.bind(t.index-1),60)
	button(column,"Next drill" if t.done else "Skip drill",app.open_lesson.bind(t.index+1),60)
	button(column,"Choose a drill",show_page.bind("Lessons"),60)
	button(column,"Change course",show_page.bind("Tutorial"),60)

func lesson_list(summary: bool) -> void:
	var t: Tutorial = app.tutorial
	var total := t.lessons.size()
	var score := "%d of %d passed"%[t.passed.size(),total]
	label(column,("Advanced" if t.advanced else "Basic")+"     /     "+score,24,ICE)
	if summary:
		label(column,"All drills complete." if t.passed.size()==total else "Choose a skipped drill to try it again.",22)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(584,428)
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in total:
		var status := "Passed" if t.passed.has(i) else ("Skipped" if summary or i<t.index else "")
		var b := button(list,"%02d    %s"%[i+1,t.lessons[i]],app.open_lesson.bind(i),50)
		var mark := label(b,status,18,Color("53e8b4") if t.passed.has(i) else ICE)
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		mark.position.x -= 22
	if summary:
		button(column,"Tutorial menu",show_page.bind("Tutorial"),55)
		button(column,"Main menu",app.home,55)
	else: button(column,"Back",show_page.bind("Pause"),55)

func select_drill(index: int) -> void:
	if index==4:
		practice = true
		show_page("Start")
	else: app.start(index,0)
func settings(origin: String) -> void:
	return_page = origin
	previous_coach = prefs.data.coach_hand
	show_page("Settings")

func done() -> void:
	prefs.save()
	app.configure()
	if page=="Settings" and return_page=="Pause" and app.mode>=2 and previous_coach!=prefs.data.coach_hand:
		if app.world.b.hand!=(1. if prefs.data.coach_hand==0 else -1.):
			app.switch_opponent_hand()
			app.pause()
			return
	show_page("Settings" if page=="Controls" else return_page)
func setting(parent: Node,row: Array) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 58
	parent.add_child(h)
	var title := label(h,row[1],23)
	title.custom_minimum_size.x = 237
	var key: String = row[0]
	if row.size()==3:
		var option := OptionButton.new()
		option.add_theme_font_size_override("font_size",22)
		for text in row[2]: option.add_item(text)
		option.select(prefs.data[key])
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.item_selected.connect(func(i): prefs.data[key]=i)
		h.add_child(option)
		return option
	else:
		var slider := HSlider.new()
		slider.min_value = row[2]
		slider.max_value = row[3]
		slider.step = row[4]
		slider.value = prefs.data[key]
		slider.custom_minimum_size.x = 205
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(slider)
		var value := label(h,"  %.2f"%slider.value,21,ICE)
		slider.value_changed.connect(func(x): prefs.data[key]=x; value.text="  %.2f"%x)
		return slider
func listen(key: String,b: Button) -> void:
	waiting = key
	current = b
	b.text = "Press a key or mouse button"
func key_name(k: int) -> String:
	k = Human.wheel_code(k,bool(prefs.data.reverse_wheel))
	if k==-MOUSE_BUTTON_LEFT: return "Left click"
	if k==-MOUSE_BUTTON_RIGHT: return "Right click"
	if k==-MOUSE_BUTTON_MIDDLE: return "Middle click"
	if k==-MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
	if k==-MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
	return OS.get_keycode_string(k) if k>0 else "Mouse %d" % -k

func hand_drag(linked: bool) -> String:
	var k: int = prefs.keys.extend if linked else prefs.keys.retract
	var gesture := key_name(k)+" + move"
	if k==-MOUSE_BUTTON_LEFT: gesture = "left drag"
	if k==-MOUSE_BUTTON_RIGHT: gesture = "right drag"
	return key_name(prefs.keys.hand)+" + "+gesture

func capture(e: InputEvent) -> void:
	var k := Human.wheel_code(Human.code(e),bool(prefs.data.reverse_wheel))
	if not k or not e.is_pressed() or e.is_echo(): return
	if k!=KEY_ESCAPE:
		var previous = prefs.keys.find_key(k)
		if previous!=null: prefs.keys[previous] = prefs.keys[waiting]
		prefs.keys[waiting] = k
	show_page("Controls")
