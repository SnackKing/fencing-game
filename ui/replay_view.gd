extends Control
## Referee camera graphics and 9:16 social capture director.
const Replay = preload("res://replay/touch_replay.gd")
const HUD = preload("res://ui/overlay.gd")
signal format_changed(new_format: int)
signal touch_stepped(delta: int)
signal restart_requested
signal export_requested(target: int)
signal studio_requested
const PANEL := Color("071424f5")
const PILLAR := Color("040a12")
const MUTED := Color("b3c7dc")
const GOLD := Color("ffce74")
const MINT := Color("56efbc")
const COLORS := [HUD.RED,HUD.GREEN]
const BAR := Rect2(534,934,852,92)
const FRAME_9_16 := Rect2(656,0,608,1080)
# Inside 9:16 (608x1080): avoid top ~9%, bottom ~23.5% captions and right ~14.5% buttons.
const SAFE_BADGE := Rect2(676,96,268,52)
const SAFE_BAR := Rect2(676,750,500,74)
# A quarter second of solved point positions, independent of playback speed.
const TRAIL_TICKS := 60

var skip := Button.new()
var studio_btn: Button
var pause_btn: Button
var star_btn: Button
var format_buttons: Array[Button] = []
var prev_touch: Button
var next_touch: Button
var again: Button
var loop_btn: Button
var pov_btn: Button
var guide_btn: Button
var tiktok_btn: Button
var insta_btn: Button
var save_btn: Button
var export_status := ""
var export_busy := false
var split_holder := Control.new()
var sub_top := SubViewport.new()
var sub_bottom := SubViewport.new()
var cam_top := Camera3D.new()
var cam_bottom := Camera3D.new()
var tex_top := TextureRect.new()
var tex_bottom := TextureRect.new()

var replay: Replay
var camera: Camera3D
var score: Array = [0,0]
var seat := 0
var skip_key := "Enter"
var post_bout := false
var return_origin := "Results"
var touch_index := 0
var touch_total := 0
var show_safe_guides := false

func _make_button(text_value: String,min_size: Vector2,action: Callable) -> Button:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",20)
	_style_button(b,false)
	b.pressed.connect(action)
	add_child(b)
	return b

func _style_button(b: Button,selected: bool) -> void:
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		if state=="disabled":
			box.bg_color = Color("07122088")
			box.border_color = Color("2b3e52")
		elif selected and state=="normal":
			box.bg_color = Color("1d3f63")
			box.border_color = MINT
		else:
			box.bg_color = PANEL if state=="normal" else Color("26466a")
			box.border_color = Color("607994") if state=="normal" else Color.WHITE
		box.set_border_width_all(2 if selected else 1)
		box.set_content_margin_all(10.)
		box.set_corner_radius_all(6)
		b.add_theme_stylebox_override(state,box)
	b.add_theme_color_override("font_color",MINT if selected else Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("5f768d"))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_holder.show_behind_parent = true
	split_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(split_holder)
	for pair in [[sub_top,cam_top,tex_top,0.],[sub_bottom,cam_bottom,tex_bottom,542.]]:
		var sv: SubViewport = pair[0]
		var cam: Camera3D = pair[1]
		var rect: TextureRect = pair[2]
		sv.size = Vector2i(608,538)
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		cam.near = 0.023
		sv.add_child(cam)
		add_child(sv)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.position = Vector2(FRAME_9_16.position.x,pair[3])
		rect.size = Vector2(608,538)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split_holder.add_child(rect)
	split_holder.hide()

	skip.custom_minimum_size = Vector2(272,64)
	skip.position = Vector2(1592,48)
	skip.focus_mode = Control.FOCUS_NONE
	skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip.add_theme_font_size_override("font_size",23)
	_style_button(skip,false)
	add_child(skip)

	var names := ["16:9","9:16 Cut","9:16 Split"]
	for i in names.size():
		format_buttons.append(_make_button(names[i],Vector2(122,48),_select_format.bind(i)))
	studio_btn = _make_button("Open Studio    R",Vector2(252,64),func(): studio_requested.emit())
	studio_btn.add_theme_font_size_override("font_size",22)
	_style_button(studio_btn,true)
	pause_btn = _make_button("Pause  Space",Vector2(150,48),_toggle_pause)
	star_btn = _make_button("☆  Bookmark",Vector2(166,48),_toggle_star)
	prev_touch = _make_button("◀  Prev",Vector2(132,48),func(): touch_stepped.emit(-1))
	next_touch = _make_button("Next  ▶",Vector2(132,48),func(): touch_stepped.emit(1))
	again = _make_button("Replay",Vector2(132,48),func(): restart_requested.emit())
	loop_btn = _make_button("Loop: Off",Vector2(142,48),_toggle_loop)
	pov_btn = _make_button("POV: You",Vector2(276,48),_toggle_pov)
	guide_btn = _make_button("Safe guides: Off",Vector2(276,48),_toggle_guides)
	tiktok_btn = _make_button("Export  →  TikTok",Vector2(292,52),func(): export_requested.emit(1))
	insta_btn = _make_button("Export  →  Instagram",Vector2(292,52),func(): export_requested.emit(2))
	save_btn = _make_button("Save 9:16 Video",Vector2(292,48),func(): export_requested.emit(0))
	_style_button(tiktok_btn,true)
	hide()

