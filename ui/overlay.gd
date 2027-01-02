extends Control
const TutorialView = preload("res://ui/tutorial_view.gd")
var coach_keys := {}
var app
var diagnostics := true
var trail := PackedVector3Array()
var clock := 0.0
var flash := -1.0
var lights := [false,false]
const RED := Color("ff4052")
const GREEN := Color("30e9ac")
const ICE := Color("b4cfee")
const PANEL := Color("06101ee8")

func text_at(p: Vector2,s: String,font_size := 25,color := Color.WHITE,width := -1) -> void:
	if font_size<=26 and app:
		var extra: int = app.prefs.data.ui_size
		var enlarged := font_size+extra*(2 if font_size<21 else 1)
		if width>0:
			while enlarged>font_size and ThemeDB.fallback_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,enlarged).x>width:
				enlarged -= 1
		font_size = enlarged
	draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,font_size,color)
# Referee calls sit over a bright gym or stadium. An outline keeps them legible.
func call_at(p: Vector2,s: String,font_size: int,width: int) -> void:
	draw_string_outline(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,10,Color("06101ed0"))
	draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,Color.WHITE)
func panel(x: float,y: float,w: float,h: float) -> void:
	draw_rect(Rect2(x,y,w,h),PANEL)
func explanation(ref) -> String:
	var r = ref.rules
	if ref.phase=="Ready": return "Wait for Allez before you move."
	if ref.phase=="Fence": return "Fence!"
	if ref.phase=="Guard" and r.priority>=0: return "If time runs out tied, the fencer with priority wins."
	if ref.phase not in ["Halt","Decision"]: return ""
	if "Early start" in ref.reason: return "Early start. Wait for Allez before moving."
	match ref.reason:
		"Double touche":
			if r.priority>=0 or (r.winner<0 and r.score==[r.goal-1,r.goal-1] and ref.no_score):
				return "Both hit. The deciding touch must be a single."
			return "Both points landed within 45 ms. One point each."
		"Rear limit": return "Both feet crossed the back line. One point to the opponent."
		"Side line": return "A foot left the side of the piste. The fencer loses ground."
		"Corps-à-corps": return "Body contact stops the exchange."
		"Passage": return "The fencers passed. Return to guard."
		"Priorité": return "One extra minute. Priority breaks a tie if time runs out."
	return ""

