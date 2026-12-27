extends RefCounted
const Diagram = preload("res://ui/parry_diagram.gd")
const Tutorial = preload("res://practice/tutorial.gd")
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
	if t.marker and not t.done and not t.failure: draw_guide(o,t)
	if t.done or t.failure:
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
	var nav := "       ".join(options)
	var width := ThemeDB.fallback_font.get_string_size(nav,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
	o.panel(48,965,width+54,68)
	o.text_at(Vector2(75,1008),nav,23,WHITE)

# Give small corrections more screen space without moving the real point.
static func draw_guide(o,t: Tutorial) -> void:
	var shift := Vector2(-32,386) if t.parry else Vector2.ZERO
	var center := Vector2(1714,235)+shift
	var offset := t.error*Vector2(-1,1)
	var distance := offset.length()
	var radius := 25.
	var length := radius*distance/t.tolerance
	if length>radius: length = minf(108.,radius+29.*log(distance/t.tolerance))
	var dot := center+offset.normalized()*length
	var ready := distance<=t.tolerance
	o.panel(1492 if t.parry else 1556,46+shift.y,380 if t.parry else 316,369)
	o.text_at(Vector2(1556,89)+shift,t.marker+"    /    GUIDE",20,o.ICE,316)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		o.draw_line(center-axis*110,center+axis*110,LINE,1.5,true)
	o.draw_arc(center,109,0,TAU,80,LINE,1.5,true)
	o.draw_circle(center,radius,Color(.1,.9,.68,.12),true,-1,true)
	o.draw_arc(center,radius,0,TAU,48,o.GREEN,3,true)
	if not ready: o.draw_dashed_line(dot,center,Color("82aaca"),2,6)
	o.draw_circle(dot,10,Color("071525"),true,-1,true)
	o.draw_circle(dot,7,o.GREEN if ready else GOLD,true,-1,true)
	var move := "Hold steady"
	if not ready:
		var dir := ""
		if absf(t.error.y)>.37*distance: dir = "up" if t.error.y>0 else "down"
		if absf(t.error.x)>.37*distance: dir += (" " if dir else "")+("right" if t.error.x>0 else "left")
		move = "Move "+dir
	o.text_at(Vector2(1556,389)+shift,move,24,o.GREEN if ready else GOLD,316)