func attach_world(world_3d: World3D,msaa: int) -> void:
	for sv in [sub_top,sub_bottom]:
		if sv.world_3d!=world_3d: sv.world_3d = world_3d
		sv.msaa_3d = msaa as Viewport.MSAA

func set_split_active(enabled: bool) -> void:
	split_holder.visible = enabled
	var mode := SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	sub_top.render_target_update_mode = mode
	sub_bottom.render_target_update_mode = mode
	if enabled:
		tex_top.texture = sub_top.get_texture()
		tex_bottom.texture = sub_bottom.get_texture()
		# Top pane hides local viewer's head/torso (layer 2); bottom hides opponent's (layer 4).
		cam_top.cull_mask = 0xfffff & ~2
		cam_bottom.cull_mask = 0xfffff & ~4
	else:
		tex_top.texture = null
		tex_bottom.texture = null
		sub_top.world_3d = null
		sub_bottom.world_3d = null

func _exit_tree() -> void:
	set_split_active(false)

func update_split_cameras() -> void:
	if not replay or replay.format!=Replay.Format.VERTICAL_SPLIT: return
	replay.place_pov_camera(cam_top,seat,true)
	replay.place_pov_camera(cam_bottom,1-seat,true)
	cam_top.fov = 72.
	cam_bottom.fov = 72.

func _select_format(new_format: int) -> void:
	if not replay: return
	format_changed.emit(new_format)

func _toggle_loop() -> void:
	if not replay: return
	replay.loop_playback = not replay.loop_playback
	_layout_controls()

func _toggle_pov() -> void:
	if not replay: return
	replay.pov_side = 1-replay.pov_side
	_layout_controls()
	queue_redraw()

func _toggle_guides() -> void:
	show_safe_guides = not show_safe_guides
	_layout_controls()
	queue_redraw()

func _toggle_pause() -> void:
	if not replay: return
	replay.paused = not replay.paused
	_layout_controls()
	queue_redraw()

func _toggle_star() -> void:
	if not replay: return
	replay.starred = not replay.starred
	_layout_controls()
	queue_redraw()

func set_export_busy(busy: bool) -> void:
	export_busy = busy
	for b in [skip,studio_btn,pause_btn,star_btn,prev_touch,next_touch,again,loop_btn,pov_btn,guide_btn,tiktok_btn,insta_btn,save_btn]+format_buttons:
		if b: b.disabled = busy
	if not busy and replay:
		_layout_controls()

func present(clip: Replay,cam: Camera3D,points: Array,key: String,viewer := 0,browsing := false,index := 0,total := 0,origin := "Results") -> void:
	replay = clip
	camera = cam
	score = points
	seat = viewer
	skip_key = key
	post_bout = browsing
	return_origin = origin
	touch_index = index
	touch_total = total
	if not export_busy: export_status = ""
	_layout_controls()
	show()