func _draw() -> void:
	if not app or not app.world: return
	var w = app.world.a.w
	var mode: int = app.mode
	if app.prefs.data.mask:
		for s in [-1,1]:
			var center := Vector2(960+s*164,540)
			for j in 9:
				draw_arc(center,1152-j*5,-PI,PI,128,Color(0.02,0.03,0.05,0.19),4.6)
			if lights[app.seat]:
				draw_mask_reflection(center,s)
		for i in 16:
			draw_rect(Rect2(0,i*2,1920,2),Color(0.015,0.025,0.04,0.65-i*0.04))
	if app.tutorial:
		TutorialView.draw(self,app.tutorial,coach_keys)
		return
	if mode<0:
		if app.online:
			panel(1570,36,300,46)
			text_at(Vector2(1570,67),app.online.quality_text(),21,app.online.quality_color(),300)
		var ref = app.ref
		var r = ref.rules
		if r.goal==5:
			panel(56,40,338,47)
			text_at(Vector2(56,71),"PRACTICE    /    FIRST TO 5",21,GREEN,338)
		panel(681,34,558,98)
		var secs := ceili(maxf(0,ref.wait) if ref.phase=="Break" else r.remaining/1e6)
		text_at(Vector2(871,89),"%d:%02d"%[secs/60,secs%60],42,Color.WHITE,178)
		var coach_bout: bool = r.goal==5 and not app.online
		var other := "COACH" if coach_bout else "RIVAL"
		text_at(Vector2(871,117),"PERIOD  %d / 3"%r.period if r.priority<0 else ("PRIORITY   YOU" if r.priority==app.seat else "PRIORITY   "+other),17,ICE,178)
		for i in 2:
			var x := 681+i*379
			var color := RED if i==0 else GREEN
			draw_rect(Rect2(x,34,179,8 if not r.lights[i] else 96),Color(color,0.8))
			text_at(Vector2(x,94),"%02d"%r.score[i],45,Color.WHITE,179)
			var rival: String = other if app.online or coach_bout else str(app.bot.LEVELS[app.level]).substr(4).to_upper()
			text_at(Vector2(x,118),"YOU" if i==app.seat else rival,17,Color.WHITE,179)
		if r.passive>0: text_at(Vector2(761,155),"P-RED",16,RED,398)
		if ref.phase!="Fence" or ref.wait>0:
			call_at(Vector2(660,202),ref.subtitle,36,600)
			if app.prefs.data.guidance and not app.online and (r.goal==5 or app.prefs.bout_count==0):
				var line := explanation(ref)
				if line:
					panel(530,218,860,53)
					text_at(Vector2(540,253),line,24,GREEN if ref.phase=="Fence" else Color.WHITE,840)
			if ref.phase=="Break":
				var tip: String = "Skip break  ·  "+app.menu.key_name(app.prefs.keys.skip)
				if app.online: tip = "Waiting for opponent" if app.online.skip_requested else "Vote to skip  ·  "+app.menu.key_name(app.prefs.keys.skip)
				text_at(Vector2(660,252),tip,22,ICE,600)
	else:
		var drills = app.world.drills
		panel(48,45,455,151 if mode==drills.ATTACK else 98)
		text_at(Vector2(73,86),drills.NAMES[mode].to_upper(),26)
		text_at(Vector2(73,119),"RESET  "+app.menu.key_name(app.prefs.keys.reset)+"      DATA  "+app.menu.key_name(app.prefs.keys.diagnostics)+"      PAUSE  ESC",18,ICE)
		if mode==drills.ATTACK:
			draw_line(Vector2(73,139),Vector2(478,139),Color("314764"),1.)
			var hand := "Right" if drills.partner_hand>0 else "Left"
			text_at(Vector2(73,174),"Opponent   "+hand+"-handed",21)
			text_at(Vector2(338,173),"SWITCH  "+app.menu.key_name(app.prefs.keys.switch_hand),18,GREEN,140)
		if mode!=drills.SPARRING: text_at(Vector2(355,87),"%03d"%drills.hits[0],28,GREEN,120)
		if drills.halt_reason:
			panel(704,91,512,93)
			text_at(Vector2(704,130),"HALT   ·   "+drills.halt_reason,27,Color.WHITE,512)
			text_at(Vector2(704,163),"Returning to guard",21,ICE,512)
		if lights[0] or lights[1]:
			if lights[0] and lights[1]:
				draw_rect(Rect2(760,55,200,9),RED)
				draw_rect(Rect2(960,55,200,9),GREEN)
			else:
				draw_rect(Rect2(760,55,400,9),RED if lights[0] else GREEN)
		if diagnostics:
			var cam = app.camera
			var prev := Vector2.ZERO
			for point in trail:
				if cam.is_position_behind(point): continue
				var pos: Vector2 = cam.unproject_position(point)
				if prev: draw_line(prev,pos,Color(0.36,0.91,1,0.53),2,true)
				prev = pos
			for p in [w.requested,w.tip()]:
				if not cam.is_position_behind(p): draw_arc(cam.unproject_position(p),10,0,TAU,24,Color("ffc55c") if p==w.requested else GREEN,2.5,true)
			if mode==drills.BLADE_WORK:
				panel(1356,45,516,188)
				text_at(Vector2(1380,82),"BEAT",19,ICE)
				var direction := "left" if w.handed>0 else "right"
				text_at(Vector2(1380,114),"Lower to blade height and beat "+direction+".",21)
				text_at(Vector2(1380,154),"FLICK",19,ICE)
				text_at(Vector2(1380,186),"Raise your hand and reach over the guard.",21)
				text_at(Vector2(1380,215),"Snap the point down, then stop.",21)
			if mode>=2 and (drills.blade_distance>=0 or drills.guard_contact or drills.touch_received):
				var top := 245 if mode==drills.BLADE_WORK else 45
				draw_blade_contact(drills,w.cfg.blade_length,top)
			var a = app.world.a
			if app.prefs.data.practice_info:
				draw_info(a,w,drills,mode)
			for foot in [a.front,a.rear]:
				if not cam.is_position_behind(foot): draw_circle(cam.unproject_position(foot),9,ICE)
	if app.in_touch_grace():
		var latest = app.bout_replays[-1]
		var num := int(latest.touch_number)
		var accent := Color("ffce74") if latest.starred else GREEN
		var py := 36.
		if mode<0 and app.ref and app.ref.rules.goal==5: py = 96.
		elif mode>=0: py = 206.
		var prompt := ""
		if app.online:
			prompt = ("★  Touch #%02d saved for Results   ·   [R] Undo"%num) if latest.starred else ("[R]   ★ Bookmark Touch #%02d for Results"%num)
		elif mode<0:
			prompt = "[R]   Replay touch %d"%num
		else:
			var pk: int = app.practice_studio_key()
			var klabel: String = app.menu.key_name(pk) if pk!=0 else "ESC"
			prompt = "[%s]   Replay touch %d"%[klabel,num]
		# Size the panel to the prompt so a short label does not float in a wide box.
		var prompt_size: int = 20+int(app.prefs.data.ui_size)
		var box := minf(504.,ThemeDB.fallback_font.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,prompt_size).x+44.)
		panel(56,py,box,48)
		draw_rect(Rect2(56,py,5,48),accent)
		text_at(Vector2(68,py+32),prompt,20,accent,int(box)-24)

