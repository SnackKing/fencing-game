extends CanvasLayer
const Athlete = preload("res://simulation/biomechanics/athlete.gd")
const AI = preload("res://ai/opponent.gd")
const Drills = preload("res://practice/drills.gd")
const Tutorial = preload("res://practice/tutorial.gd")
const Human = preload("res://input/human.gd")
const ACTION_NAMES := {"more":"Extend increment","less":"Retract increment","hand":"Hand position","center_hand":"Center hand","quick":"Explosive steps","fleche":"Flèche (hold to run)","skip":"Skip replay or break","switch_hand":"Switch opponent hand"}
const CareerView = preload("res://ui/career.gd")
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
var swap_actions := ["",""]
var current: Button
var practice := false
var return_page := "Home"
var touches_origin := "Results"
var previous_coach := 0
var focus_button: Button
var network_error := ""
var welcome := preload("res://ui/welcome.gd").new()
var lobby_view := preload("res://ui/lobby.gd").new()
var release_view := preload("res://ui/release.gd").new()

func _init(game) -> void:
	app = game
	prefs = app.prefs
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.checkout.changed.connect(release_view.checkout_changed.bind(self))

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
	b.custom_minimum_size = Vector2(0,60 if page=="Home" else height)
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
	column.add_theme_constant_override("separation",8 if name=="Home" else 10)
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
	title.merge({"Career":"Multiplayer rank","Multiplayer":"Multiplayer","Lobby":"Private lobby","Join":"Join lobby"})
	title.merge({"Welcome":"Player Settings","Profile":"Edit profile","Path":"Choose your path","ResetCourse":"Restart course?"})
	title.merge({"Swap":"Swap controls?","Defaults":"Reset controls?"})
	title["Feedback"] = "Help & feedback"
	title.merge({"Tutorial":"Tutorial","Lessons":"Choose a drill","Summary":"Course review","Touches":"Touch replays"})
	if name!="Home":
		label(column,title[name],54 if name in ["Welcome","Path","Profile","ResetCourse","Feedback"] else 66)
		spacer(12)
	match name:
		"Home":
			network_error = ""
			var course: int = prefs.current_course
			var lessons := Tutorial.ADVANCED if course==1 else Tutorial.BASIC
			if course>=0 and prefs.cursor[course]<lessons.size():
				button(column,"Resume   /   "+lessons[prefs.cursor[course]],app.resume_course.bind(course==1)).add_theme_color_override("font_color",welcome.MINT)
			else: spacer(36)
			button(column,"Solo bout",func(): practice=false; show_page("Start"))
			CareerView.multiplayer_home(self)
			button(column,"Tutorial",show_page.bind("Tutorial"))
			button(column,"Practice",show_page.bind("Practice"))
			button(column,"Customize Fencer",show_page.bind("Customize"))
			button(column,"Settings",settings.bind("Home"))
			if not app.browser_mode:
				button(column,"Help & feedback",show_page.bind("Feedback"))
			if app.browser_mode:
				var dl := button(column,"Get Desktop App   /   Mac & Windows",app.open_external.bind(app.desktop_url))
				dl.add_theme_color_override("font_color",welcome.MINT)
			else:
				button(column,"Quit",app.shutdown)
		"Feedback":
			release_view.feedback(self)
		"Career":
			CareerView.page(self)
			if app.browser_mode:
				var dl_c := button(column,"Get Desktop App for 1v1 Ranked",app.open_external.bind(app.desktop_url),54)
				dl_c.add_theme_color_override("font_color",welcome.MINT)
		"Multiplayer","Lobby","Join":
			if app.browser_mode:
				web_multiplayer()
			else:
				lobby_view.draw(self,name)
		"ResetCourse":
			label(column,"Clear progress in this course only?",24,ICE)
			button(column,"Restart course",reset_course)
			button(column,"Keep progress",show_page.bind("Summary"))
		"Welcome","Profile": welcome.draw(self)
		"Path": welcome.routes(self)
		"Tutorial":
			courses()
			spacer(14)
			label(column,"Esc opens the drill list. Skip or retry any time.",21,ICE)
			button(column,"Back",app.home,52)
		"Lessons","Summary":
			lesson_list(name=="Summary")
		"Start":
			label(column,"SELECT A RATING",19,ICE)
			for i in 6: button(column,AI.LEVELS[i],app.start.bind(4 if practice else -1,i))
			button(column,"Back",show_page.bind("Practice" if practice else "Home"),52)
		"Practice":
			button(column,"Coach bout   /   First to 5",app.start.bind(-1,0,0.,null,true))
			for i in Drills.NAMES.size(): button(column,Drills.NAMES[i],select_drill.bind(i))
			button(column,"Back",show_page.bind("Home"),52)
		"Swap":
			for key in swap_actions:
				label(column,"%s    /    %s"%[ACTION_NAMES.get(key,key.capitalize()),key_name(prefs.keys[key])],25,ICE)
			spacer(15)
			button(column,"Swap bindings",confirm_swap)
			button(column,"Cancel",show_page.bind("Controls"))
		"Defaults":
			label(column,"Replace all custom key and mouse bindings?",23,ICE)
			button(column,"Restore defaults",restore_controls)
			button(column,"Cancel",show_page.bind("Controls"))
		"Settings","Controls":
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(584,570)
			column.add_child(scroll)
			var list := VBoxContainer.new()
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(list)
			if name=="Settings":
				if return_page=="Pause": label(list,"Hand and grip apply on restart." if app.mode>=0 else "Hand and grip apply next bout.",22,ICE)
				for row in [
					["hand","Hand",["Right","Left"]],
					["coach_hand","Coach hand",["Right","Left"]],
					["auto_roll","Forearm rotation",["Manual","Automatic"]],
					["grip","Grip",["Pistol","French"]],
					["guidance","First bout tips",["Off","On"]],
					["replays","Instant replay",["Off","On"]],
					["replay_format","Replay camera",["16:9 Broadcast","9:16 Cut","9:16 Split"]],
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
					["ui_size","HUD text",["Compact","Standard","Large"]],
					["display","Display",["Browser","Fullscreen"] if app.browser_mode else ["Windowed","Borderless","Fullscreen"]],
					["quality","Graphics",["Low","High"]],
					["resolution","Resolution",["1280 × 720","1600 × 900","1920 × 1080"]],
					["volume","Volume",0,1,0.05]
				]:
					if app.browser_mode and row[0]=="resolution": continue
					setting(list,row)
				if return_page=="Home":
					button(list,"Edit profile",show_page.bind("Profile"),52)
					button(list,"Replay introduction",show_page.bind("Welcome"),52)
				button(column,"Control bindings",show_page.bind("Controls"),55)
			else:
				button(list,"Restore defaults",show_page.bind("Defaults"),53)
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
			if app.mode>=0 and ((app.world.a.hand<0)!=bool(prefs.data.hand) or app.world.a.w.french!=bool(prefs.data.grip)):
				button(column,"Restart drill with changes",app.restart,53).add_theme_color_override("font_color",welcome.MINT)
			if app.tutorial:
				lesson_pause()
				button(column,"Settings",settings.bind("Pause"),52)
			else:
				button(column,"Resume",app.resume)
				if not app.bout_replays.is_empty():
					button(column,"Highlight clip   /   Export video",app.open_replay_studio.bind("Pause"),56).add_theme_color_override("font_color",welcome.MINT)
					button(column,"Touch replays   /   %d"%app.bout_replays.size(),open_touches.bind("Pause"),56)
			if app.mode>=2:
				var next_hand := "left" if app.world.b.hand>0 else "right"
				button(column,"Switch coach to "+next_hand+" hand",app.switch_opponent_hand,54)
			if not app.tutorial:
				button(column,"Settings",settings.bind("Pause"),56)
				button(column,"Restart",app.restart,56)
			button(column,"Main menu",app.home,56)
		"Results":
			results()
		"Touches":
			touch_browser()
	var caption := "PISTE  01       /       INDIVIDUAL ÉPÉE"
	if name=="Home":
		caption = (prefs.player_name)+"     /     "+("Left" if prefs.data.hand else "Right")+" hand     /     "+("French" if prefs.data.grip else "Pistol")+" grip"
		if app.browser_mode: caption = "BROWSER DEMO     /     "+caption
	var foot := label(root,caption,20,ICE)
	foot.position = Vector2(114,1000)
	if not app.browser_mode: release_view.footer(self)

