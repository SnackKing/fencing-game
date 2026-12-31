extends RefCounted
const Diagram = preload("res://ui/parry_diagram.gd")
const Tutorial = preload("res://practice/tutorial.gd")
const EDGE := Color("071525")
const GOLD := Color("ffcf80")
const LINE := Color("365271")
const WHITE := Color("f3f8ff")

# Keep the controls legible with custom bindings and the wheel preference.
static func bindings(menu,keys: Dictionary) -> Dictionary:
	var names := {}
	for action in keys: names[action] = menu.key_name(keys[action])
	names.independent = menu.hand_drag(false)
	names.linked = menu.hand_drag(true)
	return names

static func lines(value: String,px: int) -> Array[String]:
	var rows: Array[String] = [""]
	for word in value.split(" "):
		var next := (rows[-1]+" "+word).strip_edges()
		if ThemeDB.fallback_font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>548:
			rows.append(word)
		else: rows[-1] = next
	return rows

static func draw(o,t: Tutorial,keys: Dictionary) -> void:
	var app = o.app
	var cam: Camera3D = app.camera
	var tip: Vector3 = app.world.a.w.tip()
	var prev := Vector2.ZERO
	for p in o.trail:
		if cam.is_position_behind(p): continue
		var pos := cam.unproject_position(p)
		if prev: o.draw_line(prev,pos,Color(.42,.94,1,.63),2.5,true)
		prev = pos
	if not cam.is_position_behind(tip):
		var point := cam.unproject_position(tip)
		o.draw_arc(point,11,0,TAU,28,Color("03131b"),5,true)
		o.draw_arc(point,11,0,TAU,28,o.GREEN,3,true)
	var accent: Color = GOLD if t.failure else o.GREEN
	var headline := t.title
	if t.parry and t.title in t.Parry.NAMES: headline = "Parry %d   /   %s"%[t.parry.number,t.title]
	var instruction := t.task
	var detail := t.hint
	if t.done:
		instruction = "Drill passed"
		detail = t.result
	elif t.failure:
		instruction = "Try again"
		detail = t.failure
	var actions := lines(instruction.format(keys),29)
	var notes := lines(detail.format(keys),24)
	var height := 181+actions.size()*38+notes.size()*32
	o.panel(48,46,606,height)
	var course := "ADVANCED" if t.advanced else "BASIC"
	o.text_at(Vector2(76,89),"%s     /     %02d  OF  %02d"%[course,t.index+1,t.lessons.size()],20,o.ICE)
	if t.rate<1. and not t.done and not t.failure:
		var status := "SLOW MOTION"
		if t.parry and t.parry.clock==t.parry.cue: status = "PAUSED FOR SWEEP"
		if t.title=="Parry and riposte" and t.parry.clock==405: status = "PAUSED TO RETURN"
		o.text_at(Vector2(414,89),status,18,GOLD,226)
	var step := 550./t.lessons.size()
	for i in t.lessons.size():
		var col: Color = o.GREEN if t.passed.has(i) else (o.ICE if t.index==i else LINE)
		o.draw_rect(Rect2(76+i*step,110,step-5,5),col)
	o.text_at(Vector2(76,168),headline,37,WHITE)
	var y := 219
	for line in actions:
		o.text_at(Vector2(76,y),line,29,accent)
		y += 38
	y += 4
	for line in notes:
		o.text_at(Vector2(76,y),line,24,o.ICE)
		y += 32
	if t.parry: Diagram.draw(o,t.parry,t.hand)
	if not t.done and not t.failure:
		if t.parry:
			draw_preparation(o,t)
		elif t.title=="High feint":
			draw_feint(o,t)
		elif t.marker: draw_guide(o,t)
	if t.done or t.failure:
		if t.contact_note:
			o.panel(48,144+height,606,59)
			o.text_at(Vector2(76,182+height),t.contact_note,22,o.ICE)
		o.panel(48,60+height,606,78)
		if t.done:
			var next := "Course review" if t.index+1==t.lessons.size() else "Up next     /     "+str(t.lessons[t.index+1])
			o.text_at(Vector2(76,109+height),next,25,accent)
			o.draw_rect(Rect2(48,132+height,606*t.success_time/t.SUCCESS_DELAY,6),accent)
		else:
			o.text_at(Vector2(76,110+height),keys.reset+"     /     Retry drill",27,accent)
	var options := PackedStringArray()
	if t.index>0 and not app.prefs.keys.values().has(KEY_LEFT): options.append("←   Previous")
	if not app.prefs.keys.values().has(KEY_RIGHT): options.append("→   Next" if t.done else "→   Skip")
	options.append(keys.reset+"   Retry")
	options.append("Esc   Drill menu")
	if app.mode>=2:
		var hand := "Right" if app.world.b.hand>0 else "Left"
		options.append(keys.switch_hand+"   Coach · "+hand)
	var nav := "       ".join(options)
	var width := ThemeDB.fallback_font.get_string_size(nav,HORIZONTAL_ALIGNMENT_LEFT,-1,23+int(app.prefs.data.ui_size)).x
	o.panel(48,965,width+54,68)
	o.text_at(Vector2(75,1008),nav,23,WHITE)