# The wearer sees a soft reflection on the inside of the upper binding.
func draw_mask_reflection(center: Vector2,side: int) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 25:
		var angle := lerpf(.12,.54,i/24.)
		points.append(center+Vector2(-side*cos(angle),-sin(angle))*1132.)
		colors.append(Color(RED if app.seat==0 else GREEN,.06*smoothstep(.12,.45,angle)))
	for band in 4:
		draw_polyline_colors(points,colors,40.-band*10.,true)

func draw_blade_contact(drills,length: float,top: float) -> void:
	var met: float = drills.blade_distance
	var last: float = drills.last_blade_distance
	var height := 155 if met>=0 else 65
	if met>=0 and drills.touch_received: height += 36
	panel(1330,top,542,height)
	if met<0:
		var event := "Guard contact only" if drills.guard_contact else "No blade contact"
		if drills.touch_received: event = "Touch received   ·   "+event
		text_at(Vector2(1354,top+40),event,21,ICE)
		return
	var live: bool = drills.blade_loaded
	var color := GREEN if live else Color("ffc55c")
	var status := "At touch" if live and drills.touch_received else ("On blade" if live else "Released")
	text_at(Vector2(1354,top+35),"Total contact    %d ms"%roundi(drills.blade_time*1000),22)
	text_at(Vector2(1700,top+35),status,21,color,148)
	# Show the measured arc positions on the player's blade, from bell to tip.
	var base := Vector2(1358,top+72)
	var axis := Vector2(484,0)
	draw_line(base,base+axis,Color("6682a0"),3)
	for mark in 10:
		var p := base+axis*(mark/9.)
		draw_line(p-Vector2(0,6),p+Vector2(0,6),ICE,2)
	var start := base+axis*(met/length)
	var end := base+axis*(last/length)
	draw_line(start,end,color,5)
	draw_arc(start,9,0,TAU,24,Color.WHITE,2.5,true)
	draw_circle(end,6,color,true,-1.,true)
	text_at(Vector2(1354,top+101),"GUARD",16,ICE)
	text_at(Vector2(1750,top+101),"TIP",16,ICE,158)
	text_at(Vector2(1354,top+135),"First   %d cm"%roundi(met*100),20)
	var label := "Now" if live and not drills.touch_received else "Last"
	text_at(Vector2(1505,top+135),"%s   %d cm from guard"%[label,roundi(last*100)],20,color)
	if drills.touch_received:
		var timing := "Hit during blade contact" if live else "Hit %d ms after blade contact"%roundi(drills.release_to_hit*1000)
		text_at(Vector2(1354,top+170),timing,21,RED)

func draw_info(a,w,drills,mode: int) -> void:
	panel(48,689,454,345)
	var distance: float = a.center.distance_to(drills.target.center.slide(Vector3.UP) if mode<=1 else app.world.b.center)
	var phase: String = "Flèche" if a.phase in ["cross","run","sprint","brake","settle"] else a.phase.capitalize()
	var lines := [
		"POINT CONTROL     /     240 Hz",
		"Distance   %.2f m     Arm   %.0f%%"%[distance,w.extension*100],
		"Flex   %.1f mm     Contact   %.1f N"%[maxf(w.load_contact.sag,w.beam.bend.length())*1000,w.contact],
		"Button   %.2f mm     %.1f N"%[w.button.travel*1000,absf(w.button.force)],
		"Peak tip   %.1f m/s     Blade   %.1f N"%[drills.peak_speed,drills.peak_force],
		"Stance   %.2f m     Lead   %.0f%%"%[a.front.distance_to(a.rear),a.weight*100],
		"%s    %.2f m/s"%[phase,a.velocity.length()],
		"%.0f μs / tick     %d fps"%[app.cost,Engine.get_frames_per_second()]
	]
	for i in lines.size(): text_at(Vector2(72,730+i*38),lines[i],21,ICE if i==0 else Color.WHITE)