func _layout_controls() -> void:
	if not replay: return
	var vertical := replay.format!=Replay.Format.VERTICAL_SPLIT and replay.format!=Replay.Format.WIDE or replay.format==Replay.Format.VERTICAL_SPLIT
	set_split_active(replay.format==Replay.Format.VERTICAL_SPLIT)

	# Automatic 3-second mid-bout broadcast replay stays completely uncluttered:
	# only two clean top-right prompts (Open Studio [R] and Skip replay [Enter]).
	if not post_bout:
		skip.text = "Skip replay    "+skip_key
		skip.size = skip.get_combined_minimum_size()
		skip.position = Vector2(1864-skip.size.x,48)
		studio_btn.visible = true
		_style_button(studio_btn,true)
		studio_btn.size = Vector2(252,64)
		studio_btn.position = Vector2(skip.position.x-266,48)
		for b in [pause_btn,star_btn,prev_touch,next_touch,again,loop_btn,pov_btn,guide_btn,tiktok_btn,insta_btn,save_btn]+format_buttons:
			if b: b.visible = false
		return

	studio_btn.visible = false
	for i in format_buttons.size():
		format_buttons[i].visible = true
		_style_button(format_buttons[i],replay.format==i)
	pause_btn.visible = true
	pause_btn.text = "Play  Space" if replay.paused else "Pause  Space"
	_style_button(pause_btn,replay.paused)
	star_btn.visible = true
	star_btn.text = "★  Bookmarked" if replay.starred else "☆  Bookmark"
	_style_button(star_btn,replay.starred)
	loop_btn.text = "Loop: "+("On" if replay.loop_playback else "Off")
	_style_button(loop_btn,replay.loop_playback)
	var pov_you := replay.pov_side==seat
	pov_btn.text = "Act 1 POV: "+("You" if pov_you else "Opponent")
	guide_btn.text = "Safe guides: "+("On" if show_safe_guides else "Off")
	_style_button(guide_btn,show_safe_guides)

	var base_label := "Back to results"
	if return_origin=="Bout": base_label = "Resume bout"
	elif return_origin=="Pause": base_label = "Back to pause"
	elif return_origin=="Touches": base_label = "Back to list"
	skip.text = base_label+"    Esc"
	skip.size = skip.get_combined_minimum_size()

	var nav_visible := touch_total>1
	prev_touch.visible = nav_visible
	next_touch.visible = nav_visible
	prev_touch.disabled = touch_index<=0
	next_touch.disabled = touch_index>=touch_total-1
	again.visible = true
	loop_btn.visible = true
	pov_btn.visible = replay.format==Replay.Format.VERTICAL_CUT
	guide_btn.visible = vertical
	tiktok_btn.visible = true
	insta_btn.visible = true
	save_btn.visible = true
	_style_button(tiktok_btn,true)

	if vertical:
		# Place all interactive controls in the left/right pillarbox margins
		# outside Rect2(656, 0, 608, 1080) so screen captures stay 100% clean.
		for i in format_buttons.size():
			format_buttons[i].size = Vector2(126,48)
			format_buttons[i].position = Vector2(64+i*134,154)
		pov_btn.size = Vector2(276,48)
		pov_btn.position = Vector2(64,224)
		guide_btn.size = Vector2(276,48)
		guide_btn.position = Vector2(64,284 if pov_btn.visible else 224)
		star_btn.size = Vector2(276,48)
		star_btn.position = Vector2(64,344 if pov_btn.visible else 284)
		skip.position = Vector2(1320,48)
		pause_btn.size = Vector2(154,48)
		pause_btn.position = Vector2(1320,128)
		again.size = Vector2(126,48)
		again.position = Vector2(1486,128)
		loop_btn.size = Vector2(146,48)
		loop_btn.position = Vector2(1320,188)
		if prev_touch.visible:
			prev_touch.size = Vector2(134,48)
			next_touch.size = Vector2(134,48)
			prev_touch.position = Vector2(1320,248)
			next_touch.position = Vector2(1466,248)
		tiktok_btn.size = Vector2(292,52)
		tiktok_btn.position = Vector2(1320,414)
		insta_btn.size = Vector2(292,52)
		insta_btn.position = Vector2(1320,476)
		save_btn.size = Vector2(292,48)
		save_btn.position = Vector2(1320,538)
	else:
		skip.position = Vector2(1864-skip.size.x,48)
		for i in format_buttons.size():
			format_buttons[i].size = Vector2(118,48)
			format_buttons[i].position = Vector2(400+i*126,56)
		pause_btn.size = Vector2(150,48)
		pause_btn.position = Vector2(790,56)
		again.size = Vector2(112,48)
		again.position = Vector2(948,56)
		loop_btn.size = Vector2(128,48)
		loop_btn.position = Vector2(1068,56)
		star_btn.size = Vector2(168,48)
		star_btn.position = Vector2(1204,56)
		tiktok_btn.size = Vector2(196,44)
		tiktok_btn.position = Vector2(400,116)
		insta_btn.size = Vector2(214,44)
		insta_btn.position = Vector2(606,116)
		save_btn.size = Vector2(168,44)
		save_btn.position = Vector2(830,116)
		if prev_touch.visible:
			prev_touch.size = Vector2(122,44)
			next_touch.size = Vector2(122,44)
			prev_touch.position = Vector2(1018,116)
			next_touch.position = Vector2(1148,116)