# Keep both preparation guides on screen. Their targets do not exchange
# places when a small correction crosses a tolerance boundary.
static func draw_preparation(o,t: Tutorial) -> void:
	o.panel(1492,430,380,272)
	var set_up := t.parry.clock<0
	for i in 2:
		var x := 1589+186*i
		var label := "POINT" if i==0 else "HAND"
		var error := t.point_error if i==0 else t.hand_error
		var tolerance := t.POINT_WINDOW if i==0 else t.HAND_WINDOW
		var ready := t.point_set if i==0 else t.hand_set
		var active := set_up and not ready and (i==0 or t.point_set)
		if active: o.draw_rect(Rect2(x-87,441,174,230),GOLD,false,2.)
		o.text_at(Vector2(x-90,471),label,20,GOLD if active else o.ICE,180)
		var dir := dial(o,Vector2(x,556),error,tolerance,ready,66.)
		o.text_at(Vector2(x-90,663),"Set" if ready else dir.capitalize(),22,o.GREEN if ready else GOLD,180)
	var progress := clampf(t.hold/t.SETTLE,0.,1.) if set_up else 1.
	o.draw_rect(Rect2(1517,684,330,4),LINE)
	o.draw_rect(Rect2(1517,684,330*progress,4),o.GREEN)
	# The stroke is a separate guide, below the two setup positions.
	if t.marker:
		o.panel(1492,714,380,310)
		o.text_at(Vector2(1492,753),t.marker,20,GOLD,380)
		var ready := t.error.length()<=t.tolerance
		var dir := dial(o,Vector2(1682,868),t.error,t.tolerance,ready,91.)
		o.text_at(Vector2(1492,995),"Hold steady" if ready else "Move "+dir,23,o.GREEN if ready else GOLD,380)

static func draw_feint(o,t: Tutorial) -> void:
	var app = o.app
	var high := t.stage==0
	var arm: float = app.world.a.w.extension
	var in_band := arm>=.53 and arm<=.80
	var target: Vector3 = app.world.b.joints.mask if high else app.world.b.joints.chest-Vector3.UP*.23
	if not app.camera.is_position_behind(target):
		var mark: Vector2 = app.camera.unproject_position(target)
		var radius := 57.
		o.draw_arc(mark,radius,0,TAU,64,EDGE,7.,true)
		o.draw_arc(mark,radius,0,TAU,64,GOLD,3.,true)
		o.draw_line(mark+Vector2(radius,0),mark+Vector2(100,0),GOLD,2.,true)
		o.panel(mark.x+100,mark.y-24,138,48)
		o.text_at(mark+Vector2(100,8),"FAKE" if high else "TOUCH",20,GOLD,138)
	o.panel(1450,46,422,270)
	for i in 3:
		var title: String = ["Threaten the mask","Aim at the jacket","Extend to score"][i]
		var color: Color = o.GREEN if i<=t.stage else o.ICE
		o.text_at(Vector2(1478,89+40*i),"%02d    %s"%[i+1,title],23,color)
	o.draw_line(Vector2(1478,193),Vector2(1844,193),LINE,2)
	o.text_at(Vector2(1478,234),"ARM EXTENSION",19,o.ICE)
	o.text_at(Vector2(1740,234),"%d%%"%roundi(arm*100.),23,WHITE,104)
	o.draw_rect(Rect2(1478,259,366,13),LINE)
	var band := Vector2(.53,.80) if t.stage<2 else Vector2(.80,1.)
	o.draw_rect(Rect2(1478+366*band.x,259,366*(band.y-band.x),13),o.GREEN)
	var x := 1478+366*arm
	o.draw_line(Vector2(x,250),Vector2(x,281),EDGE,9)
	o.draw_line(Vector2(x,250),Vector2(x,281),WHITE if in_band or not high else GOLD,5)
	if t.marker: draw_guide(o,t,Vector2(0,286))

static func draw_guide(o,t: Tutorial,shift := Vector2.ZERO) -> void:
	o.panel(1556,46+shift.y,316,369)
	o.text_at(Vector2(1556,89)+shift,t.marker+"    /    GUIDE",20,o.ICE,316)
	var ready := t.error.length()<=t.tolerance
	var dir := dial(o,Vector2(1714,235)+shift,t.error,t.tolerance,ready,109.)
	if t.title in ["Beat","Forte pressure"] and t.stage==0:
		o.draw_rect(Rect2(1572,402,284,6),LINE)
		o.draw_rect(Rect2(1572,402,284*clampf(t.hold/t.BLADE_SETTLE,0.,1.),6),o.GREEN)
	o.text_at(Vector2(1556,389)+shift,"Hold steady" if ready else "Move "+dir,24,o.GREEN if ready else GOLD,316)

# Magnify small adjustments on the display only.
static func dial(o,center: Vector2,error: Vector2,tolerance: float,ready: bool,size: float) -> String:
	var offset := error*Vector2(-1,1)
	var distance := offset.length()
	var radius := maxf(19.,size*.23)
	var length := radius*distance/tolerance
	if length>radius: length = minf(size,radius+size*.27*log(distance/tolerance))
	if ready: length = minf(radius,length)
	var dot := center+offset.normalized()*length
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		o.draw_line(center-axis*size,center+axis*size,LINE,1.5,true)
	o.draw_arc(center,size,0,TAU,80,LINE,1.5,true)
	o.draw_circle(center,radius,Color(.1,.9,.68,.12),true,-1,true)
	o.draw_arc(center,radius,0,TAU,48,o.GREEN,3,true)
	if not ready: o.draw_dashed_line(dot,center,Color("82aaca"),2,6)
	o.draw_circle(dot,10,EDGE,true,-1,true)
	o.draw_circle(dot,7,o.GREEN if ready else GOLD,true,-1,true)
	var dir := ""
	if absf(error.y)>.37*distance: dir = "up" if error.y>0 else "down"
	if absf(error.x)>.37*distance: dir += (" " if dir else "")+("right" if error.x>0 else "left")
	return dir