func results() -> void:
	var ref = app.ref
	var me: int = app.seat
	var other := 1-me
	var name_text: String = prefs.player_name
	var rival := "Rival" if app.online else ("Coach" if ref.rules.goal==5 else str(AI.LEVELS[app.level]).substr(4))
	label(column,name_text+"    /    "+rival,25,ICE).clip_text = true
	label(column,"%02d   —   %02d"%[ref.rules.score[me],ref.rules.score[other]],64)
	var ruling: String = ref.reason
	var side: int = ref.rules.winner
	if ref.reason=="Touche" and side>=0 and ref.targets[side]>=0:
		ruling = "Deciding touch   /   "+Athlete.TARGET_NAMES[ref.targets[side]]
	elif ref.reason=="Temps" and ref.rules.score[0]==ref.rules.score[1]: ruling = "Time   /   Priority"
	label(column,ruling,25,welcome.MINT)
	spacer(7)
	label(column,"Single touches    %d  —  %d"%[ref.singles[me],ref.singles[other]],25)
	label(column,"Doubles awarded    %d"%ref.doubles,25,ICE)
	spacer(15)
	var pref_idx: int = app.preferred_highlight_index()
	var pref_starred := false
	var hl_text := "Highlight clip   /   Export video   [R]"
	if pref_idx>=0:
		var pref_clip = app.bout_replays[pref_idx]
		pref_starred = bool(pref_clip.starred)
		if pref_starred:
			hl_text = "Highlight clip   /   ★ Touch #%02d   [R]"%int(pref_clip.touch_number)
	var hl_color := Color("ffce74") if pref_starred else welcome.MINT
	if app.online:
		var s = app.online
		CareerView.result(self,s)
		if not app.bout_replays.is_empty():
			button(column,hl_text,app.open_replay_studio.bind("Results",pref_idx),54).add_theme_color_override("font_color",hl_color)
			button(column,"Touch replays   /   %d"%app.bout_replays.size(),open_touches.bind("Results"),54)
		if s.opponent_left: label(column,"Your opponent has left.",24,ICE)
		else:
			var votes: int = s.rematch
			var voted := bool(votes&(1<<me))
			label(column,"Opponent ready for a rematch" if votes&(1<<other) else ("Waiting for opponent…" if voted else "Both players must accept."),22,ICE)
			button(column,"Cancel rematch" if voted else "Rematch",s.toggle_rematch,56)
		button(column,"Multiplayer",app.multiplayer_menu,54)
	else:
		if not app.bout_replays.is_empty():
			button(column,hl_text,app.open_replay_studio.bind("Results",pref_idx),56).add_theme_color_override("font_color",hl_color)
			button(column,"Touch replays   /   %d"%app.bout_replays.size(),open_touches.bind("Results"),56)
		elif app.review.last_tick>=0:
			button(column,"Watch final touch",app.watch_final,58)
		button(column,"Rematch",app.restart,60)
		if app.browser_mode:
			button(column,"Get Full Desktop Game   ·   itch.io",app.open_external.bind(app.desktop_url),54).add_theme_color_override("font_color",welcome.MINT)
	button(column,"Main menu",app.home,54)