func label(at: Vector2,value: String,px: int,color := Color.WHITE,width := -1.) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(ThemeDB.fallback_font,at,value,align,width,px,color)

func _clip_segment(a: Vector2,b: Vector2,bounds: Rect2) -> Array:
	if bounds.has_point(a) and bounds.has_point(b): return [a,b]
	var p0 := a
	var p1 := b
	var d := p1-p0
	var t0 := 0.
	var t1 := 1.
	for edge in [
		[-d.x,p0.x-bounds.position.x],
		[d.x,bounds.end.x-p0.x],
		[-d.y,p0.y-bounds.position.y],
		[d.y,bounds.end.y-p0.y]
	]:
		var p: float = edge[0]
		var q: float = edge[1]
		if is_zero_approx(p):
			if q<0.: return []
		else:
			var r := q/p
			if p<0.:
				if r>t1: return []
				t0 = maxf(t0,r)
			else:
				if r<t0: return []
				t1 = minf(t1,r)
	return [p0+d*t0,p0+d*t1]

func _draw() -> void:
	if not replay or not replay.playing: return
	if replay.format==Replay.Format.WIDE:
		_draw_wide()
	else:
		_draw_vertical()

func _draw_wide() -> void:
	draw_rect(Rect2(56,48,318,64),PANEL)
	draw_rect(Rect2(56,48,5,64),GOLD)
	var icon := Vector2(98,80)
	draw_arc(icon,14.,-1.48,3.27,36,GOLD,3.,true)
	draw_colored_polygon(PackedVector2Array([Vector2(91,66),Vector2(101,59),Vector2(101,73)]),GOLD)
	label(Vector2(130,89),"REPLAY",25)
	draw_line(Vector2(253,64),Vector2(253,96),Color("476077"),2.)
	var rate := "1×" if replay.speed==1. else "¼×"
	var status_tag := "PAUSED" if replay.paused else ("HIT" if replay.tick==replay.last_tick else rate)
	label(Vector2(256,89),status_tag,22 if replay.paused else 25,GOLD,114)
	if post_bout and touch_total>0:
		draw_rect(Rect2(56,122,320,42),PANEL)
		label(Vector2(74,150),"TOUCH  %02d / %02d"%[touch_index+1,touch_total],19,MINT)
	if not export_status.is_empty():
		draw_rect(Rect2(56,174,820,40),PANEL)
		label(Vector2(74,201),export_status,18,GOLD if export_busy else MINT)
	for side in 2: draw_tip(side,camera,Rect2(0,0,1920,1080),true)
	draw_result_wide()

