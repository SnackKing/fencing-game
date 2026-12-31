extends Control
## Referee camera graphics are visible only after the scoring decision.
const Replay = preload("res://replay/touch_replay.gd")
const HUD = preload("res://ui/overlay.gd")
const PANEL := Color("071424f5")
const MUTED := Color("b3c7dc")
const GOLD := Color("ffce74")
const COLORS := [HUD.RED,HUD.GREEN]
const BAR := Rect2(534,934,852,92)
# A quarter second of solved point positions, independent of playback speed.
const TRAIL_TICKS := 60
var skip := Button.new()
var replay: Replay
var camera: Camera3D
var score: Array

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip.custom_minimum_size = Vector2(272,64)
	skip.position = Vector2(1592,48)
	skip.focus_mode = Control.FOCUS_NONE
	skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip.add_theme_font_size_override("font_size",24)
	for state in ["normal","hover","pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = PANEL if state=="normal" else Color("26466a")
		box.border_color = Color("607994") if state=="normal" else Color.WHITE
		box.set_border_width_all(1)
		box.set_content_margin_all(12.)
		box.set_corner_radius_all(6)
		skip.add_theme_stylebox_override(state,box)
	add_child(skip)
	hide()

func present(clip: Replay,cam: Camera3D,points: Array,key: String) -> void:
	replay = clip
	camera = cam
	score = points
	skip.text = "Skip replay    "+key
	skip.size = skip.get_combined_minimum_size()
	skip.position.x = 1864-skip.size.x
	show()

func label(at: Vector2,value: String,px: int,color := Color.WHITE,width := -1.) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(ThemeDB.fallback_font,at,value,align,width,px,color)

func _draw() -> void:
	if not replay or not replay.playing: return
	draw_rect(Rect2(56,48,318,64),PANEL)
	draw_rect(Rect2(56,48,5,64),GOLD)
	var icon := Vector2(98,80)
	draw_arc(icon,14.,-1.48,3.27,36,GOLD,3.,true)
	draw_colored_polygon(PackedVector2Array([Vector2(91,66),Vector2(101,59),Vector2(101,73)]),GOLD)
	label(Vector2(130,89),"REPLAY",25)
	draw_line(Vector2(253,64),Vector2(253,96),Color("476077"),2.)
	var speed := "1×" if replay.speed==1. else "¼×"
	label(Vector2(256,89),"HIT" if replay.tick==replay.last_tick else speed,25,GOLD,114)
	for side in 2: draw_tip(side)
	draw_result()

func draw_tip(side: int) -> void:
	var hit := replay.touches[side]
	var landed := replay.landed(side)
	var end_tick := hit.tick if landed else replay.tick
	var color: Color = COLORS[side]
	var p := camera.unproject_position(hit.point if landed else replay.blade_at(side,end_tick)[-1])
	# Project the tip history through the current camera so camera motion
	# doesn't leave a false trail. Stop each trace at its own switch closure.
	var previous := p
	for age in range(2,mini(TRAIL_TICKS,end_tick-replay.first_tick)+1,2):
		var point := camera.unproject_position(replay.blade_at(side,end_tick-age)[-1])
		var strength := 1.-float(age)/TRAIL_TICKS
		if previous.distance_squared_to(point)>.16:
			draw_line(previous,point,Color(Color("05111f"),strength*.65),3.+strength*4.,true)
			if side==0 or age%16<10:
				draw_line(previous,point,Color(color,strength*.98),1.+strength*3.5,true)
			previous = point
	draw_circle(p,9.,Color("061120"),true,-1.,true)
	if side==0: draw_circle(p,6.5,color,true,-1.,true)
	else: draw_colored_polygon(PackedVector2Array([p+Vector2.UP*8,p+Vector2.RIGHT*8,p+Vector2.DOWN*8,p+Vector2.LEFT*8]),color)
	if landed:
		draw_arc(p,17.,0.,TAU,56,Color("081220"),6.,true)
		draw_arc(p,17.,0.,TAU,56,color,3.,true)
		var pulse := minf(1.,replay.hold*2.8)
		draw_arc(p,23.+pulse*26.,0.,TAU,60,Color(color,1.-pulse),3.,true)

func draw_result() -> void:
	draw_rect(BAR,PANEL)
	for side in 2:
		var x := BAR.position.x+float(side)*BAR.size.x
		var sign_x := 1. if side==0 else -1.
		draw_rect(Rect2(x-(6 if side else 0),BAR.position.y,6,BAR.size.y),COLORS[side])
		label(Vector2(x+sign_x*57.-32.,995),"%02d"%score[side],39,Color.WHITE,64)
		label(Vector2(x+sign_x*162.-72.,989),"YOU" if side==0 else "OPPONENT",20,MUTED,144)
		draw_line(Vector2(x+sign_x*242.,956),Vector2(x+sign_x*242.,1004),Color("354b63"),2.)
	var result := "You score" if replay.touches[0] else "Opponent scores"
	if replay.touches[0] and replay.touches[1]:
		result = "Double touch" if replay.awarded else "Double · No point"
	var regions := PackedStringArray()
	for side in [1,0]:
		var hit := replay.touches[side]
		if replay.landed(side):
			regions.append(("Your " if side==1 else "Their ")+hit.region.to_lower())
	label(Vector2(776,978 if regions else 990),result,27,Color.WHITE,368)
	if regions:
		var caption := "  ·  ".join(regions)
		var width := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		label(Vector2(776,1007),caption,mini(20,floori(20.*360./width)),MUTED,368)
	draw_rect(Rect2(BAR.position.x,BAR.end.y,BAR.size.x,4),Color("30455a"))
	draw_rect(Rect2(BAR.position.x,BAR.end.y,BAR.size.x*replay.progress,4),GOLD)