func web_multiplayer() -> void:
	label(column,"DESKTOP EDITION   ·   MAC & WINDOWS",19,welcome.MINT)
	var copy := label(column,"1v1 rollback multiplayer (Direct P2P, Local LAN, Rated Career divisions U → A and custom kits) runs in the free desktop download on itch.io—no account or port forwarding required.",22,ICE)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spacer(10)
	button(column,"Download Free Desktop App",app.open_external.bind(app.desktop_url),64).add_theme_color_override("font_color",welcome.MINT)
	button(column,"Preview Supporter Pack   ·   $5",show_page.bind("Customize"),58)
	button(column,"Fence Solo vs AI Now",func(): practice=false; show_page("Start"),58)
	spacer(10)
	button(column,"Back",app.home,52)

func open_touches(origin: String) -> void:
	touches_origin = origin
	show_page("Touches")

func touch_browser() -> void:
	var count: int = app.bout_replays.size()
	label(column,"%d %s   ·   Choose a touch to review or export"%[count,"touch" if count==1 else "touches"],22,ICE)
	var fmt_row := HBoxContainer.new()
	fmt_row.add_theme_constant_override("separation",8)
	column.add_child(fmt_row)
	var fmt_names := ["16:9 Broadcast","9:16 Cut (POV → ¼×)","9:16 Dual POV"]
	for i in fmt_names.size():
		var fb := button(fmt_row,fmt_names[i],func():
			prefs.data.replay_format = i
			prefs.save()
			show_page("Touches"),48)
		fb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size",18)
		if int(prefs.data.replay_format)==i:
			fb.add_theme_stylebox_override("normal",style(Color("21496e"),true))
			fb.add_theme_color_override("font_color",welcome.MINT)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(584,450)
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	for i in range(count-1,-1,-1):
		var clip = app.bout_replays[i]
		var b := button(list,clip.summary(app.seat),app.watch_touch.bind(i,int(prefs.data.replay_format),"Touches",true),52)
		if clip.starred: b.add_theme_color_override("font_color",Color("ffce74"))
		elif i==count-1: b.add_theme_color_override("font_color",welcome.MINT)
	button(column,"Back to pause" if touches_origin=="Pause" else "Back to results",show_page.bind(touches_origin),54)