func _draw_vertical() -> void:
	if replay.format==Replay.Format.VERTICAL_SPLIT:
		draw_rect(Rect2(FRAME_9_16.position.x,538,FRAME_9_16.size.x,4),PILLAR)
		_draw_mask_rim(Rect2(FRAME_9_16.position.x,0,608,538),seat)
		_draw_mask_rim(Rect2(FRAME_9_16.position.x,542,608,538),1-seat)
		draw_rect(Rect2(676,492,148,34),PANEL)
		draw_rect(Rect2(676,492,4,34),COLORS[seat])
		label(Vector2(692,516),"YOU  ·  POV",16,Color.WHITE)
		draw_rect(Rect2(676,554,186,34),PANEL)
		draw_rect(Rect2(676,554,4,34),COLORS[1-seat])
		label(Vector2(692,578),"OPPONENT  ·  POV",16,MUTED)
	elif replay.in_first_person():
		_draw_mask_rim(FRAME_9_16,replay.pov_side)
		for side in 2:
			if replay.landed(side):
				draw_tip(side,camera,FRAME_9_16,false)
	else:
		for side in 2:
			draw_tip(side,camera,FRAME_9_16,true)

	# Matte studio pillarboxes mask everything outside the 608x1080 9:16 stage.
	draw_rect(Rect2(0,0,FRAME_9_16.position.x,1080),PILLAR)
	draw_rect(Rect2(FRAME_9_16.end.x,0,1920-FRAME_9_16.end.x,1080),PILLAR)
	draw_line(Vector2(FRAME_9_16.position.x-1,0),Vector2(FRAME_9_16.position.x-1,1080),Color("1e334a"),1.)
	draw_line(Vector2(FRAME_9_16.end.x+1,0),Vector2(FRAME_9_16.end.x+1,1080),Color("1e334a"),1.)

	# Top-left safe badge inside 9:16 (clears top 8.9% status bar).
	draw_rect(SAFE_BADGE,PANEL)
	draw_rect(Rect2(SAFE_BADGE.position.x,SAFE_BADGE.position.y,4,SAFE_BADGE.size.y),GOLD)
	var mode_tag := "DUAL POV"
	if replay.format==Replay.Format.VERTICAL_CUT:
		mode_tag = "MASK POV" if replay.in_first_person() else "SLOW-MO"
	label(Vector2(SAFE_BADGE.position.x+16,SAFE_BADGE.position.y+34),mode_tag,20,Color.WHITE)
	draw_line(Vector2(SAFE_BADGE.position.x+168,SAFE_BADGE.position.y+12),Vector2(SAFE_BADGE.position.x+168,SAFE_BADGE.end.y-12),Color("476077"),2.)
	var rate := "1×" if replay.speed==1. else "¼×"
	var hit_now := replay.tick==replay.last_tick and not replay.in_first_person()
	label(Vector2(SAFE_BADGE.position.x+172,SAFE_BADGE.position.y+34),"HIT" if hit_now else rate,21,GOLD,92)

	draw_result_vertical()
	if show_safe_guides:
		_draw_safe_guides()

	# Outside-frame director readouts in the left/right pillarbox margins.
	label(Vector2(64,82),"9:16  SOCIAL  DIRECTOR",22,GOLD)
	label(Vector2(64,114),"Clean 608 × 1080 center frame  ·  No ffmpeg needed",17,MUTED)
	if replay.format==Replay.Format.VERTICAL_CUT:
		label(Vector2(64,422),"SEQUENCE",16,GOLD)
		label(Vector2(64,450),"1.  1st-person Mask POV at 1× live speed",18,MINT if replay.cut_stage==0 else MUTED)
		label(Vector2(64,478),"2.  Hard cut → 28° 3/4 close-up at ¼× slow-mo",18,MINT if replay.cut_stage==1 else MUTED)
	if post_bout and touch_total>0:
		label(Vector2(1320,326),"TOUCH  %02d  OF  %02d"%[touch_index+1,touch_total],19,MINT)
		label(Vector2(1320,354),replay.summary(seat),18,GOLD if replay.starred else Color.WHITE)
	label(Vector2(1320,394),"DIRECT  9:16  EXPORT  +  AUDIO",16,GOLD)
	if not export_status.is_empty():
		draw_multiline_string(ThemeDB.fallback_font,Vector2(1320,618),export_status,HORIZONTAL_ALIGNMENT_LEFT,520.,18,2,GOLD if export_busy else MINT)
	else:
		label(Vector2(1320,616),"Renders 60 fps 9:16 clip & opens upload page",16,MUTED)

func _draw_mask_rim(bounds: Rect2,who: int) -> void:
	# Subtle mask interior darkening at top/corners of the 9:16 POV pane.
	for i in 12:
		var alpha := 0.52-i*0.04
		draw_rect(Rect2(bounds.position.x,bounds.position.y+i*3,bounds.size.x,3),Color(0.015,0.025,0.04,alpha))
		draw_rect(Rect2(bounds.position.x,bounds.end.y-(i+1)*2,bounds.size.x,2),Color(0.015,0.025,0.04,alpha*0.55))
	if replay.landed(who):
		var lamp: Color = COLORS[who]
		for band in 5:
			draw_rect(Rect2(bounds.position.x+16,bounds.position.y+6+band*6,bounds.size.x-32,6),Color(lamp,0.16-band*0.028))

func _draw_safe_guides() -> void:
	var right_zone := Rect2(FRAME_9_16.end.x-79,0,79,1080)
	var bottom_zone := Rect2(FRAME_9_16.position.x,842,FRAME_9_16.size.x,238)
	draw_rect(right_zone,Color(1.,.35,.35,.14))
	draw_rect(bottom_zone,Color(1.,.35,.35,.14))
	draw_line(Vector2(right_zone.position.x,0),Vector2(right_zone.position.x,842),Color(1.,.55,.55,.65),1.5)
	draw_line(Vector2(FRAME_9_16.position.x,842),Vector2(FRAME_9_16.end.x,842),Color(1.,.55,.55,.65),1.5)
	label(Vector2(FRAME_9_16.position.x+18,872),"TikTok / Reels caption zone (bottom 22%)",17,Color(1.,.75,.75,.9))
	label(Vector2(right_zone.position.x+16,412),"UI",15,Color(1.,.75,.75,.9))
	label(Vector2(right_zone.position.x+12,434),"13%",15,Color(1.,.75,.75,.9))

func draw_tip(side: int,cam: Camera3D,bounds: Rect2,with_trail: bool) -> void:
	var hit := replay.touches[side]
	var is_landed := replay.landed(side)
	var end_tick := hit.tick if is_landed else replay.tick
	var world_pt := hit.point if is_landed else replay.blade_at(side,end_tick)[-1]
	if cam.is_position_behind(world_pt): return
	var color: Color = COLORS[side]
	var p := cam.unproject_position(world_pt)
	if with_trail:
		var previous := p
		for age in range(2,mini(TRAIL_TICKS,end_tick-replay.first_tick)+1,2):
			var sample_pt := replay.blade_at(side,end_tick-age)[-1]
			if cam.is_position_behind(sample_pt): break
			var point := cam.unproject_position(sample_pt)
			var strength := 1.-float(age)/TRAIL_TICKS
			if previous.distance_squared_to(point)>.16:
				var seg := _clip_segment(previous,point,bounds)
				if seg.size()==2:
					draw_line(seg[0],seg[1],Color(Color("05111f"),strength*.65),3.+strength*4.,true)
					if side==seat or age%16<10:
						draw_line(seg[0],seg[1],Color(color,strength*.98),1.+strength*3.5,true)
				previous = point
	if not bounds.has_point(p): return
	draw_circle(p,9.,Color("061120"),true,-1.,true)
	if side==seat: draw_circle(p,6.5,color,true,-1.,true)
	else: draw_colored_polygon(PackedVector2Array([p+Vector2.UP*8,p+Vector2.RIGHT*8,p+Vector2.DOWN*8,p+Vector2.LEFT*8]),color)
	if is_landed:
		draw_arc(p,17.,0.,TAU,56,Color("081220"),6.,true)
		draw_arc(p,17.,0.,TAU,56,color,3.,true)
		var pulse_t := replay.pov_hold if replay.in_first_person() else replay.hold
		var pulse := minf(1.,pulse_t*2.8)
		draw_arc(p,23.+pulse*22.,0.,TAU,60,Color(color,1.-pulse),3.,true)