func courses() -> void:
	for i in 2:
		var lessons := Tutorial.ADVANCED if i else Tutorial.BASIC
		var total := lessons.size()
		var n: int = prefs.passed[i].size()
		var title := ("Advanced" if i else "Basic")+" tutorial"
		button(column,"%s    /    %d of %d    ·    %d%%"%[title,n,total,roundi(n*100./total)],app.resume_course.bind(i==1))
		label(column,"Tempo, blade work and all nine parries." if i else "Aim, score and move on the piste.",23,ICE)
		if i==0:
			var follow := CheckButton.new()
			follow.text = "Continue to Advanced after Basic"
			follow.button_pressed = prefs.follow_basic
			follow.add_theme_font_size_override("font_size",22)
			follow.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			follow.toggled.connect(func(on): prefs.follow_basic = on; prefs.save())
			column.add_child(follow)
		spacer(14)

func reset_course() -> void:
	var hard: bool = app.tutorial.advanced
	prefs.passed[int(hard)] = {}
	prefs.skipped[int(hard)] = {}
	app.start_tutorial(hard)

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
	scroll.custom_minimum_size = Vector2(584,223 if summary else 428)
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in total:
		var status := "Passed" if t.passed.has(i) else ("Skipped" if prefs.skipped[int(t.advanced)].has(i) else "")
		var b := button(list,"%02d    %s"%[i+1,t.lessons[i]],app.open_lesson.bind(i),50)
		var mark := label(b,status,18,Color("53e8b4") if t.passed.has(i) else ICE)
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		mark.position.x -= 22
	if summary:
		if not t.advanced:
			var next := button(column,"Continue to Advanced",app.resume_course.bind(true),56)
			if prefs.follow_basic:
				next.add_theme_color_override("font_color",welcome.MINT)
				next.grab_focus()
		button(column,"Coach bout   /   First to 5",app.start.bind(-1,0,0.,null,true),52)
		button(column,"Restart course",show_page.bind("ResetCourse"),50)
		button(column,"Tutorial menu",show_page.bind("Tutorial"),50)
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
	if page=="Settings" and return_page=="Home": app.preview_fencer()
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
func confirm_swap() -> void:
	var key: String = swap_actions[0]
	var other: String = swap_actions[1]
	var old: int = prefs.keys[key]
	prefs.keys[key] = prefs.keys[other]
	prefs.keys[other] = old
	show_page("Controls")

func restore_controls() -> void:
	prefs.keys = Human.new().keys
	prefs.data.reverse_wheel = int(OS.get_name()=="macOS")
	show_page("Controls")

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
		if previous!=null and previous!=waiting:
			swap_actions = [waiting,previous]
			show_page("Swap")
			return
		prefs.keys[waiting] = k
	show_page("Controls")