func _decision_lines() -> Array:
	var me_hit := replay.touches[seat]
	var opp_hit := replay.touches[1-seat]
	var result := "You score" if me_hit else "Opponent scores"
	if me_hit and opp_hit:
		result = "Double touch" if replay.awarded else "Double · No point"
	var regions := PackedStringArray()
	if replay.landed(1-seat):
		regions.append("Your "+opp_hit.region.to_lower())
	if replay.landed(seat):
		regions.append("Their "+me_hit.region.to_lower())
	return [result,"  ·  ".join(regions)]

func draw_result_wide() -> void:
	draw_rect(BAR,PANEL)
	var order := [seat,1-seat]
	for col in 2:
		var side: int = order[col]
		var x := BAR.position.x+float(col)*BAR.size.x
		var sign_x := 1. if col==0 else -1.
		draw_rect(Rect2(x-(6 if col else 0),BAR.position.y,6,BAR.size.y),COLORS[side])
		label(Vector2(x+sign_x*57.-32.,995),"%02d"%score[side],39,Color.WHITE,64)
		label(Vector2(x+sign_x*162.-72.,989),"YOU" if col==0 else "OPPONENT",20,MUTED,144)
		draw_line(Vector2(x+sign_x*242.,956),Vector2(x+sign_x*242.,1004),Color("354b63"),2.)
	var lines := _decision_lines()
	var result: String = lines[0]
	var caption: String = lines[1]
	label(Vector2(776,978 if caption else 990),result,27,Color.WHITE,368)
	if caption:
		var width := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		label(Vector2(776,1007),caption,mini(20,floori(20.*360./width)),MUTED,368)
	draw_rect(Rect2(BAR.position.x,BAR.end.y,BAR.size.x,4),Color("30455a"))
	draw_rect(Rect2(BAR.position.x,BAR.end.y,BAR.size.x*replay.progress,4),GOLD)

func draw_result_vertical() -> void:
	# Tucked inside [676..1176] x [750..828] to stay clear of right 13% and bottom 22%.
	draw_rect(SAFE_BAR,PANEL)
	var order := [seat,1-seat]
	for col in 2:
		var side: int = order[col]
		var x := SAFE_BAR.position.x+float(col)*SAFE_BAR.size.x
		var sign_x := 1. if col==0 else -1.
		draw_rect(Rect2(x-(5 if col else 0),SAFE_BAR.position.y,5,SAFE_BAR.size.y),COLORS[side])
		label(Vector2(x+sign_x*42.-26.,SAFE_BAR.position.y+41),"%02d"%score[side],30,Color.WHITE,52)
		label(Vector2(x+sign_x*42.-34.,SAFE_BAR.position.y+63),"YOU" if col==0 else "OPP",13,MUTED,68)
		draw_line(Vector2(x+sign_x*84.,SAFE_BAR.position.y+14),Vector2(x+sign_x*84.,SAFE_BAR.end.y-14),Color("354b63"),1.5)
	var lines := _decision_lines()
	var result: String = lines[0]
	var caption: String = lines[1]
	var center_x := SAFE_BAR.position.x+92.
	var center_w := SAFE_BAR.size.x-184.
	label(Vector2(center_x,SAFE_BAR.position.y+(33 if caption else 45)),result,22,Color.WHITE,center_w)
	if caption:
		var width := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		label(Vector2(center_x,SAFE_BAR.position.y+58),caption,mini(16,floori(16.*(center_w-12.)/maxf(1.,width))),MUTED,center_w)
	draw_rect(Rect2(SAFE_BAR.position.x,SAFE_BAR.end.y,SAFE_BAR.size.x,4),Color("30455a"))
	draw_rect(Rect2(SAFE_BAR.position.x,SAFE_BAR.end.y,SAFE_BAR.size.x*replay.progress,4),GOLD)