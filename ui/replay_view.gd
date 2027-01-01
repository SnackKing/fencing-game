extends Control
## Referee camera graphics and unified Export Studio (16:9 & 9:16).
const Replay = preload("res://replay/touch_replay.gd")
const QRCode = preload("res://replay/qr_code.gd")
const HUD = preload("res://ui/overlay.gd")
const WORDMARK := preload("res://assets/double-touch.svg")

signal format_changed(new_format: int)
signal touch_stepped(delta: int)
signal restart_requested
signal export_requested(target: int)
signal studio_requested
signal scrubbed
signal qr_ip_cycled

const PANEL := Color("071424e6")
const SCORE_BG := Color("071424d4")
const PILLAR := Color("040a12")
const SIDEBAR := Color("050d18")
const MUTED := Color("9fb5cc")
const GOLD := Color("ffce74")
const MINT := Color("56efbc")
const COLORS := [HUD.RED,HUD.GREEN]

const FRAME_16_9 := Rect2(0,0,1920,1080)
const FRAME_9_16 := Rect2(656,0,608,1080)
const PREVIEW_9_16 := Rect2(708,92,504,896)
const PREVIEW_16_9 := Rect2(384,216,1152,648)
const QR_CARD := Rect2(680,148,560,760)
const LEFT_PANEL_W := 348.
const RIGHT_PANEL_X := 1572.
const SAFE_BADGE := Rect2(674,88,224,44)
const SAFE_BAR := Rect2(674,1010,572,56)
const TRAIL_TICKS := 60

enum TransportIcon { PLAY_PAUSE, PREV, NEXT, LOOP }
enum BrandIcon { DOWNLOAD, TIKTOK, INSTAGRAM, YOUTUBE, PHONE_QR }

const SHARE_LABELS := {
	0: "Save Video",
	1: "Upload to TikTok",
	2: "Upload to Instagram",
	3: "Upload to YouTube",
	4: "Send to Phone  (QR)"
}

var skip := Button.new()
var studio_btn: Button
var play_btn: Button
var prev_touch: Button
var next_touch: Button
var loop_btn: Button
var format_buttons: Array[Button] = []
var pov_btn: Button
var guide_btn: Button
var phone_btn: Button
var tiktok_btn: Button
var insta_btn: Button
var youtube_btn: Button
var save_btn: Button
var scrubber := Control.new()
var scrubbing := false
var scrub_hover := false

var qr_visible := false
var qr_url := ""
var qr_active_ip := ""
var qr_ips := PackedStringArray()
var qr_backdrop := Control.new()
var qr_image_rect := TextureRect.new()
var qr_ip_btn: Button
var qr_close_btn: Button

var export_status := ""
var export_busy := false
var export_progress := 0.0
var active_export_target := -1
var offscreen_exporting := false

var split_holder := Control.new()
var sub_top := SubViewport.new()
var sub_bottom := SubViewport.new()
var cam_top := Camera3D.new()
var cam_bottom := Camera3D.new()
var tex_top := TextureRect.new()
var tex_bottom := TextureRect.new()

# Dedicated offscreen export SubViewport so exporting never hides or hijacks the Studio UI.
var export_vp := SubViewport.new()
var export_cam := Camera3D.new()
var export_split_top := TextureRect.new()
var export_split_bot := TextureRect.new()
var export_canvas := Control.new()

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

func _make_button(text_value: String,min_size: Vector2,action: Callable,left_pad := 10.) -> Button:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",19)
	_style_button(b,false,left_pad)
	b.pressed.connect(action)
	add_child(b)
	return b

func _make_icon_button(icon_kind: int,action: Callable) -> Button:
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(40,38)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_icon_button(b,false)
	b.pressed.connect(action)
	b.draw.connect(_draw_transport_icon.bind(b,icon_kind))
	add_child(b)
	return b

func _place_button(b: Button,rect: Rect2) -> void:
	b.custom_minimum_size = rect.size
	b.size = rect.size
	b.position = rect.position

func _style_button(b: Button,selected: bool,left_pad := -1.) -> void:
	var pad_l := left_pad if left_pad>=0. else float(b.get_meta("left_pad",10.))
	b.set_meta("left_pad",pad_l)
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		if state=="disabled" and not selected:
			box.bg_color = Color("07122088")
			box.border_color = Color("223345")
		elif selected and state in ["normal","disabled"]:
			box.bg_color = Color("183858")
			box.border_color = MINT
		else:
			box.bg_color = Color("0a1a2ef0") if state=="normal" else Color("1f3c5c")
			box.border_color = Color("3e5772") if state=="normal" else Color.WHITE
		box.set_border_width_all(2 if selected else 1)
		box.set_content_margin_all(10.)
		box.content_margin_left = pad_l
		box.set_corner_radius_all(7)
		b.add_theme_stylebox_override(state,box)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if pad_l>20. else HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("font_color",MINT if selected else Color.WHITE)
	b.add_theme_color_override("font_disabled_color",MINT if selected else Color("546a80"))

func _style_icon_button(b: Button,active_tint: bool) -> void:
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1,1,1,0.10) if state in ["hover","pressed"] else Color(0,0,0,0)
		box.set_corner_radius_all(6)
		b.add_theme_stylebox_override(state,box)
	b.set_meta("active_tint",active_tint)
	b.queue_redraw()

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

	export_vp.size = Vector2i(720,1280)
	export_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	export_cam.near = 0.023
	export_vp.add_child(export_cam)
	for r in [export_split_top,export_split_bot]:
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.hide()
		export_vp.add_child(r)
	export_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	export_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	export_canvas.draw.connect(_draw_offscreen_export_overlay)
	export_vp.add_child(export_canvas)
	add_child(export_vp)

	skip.custom_minimum_size = Vector2(276,50)
	skip.focus_mode = Control.FOCUS_NONE
	skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip.add_theme_font_size_override("font_size",19)
	_style_button(skip,false)
	add_child(skip)

	var names := ["16:9","9:16 Cut","9:16 Split"]
	for i in names.size():
		var fb := _make_button(names[i],Vector2(86,46),_select_format.bind(i),6.)
		fb.add_theme_font_size_override("font_size",17)
		format_buttons.append(fb)

	studio_btn = _make_button("Open Studio    R",Vector2(252,64),func(): studio_requested.emit())
	studio_btn.add_theme_font_size_override("font_size",22)
	_style_button(studio_btn,true)

	pov_btn = _make_button("Act 1 POV: You",Vector2(276,46),_toggle_pov)
	guide_btn = _make_button("Safe guides: Off",Vector2(276,46),_toggle_guides)

	phone_btn = _make_button(SHARE_LABELS[4],Vector2(276,54),func(): export_requested.emit(4),48.)
	tiktok_btn = _make_button(SHARE_LABELS[1],Vector2(276,50),func(): export_requested.emit(1),48.)
	insta_btn = _make_button(SHARE_LABELS[2],Vector2(276,50),func(): export_requested.emit(2),48.)
	youtube_btn = _make_button(SHARE_LABELS[3],Vector2(276,50),func(): export_requested.emit(3),48.)
	save_btn = _make_button(SHARE_LABELS[0],Vector2(276,48),func(): export_requested.emit(0),48.)
	phone_btn.draw.connect(_draw_brand_icon.bind(phone_btn,BrandIcon.PHONE_QR,4))
	tiktok_btn.draw.connect(_draw_brand_icon.bind(tiktok_btn,BrandIcon.TIKTOK,1))
	insta_btn.draw.connect(_draw_brand_icon.bind(insta_btn,BrandIcon.INSTAGRAM,2))
	youtube_btn.draw.connect(_draw_brand_icon.bind(youtube_btn,BrandIcon.YOUTUBE,3))
	save_btn.draw.connect(_draw_brand_icon.bind(save_btn,BrandIcon.DOWNLOAD,0))

	play_btn = _make_icon_button(TransportIcon.PLAY_PAUSE,_toggle_pause)
	prev_touch = _make_icon_button(TransportIcon.PREV,func(): touch_stepped.emit(-1))
	next_touch = _make_icon_button(TransportIcon.NEXT,func(): touch_stepped.emit(1))
	loop_btn = _make_icon_button(TransportIcon.LOOP,_toggle_loop)

	scrubber.mouse_filter = Control.MOUSE_FILTER_STOP
	scrubber.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	scrubber.mouse_entered.connect(func(): scrub_hover = true; queue_redraw())
	scrubber.mouse_exited.connect(func(): scrub_hover = false; queue_redraw())
	scrubber.gui_input.connect(_on_scrubber_input)
	add_child(scrubber)

	# In-Studio QR Code overlay card (above video stage, between Left & Right sidebars).
	qr_backdrop.position = Vector2(LEFT_PANEL_W,0.)
	qr_backdrop.size = Vector2(RIGHT_PANEL_X-LEFT_PANEL_W,1080.)
	qr_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	qr_backdrop.draw.connect(_draw_qr_modal)
	qr_backdrop.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
			if not QR_CARD.has_point(ev.position+qr_backdrop.position):
				hide_qr_modal())
	add_child(qr_backdrop)

	qr_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	qr_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qr_image_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr_image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qr_backdrop.add_child(qr_image_rect)

	qr_ip_btn = Button.new()
	qr_ip_btn.focus_mode = Control.FOCUS_NONE
	qr_ip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	qr_ip_btn.add_theme_font_size_override("font_size",16)
	_style_button(qr_ip_btn,false)
	qr_ip_btn.pressed.connect(func(): qr_ip_cycled.emit())
	qr_backdrop.add_child(qr_ip_btn)

	qr_close_btn = Button.new()
	qr_close_btn.text = "Done    Esc"
	qr_close_btn.focus_mode = Control.FOCUS_NONE
	qr_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	qr_close_btn.add_theme_font_size_override("font_size",18)
	_style_button(qr_close_btn,true)
	qr_close_btn.pressed.connect(hide_qr_modal)
	qr_backdrop.add_child(qr_close_btn)
	qr_backdrop.hide()
	hide()

func show_qr_modal(url: String,ips: PackedStringArray,current_ip: String) -> void:
	qr_url = url
	qr_ips = ips
	qr_active_ip = current_ip
	qr_image_rect.texture = QRCode.generate_texture(url,8)
	qr_visible = true
	qr_backdrop.show()
	var local_card := QR_CARD.position-qr_backdrop.position
	qr_image_rect.position = local_card+Vector2(140.,118.)
	qr_image_rect.size = Vector2(280.,280.)
	if ips.size()>1:
		qr_ip_btn.visible = true
		qr_ip_btn.text = "Wi-Fi IP: "+current_ip+"   ↻"
		_place_button(qr_ip_btn,Rect2(local_card.x+42.,local_card.y+682.,282.,46.))
		_place_button(qr_close_btn,Rect2(local_card.x+338.,local_card.y+682.,180.,46.))
	else:
		qr_ip_btn.visible = false
		_place_button(qr_close_btn,Rect2(local_card.x+170.,local_card.y+682.,220.,46.))
	qr_backdrop.queue_redraw()
	queue_redraw()

func hide_qr_modal() -> void:
	if not qr_visible and not qr_backdrop.visible: return
	qr_visible = false
	qr_backdrop.hide()
	queue_redraw()

func _draw_qr_modal() -> void:
	if not qr_visible: return
	qr_backdrop.draw_rect(Rect2(Vector2.ZERO,qr_backdrop.size),Color(0.01,0.03,0.06,0.82))
	var card := Rect2(QR_CARD.position-qr_backdrop.position,QR_CARD.size)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("071526fa")
	box.border_color = MINT
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	qr_backdrop.draw_style_box(box,card)

	label_on(qr_backdrop,Vector2(card.position.x,card.position.y+44.),"SCAN  WITH  PHONE  CAMERA",22,GOLD,card.size.x)
	label_on(qr_backdrop,Vector2(card.position.x,card.position.y+74.),"Choose TikTok, Instagram, YouTube, or Messages on your phone",15,MUTED,card.size.x)

	# Crisp white framing card behind the QR modules.
	var pad := StyleBoxFlat.new()
	pad.bg_color = Color.WHITE
	pad.set_corner_radius_all(10)
	qr_backdrop.draw_style_box(pad,Rect2(card.position.x+130.,card.position.y+108.,300.,300.))

	var steps := [
		"1.   Connect your phone to the same Wi-Fi as this computer",
		"2.   Open your phone's Camera app and point it at the QR code",
		"3.   Tap Save Video + Copy Caption, then open any social app"
	]
	for i in steps.size():
		label_on(qr_backdrop,Vector2(card.position.x+44.,card.position.y+448.+float(i)*30.),steps[i],15,Color.WHITE)

	var url_rect := Rect2(card.position.x+42.,card.position.y+554.,card.size.x-84.,42.)
	qr_backdrop.draw_rect(url_rect,Color("040c17"))
	var offline_loopback := qr_active_ip=="127.0.0.1"
	var url_color := Color("ffb89c") if offline_loopback else MINT
	var url_note := "No Wi-Fi LAN address found (127.0.0.1)" if offline_loopback else qr_url
	label_on(qr_backdrop,Vector2(url_rect.position.x,url_rect.position.y+27.),url_note,15,url_color,url_rect.size.x)
	label_on(qr_backdrop,Vector2(card.position.x,card.position.y+632.),"Link stays active while you remain in Export Studio",14,MUTED,card.size.x)

func active_stage_rect() -> Rect2:
	if not post_bout:
		return FRAME_16_9
	var wide := replay!=null and replay.format==Replay.Format.WIDE
	return PREVIEW_16_9 if wide else PREVIEW_9_16

func stage_height_ratio() -> float:
	return active_stage_rect().size.y/1080.0

func _sync_split_rects() -> void:
	var st := active_stage_rect()
	var half_h := floorf((st.size.y-3.)*.5)
	tex_top.position = st.position
	tex_top.size = Vector2(st.size.x,half_h)
	tex_bottom.position = Vector2(st.position.x,st.end.y-half_h)
	tex_bottom.size = Vector2(st.size.x,half_h)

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
		_sync_split_rects()
		tex_top.texture = sub_top.get_texture()
		tex_bottom.texture = sub_bottom.get_texture()
		cam_top.cull_mask = 0xfffff & ~2
		cam_bottom.cull_mask = 0xfffff & ~4
	else:
		tex_top.texture = null
		tex_bottom.texture = null
		sub_top.world_3d = null
		sub_bottom.world_3d = null

func begin_offscreen_export(world_3d: World3D,msaa: int,out_size: Vector2i,target_id: int) -> void:
	hide_qr_modal()
	offscreen_exporting = true
	active_export_target = target_id
	export_progress = 0.0
	export_vp.size = out_size
	export_vp.world_3d = world_3d
	export_vp.msaa_3d = msaa as Viewport.MSAA
	export_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if replay and replay.format==Replay.Format.VERTICAL_SPLIT:
		attach_world(world_3d,msaa)
		set_split_active(true)
		var half_h := floorf((float(out_size.y)-4.)*.5)
		export_split_top.texture = sub_top.get_texture()
		export_split_top.position = Vector2.ZERO
		export_split_top.size = Vector2(out_size.x,half_h)
		export_split_bot.texture = sub_bottom.get_texture()
		export_split_bot.position = Vector2(0.,float(out_size.y)-half_h)
		export_split_bot.size = Vector2(out_size.x,half_h)
		export_split_top.show()
		export_split_bot.show()
	else:
		export_split_top.hide()
		export_split_bot.hide()
		export_split_top.texture = null
		export_split_bot.texture = null
	_layout_controls()
	queue_redraw()

func update_offscreen_export(reduced: bool) -> void:
	if not offscreen_exporting or not replay: return
	replay.place_camera(export_cam,reduced,1.0)
	export_canvas.queue_redraw()
	_refresh_share_button_labels()

func _refresh_share_button_labels() -> void:
	var pct := roundi(clampf(export_progress,0.,1.)*100.)
	for pair in [[0,save_btn],[1,tiktok_btn],[2,insta_btn],[3,youtube_btn],[4,phone_btn]]:
		var tid: int = pair[0]
		var btn: Button = pair[1]
		if not btn: continue
		if export_busy and active_export_target==tid:
			btn.text = ("Encoding MP4…" if pct>=92 else "Rendering…  %d%%"%pct)
		else:
			btn.text = SHARE_LABELS[tid]
		btn.queue_redraw()

func end_offscreen_export() -> void:
	offscreen_exporting = false
	export_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	export_split_top.hide()
	export_split_bot.hide()
	export_split_top.texture = null
	export_split_bot.texture = null
	export_vp.world_3d = null
	_layout_controls()
	queue_redraw()

func _exit_tree() -> void:
	end_offscreen_export()
	set_split_active(false)

func update_split_cameras() -> void:
	if not replay or replay.format!=Replay.Format.VERTICAL_SPLIT: return
	_sync_split_rects()
	replay.place_pov_camera(cam_top,seat,true)
	replay.place_pov_camera(cam_bottom,1-seat,true)
	cam_top.fov = 72.
	cam_bottom.fov = 72.

func _on_scrubber_input(e: InputEvent) -> void:
	if not replay or export_busy or qr_visible: return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			scrubbing = true
			_apply_scrub(e.position.x)
		else:
			scrubbing = false
			queue_redraw()
	elif e is InputEventMouseMotion and scrubbing:
		_apply_scrub(e.position.x)

func _apply_scrub(local_x: float) -> void:
	if not replay or scrubber.size.x<=1.: return
	replay.paused = true
	replay.seek_normalized(clampf(local_x/scrubber.size.x,0.,1.))
	_layout_controls()
	scrubbed.emit()
	queue_redraw()

func _select_format(new_format: int) -> void:
	if not replay: return
	hide_qr_modal()
	format_changed.emit(new_format)

func _toggle_loop() -> void:
	if not replay: return
	replay.loop_playback = not replay.loop_playback
	_layout_controls()
	queue_redraw()

func _toggle_pov() -> void:
	if not replay: return
	replay.pov_side = 1-replay.pov_side
	_layout_controls()
	scrubbed.emit()
	queue_redraw()

func _toggle_guides() -> void:
	show_safe_guides = not show_safe_guides
	_layout_controls()
	queue_redraw()

func _toggle_pause() -> void:
	if not replay: return
	if replay.paused and replay.progress>=0.995:
		replay.paused = false
		restart_requested.emit()
		return
	replay.paused = not replay.paused
	_layout_controls()
	queue_redraw()

func set_export_busy(busy: bool,target_id := -1) -> void:
	export_busy = busy
	active_export_target = target_id if busy else -1
	if not busy: export_progress = 0.0
	for b in [skip,studio_btn,play_btn,prev_touch,next_touch,loop_btn,pov_btn,guide_btn,phone_btn,tiktok_btn,insta_btn,youtube_btn,save_btn]+format_buttons:
		if b: b.disabled = busy
	_refresh_share_button_labels()
	if replay:
		_layout_controls()
	queue_redraw()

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
	if not browsing:
		hide_qr_modal()
	if not export_busy:
		export_status = ""
		active_export_target = -1
		_refresh_share_button_labels()
	_layout_controls()
	show()

func _layout_controls() -> void:
	if not replay: return
	var vertical := replay.format!=Replay.Format.WIDE
	set_split_active(replay.format==Replay.Format.VERTICAL_SPLIT)

	if not post_bout:
		hide_qr_modal()
		scrubber.visible = false
		skip.text = "Skip replay    "+skip_key
		_style_button(skip,false)
		var skip_w := maxf(248.,skip.get_combined_minimum_size().x)
		_place_button(skip,Rect2(1864.-skip_w,48.,skip_w,60.))
		studio_btn.visible = true
		_style_button(studio_btn,true)
		_place_button(studio_btn,Rect2(skip.position.x-264.,48.,250.,60.))
		skip.visible = true
		for b in [play_btn,prev_touch,next_touch,loop_btn,pov_btn,guide_btn,phone_btn,tiktok_btn,insta_btn,youtube_btn,save_btn]+format_buttons:
			if b: b.visible = false
		return

	studio_btn.visible = false
	skip.visible = true
	for i in format_buttons.size():
		var fb := format_buttons[i]
		fb.visible = true
		_style_button(fb,replay.format==i,6.)
		_place_button(fb,Rect2(36.+float(i)*95.,138.,86.,46.))

	pov_btn.visible = replay.format==Replay.Format.VERTICAL_CUT
	var pov_you := replay.pov_side==seat
	pov_btn.text = "Act 1 POV: "+("You" if pov_you else "Opponent")
	_style_button(pov_btn,false)
	_place_button(pov_btn,Rect2(36.,202.,276.,46.))

	guide_btn.visible = vertical
	guide_btn.text = "Safe guides: "+("On" if show_safe_guides else "Off")
	_style_button(guide_btn,show_safe_guides)
	_place_button(guide_btn,Rect2(36.,258. if pov_btn.visible else 202.,276.,46.))

	var base_label := "Back to results"
	if return_origin=="Bout": base_label = "Resume bout"
	elif return_origin=="Pause": base_label = "Back to pause"
	elif return_origin=="Touches": base_label = "Back to list"
	skip.text = base_label+"    Esc"
	_style_button(skip,false)
	_place_button(skip,Rect2(1608.,48.,276.,50.))

	var has_phone_qr := not OS.has_feature("web")
	phone_btn.visible = has_phone_qr
	tiktok_btn.visible = true
	insta_btn.visible = true
	youtube_btn.visible = true
	save_btn.visible = true
	_style_button(phone_btn,(export_busy and active_export_target==4) or qr_visible,48.)
	_style_button(tiktok_btn,export_busy and active_export_target==1,48.)
	_style_button(insta_btn,export_busy and active_export_target==2,48.)
	_style_button(youtube_btn,export_busy and active_export_target==3,48.)
	_style_button(save_btn,export_busy and active_export_target==0,48.)

	if has_phone_qr:
		_place_button(phone_btn,Rect2(1608.,152.,276.,54.))
		_place_button(tiktok_btn,Rect2(1608.,250.,276.,50.))
		_place_button(insta_btn,Rect2(1608.,308.,276.,50.))
		_place_button(youtube_btn,Rect2(1608.,366.,276.,50.))
		_place_button(save_btn,Rect2(1608.,446.,276.,48.))
	else:
		_place_button(tiktok_btn,Rect2(1608.,174.,276.,52.))
		_place_button(insta_btn,Rect2(1608.,238.,276.,52.))
		_place_button(youtube_btn,Rect2(1608.,302.,276.,52.))
		_place_button(save_btn,Rect2(1608.,384.,276.,48.))

	var st := active_stage_rect()
	scrubber.visible = true
	scrubber.position = Vector2(st.position.x,st.end.y+8.)
	scrubber.size = Vector2(st.size.x,22.)

	var ctrl_y := st.end.y+34.
	var cx := st.position.x
	play_btn.visible = true
	_style_icon_button(play_btn,false)
	_place_button(play_btn,Rect2(cx,ctrl_y,40.,38.))
	cx += 44.

	var multi := touch_total>1
	prev_touch.visible = multi
	next_touch.visible = multi
	prev_touch.disabled = export_busy or touch_index<=0
	next_touch.disabled = export_busy or touch_index>=touch_total-1
	if multi:
		_style_icon_button(prev_touch,false)
		_style_icon_button(next_touch,false)
		_place_button(prev_touch,Rect2(cx,ctrl_y,38.,38.))
		_place_button(next_touch,Rect2(cx+40.,ctrl_y,38.,38.))
		cx += 84.

	loop_btn.visible = true
	_style_icon_button(loop_btn,replay.loop_playback)
	_place_button(loop_btn,Rect2(cx,ctrl_y,38.,38.))

func _draw_transport_icon(b: Button,kind: int) -> void:
	var c := b.size*.5
	var col := Color("546a80") if b.disabled else (MINT if bool(b.get_meta("active_tint",false)) else Color.WHITE)
	match kind:
		TransportIcon.PLAY_PAUSE:
			if not replay or replay.paused:
				b.draw_colored_polygon(PackedVector2Array([c+Vector2(-5,-8),c+Vector2(-5,8),c+Vector2(8,0)]),col)
			else:
				b.draw_rect(Rect2(c.x-6.,c.y-8.,4.,16.),col)
				b.draw_rect(Rect2(c.x+2.,c.y-8.,4.,16.),col)
		TransportIcon.PREV:
			b.draw_rect(Rect2(c.x-7.,c.y-7.,2.4,14.),col)
			b.draw_colored_polygon(PackedVector2Array([c+Vector2(7,-7),c+Vector2(7,7),c+Vector2(-4,0)]),col)
		TransportIcon.NEXT:
			b.draw_rect(Rect2(c.x+4.6,c.y-7.,2.4,14.),col)
			b.draw_colored_polygon(PackedVector2Array([c+Vector2(-7,-7),c+Vector2(-7,7),c+Vector2(4,0)]),col)
		TransportIcon.LOOP:
			b.draw_arc(c,7.2,-2.4,2.3,24,col,2.2,true)
			var tip := c+Vector2(cos(2.3),sin(2.3))*7.2
			b.draw_colored_polygon(PackedVector2Array([tip+Vector2(-4,-2),tip+Vector2(3,-4),tip+Vector2(1,3)]),col)

func _draw_brand_icon(b: Button,brand: int,target_id: int) -> void:
	var is_active := export_busy and active_export_target==target_id
	var c := Vector2(25.,b.size.y*.5)
	if is_active:
		if export_progress>0.01:
			b.draw_rect(Rect2(3.,b.size.y-5.,(b.size.x-6.)*clampf(export_progress,0.,1.),3.),MINT)
		var spin := float(Time.get_ticks_msec())*0.009
		b.draw_arc(c,9.0,0.,TAU,24,Color(0.34,0.94,0.74,0.22),2.4,true)
		b.draw_arc(c,9.0,spin,spin+2.2,20,MINT,2.6,true)
		return
	var dim := 1.0 if not b.disabled else 0.42
	match brand:
		BrandIcon.PHONE_QR:
			var qcol := MINT if qr_visible else Color(0.55,0.94,0.82,dim)
			for corner in [Vector2(-8.,-8.),Vector2(1.,-8.),Vector2(-8.,1.)]:
				b.draw_rect(Rect2(c+corner,Vector2(7.,7.)),qcol,false,1.8)
				b.draw_rect(Rect2(c+corner+Vector2(2.2,2.2),Vector2(2.6,2.6)),qcol)
			b.draw_rect(Rect2(c+Vector2(1.5,1.5),Vector2(2.6,2.6)),qcol)
			b.draw_rect(Rect2(c+Vector2(5.2,1.5),Vector2(2.6,2.6)),qcol)
			b.draw_rect(Rect2(c+Vector2(1.5,5.2),Vector2(2.6,2.6)),qcol)
			b.draw_rect(Rect2(c+Vector2(5.2,5.2),Vector2(2.6,2.6)),qcol)
		BrandIcon.TIKTOK:
			for pass_data in [[Vector2(-1.3,-1.0),Color(0.15,0.96,0.93,dim)],[Vector2(1.3,1.0),Color(1.0,0.17,0.33,dim)],[Vector2.ZERO,Color(1,1,1,dim)]]:
				var o: Vector2 = c+pass_data[0]
				var col: Color = pass_data[1]
				b.draw_rect(Rect2(o.x+0.5,o.y-10.,2.8,14.5),col)
				b.draw_arc(o+Vector2(-3.2,4.6),4.0,0.,TAU,20,col,2.7,true)
				b.draw_arc(o+Vector2(7.0,-10.0),5.2,PI*.5,PI,12,col,2.6,true)
		BrandIcon.INSTAGRAM:
			var body_col := Color(0.96,0.33,0.52,dim)
			var lens_col := Color(1.0,0.75,0.36,dim)
			var r := 9.5
			b.draw_arc(c+Vector2(-r+4.,-r+4.),4.,PI,PI*1.5,8,body_col,2.1,true)
			b.draw_arc(c+Vector2(r-4.,-r+4.),4.,PI*1.5,TAU,8,body_col,2.1,true)
			b.draw_arc(c+Vector2(r-4.,r-4.),4.,0.,PI*.5,8,lens_col,2.1,true)
			b.draw_arc(c+Vector2(-r+4.,r-4.),4.,PI*.5,PI,8,lens_col,2.1,true)
			b.draw_line(c+Vector2(-r+4.,-r),c+Vector2(r-4.,-r),body_col,2.1,true)
			b.draw_line(c+Vector2(r,-r+4.),c+Vector2(r,r-4.),body_col,2.1,true)
			b.draw_line(c+Vector2(-r+4.,r),c+Vector2(r-4.,r),lens_col,2.1,true)
			b.draw_line(c+Vector2(-r,-r+4.),c+Vector2(-r,r-4.),body_col,2.1,true)
			b.draw_arc(c,4.5,0.,TAU,20,Color(1,1,1,dim),2.0,true)
			b.draw_circle(c+Vector2(5.0,-5.0),1.5,body_col)
		BrandIcon.YOUTUBE:
			var yt_red := Color(1.0,0.12,0.20,dim)
			b.draw_rect(Rect2(c.x-11.,c.y-7.5,22.,15.),yt_red)
			b.draw_circle(c+Vector2(-8.5,-5.0),2.5,yt_red)
			b.draw_circle(c+Vector2(8.5,-5.0),2.5,yt_red)
			b.draw_circle(c+Vector2(-8.5,5.0),2.5,yt_red)
			b.draw_circle(c+Vector2(8.5,5.0),2.5,yt_red)
			b.draw_rect(Rect2(c.x-8.5,c.y-7.5,17.,15.),yt_red)
			b.draw_colored_polygon(PackedVector2Array([c+Vector2(-3.2,-4.4),c+Vector2(-3.2,4.4),c+Vector2(4.8,0.)]),Color(1,1,1,dim))
		BrandIcon.DOWNLOAD:
			var col := Color(0.75,0.88,1.0,dim)
			b.draw_line(c+Vector2(0.,-8.),c+Vector2(0.,3.),col,2.3,true)
			b.draw_line(c+Vector2(-4.8,-1.2),c+Vector2(0.,3.6),col,2.3,true)
			b.draw_line(c+Vector2(4.8,-1.2),c+Vector2(0.,3.6),col,2.3,true)
			b.draw_line(c+Vector2(-7.5,7.5),c+Vector2(7.5,7.5),col,2.3,true)

func label_on(canvas: CanvasItem,at: Vector2,value: String,px: int,color := Color.WHITE,width := -1.) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	canvas.draw_string(ThemeDB.fallback_font,at,value,align,width,px,color)

func label(at: Vector2,value: String,px: int,color := Color.WHITE,width := -1.) -> void:
	label_on(self,at,value,px,color,width)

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

static func _fmt_time(sec: float) -> String:
	var s := maxf(0.,sec)
	var mins := int(s)/60
	var rem := s-float(mins*60)
	return "%d:%04.1f"%[mins,rem]

func _draw_offscreen_export_overlay() -> void:
	if not offscreen_exporting or not replay or not replay.playing: return
	var full_st := Rect2(Vector2.ZERO,Vector2(export_vp.size))
	var vertical := replay.format!=Replay.Format.WIDE
	_draw_video_overlays_on(export_canvas,export_cam,full_st,vertical,true)

func _draw() -> void:
	if not replay or not replay.playing: return
	if export_busy:
		_refresh_share_button_labels()
	var st := active_stage_rect()
	var vertical := replay.format!=Replay.Format.WIDE

	_draw_video_overlays_on(self,camera,st,vertical,false)

	if st.position.x>0.:
		draw_rect(Rect2(0,0,st.position.x,1080),PILLAR)
	if st.end.x<1920.:
		draw_rect(Rect2(st.end.x,0,1920.-st.end.x,1080),PILLAR)
	if st.position.y>0.:
		draw_rect(Rect2(st.position.x,0,st.size.x,st.position.y),PILLAR)
	if st.end.y<1080.:
		draw_rect(Rect2(st.position.x,st.end.y,st.size.x,1080.-st.end.y),PILLAR)

	if vertical and show_safe_guides:
		_draw_safe_guides(st)
	if post_bout:
		_draw_studio_chrome(st)

func _draw_video_overlays_on(canvas: CanvasItem,cam: Camera3D,st: Rect2,vertical: bool,for_export: bool) -> void:
	if replay.format==Replay.Format.VERTICAL_SPLIT:
		var sy := st.size.y/1080.0
		var gap := 4. if for_export else 3.
		var half_h := floorf((st.size.y-gap)*.5)
		canvas.draw_rect(Rect2(st.position.x,st.position.y+half_h,st.size.x,st.size.y-half_h*2.),PILLAR)
		_draw_mask_rim_on(canvas,Rect2(st.position.x,st.position.y,st.size.x,half_h),seat)
		_draw_mask_rim_on(canvas,Rect2(st.position.x,st.end.y-half_h,st.size.x,half_h),1-seat)
		var tag_h := roundf(28.*sy)
		var tag_w1 := roundf(118.*sy)
		var tag_w2 := roundf(152.*sy)
		var top_tag_y := st.position.y+half_h-tag_h-roundf(10.*sy)
		var bot_tag_y := st.end.y-half_h+roundf(10.*sy)
		canvas.draw_rect(Rect2(st.position.x+roundf(14.*sy),top_tag_y,tag_w1,tag_h),SCORE_BG)
		canvas.draw_rect(Rect2(st.position.x+roundf(14.*sy),top_tag_y,3.,tag_h),COLORS[seat])
		label_on(canvas,Vector2(st.position.x+roundf(26.*sy),top_tag_y+roundf(20.*sy)),"YOU  ·  POV",maxi(12,roundi(14.*sy)),Color.WHITE)
		canvas.draw_rect(Rect2(st.position.x+roundf(14.*sy),bot_tag_y,tag_w2,tag_h),SCORE_BG)
		canvas.draw_rect(Rect2(st.position.x+roundf(14.*sy),bot_tag_y,3.,tag_h),COLORS[1-seat])
		label_on(canvas,Vector2(st.position.x+roundf(26.*sy),bot_tag_y+roundf(20.*sy)),"OPPONENT  ·  POV",maxi(12,roundi(14.*sy)),MUTED)
	elif replay.in_first_person():
		_draw_mask_rim_on(canvas,st,replay.pov_side)
		for side in 2:
			if replay.landed(side):
				_draw_tip_on(canvas,side,cam,st,false)
	else:
		for side in 2:
			_draw_tip_on(canvas,side,cam,st,true)

	_draw_stage_badge_on(canvas,st,vertical,for_export)
	_draw_stage_score_on(canvas,st,vertical,for_export)
	if for_export:
		_draw_export_watermark_on(canvas,st,vertical)

func _draw_stage_badge_on(canvas: CanvasItem,st: Rect2,vertical: bool,for_export: bool) -> void:
	var sy := st.size.y/1080.0
	if not vertical and not post_bout and not for_export:
		canvas.draw_rect(Rect2(56,48,304,60),PANEL)
		canvas.draw_rect(Rect2(56,48,5,60),GOLD)
		var icon := Vector2(96,78)
		canvas.draw_arc(icon,13.,-1.48,3.27,32,GOLD,2.8,true)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(89,65),Vector2(99,58),Vector2(99,72)]),GOLD)
		label_on(canvas,Vector2(126,86),"REPLAY",24)
		canvas.draw_line(Vector2(244,62),Vector2(244,94),Color("476077"),2.)
		var rate := "1×" if replay.speed==1. else "¼×"
		label_on(canvas,Vector2(248,86),"HIT" if replay.tick==replay.last_tick else rate,24,GOLD,108)
		return
	var pad_x := roundf(18.*sy)
	var pad_y := roundf((86. if (vertical and for_export) else 18.)*sy)
	var bw := roundf(216.*sy)
	var bh := roundf(42.*sy)
	var bx := st.position.x+pad_x
	var by := st.position.y+pad_y
	canvas.draw_rect(Rect2(bx,by,bw,bh),SCORE_BG)
	canvas.draw_rect(Rect2(bx,by,maxf(3.,roundf(4.*sy)),bh),GOLD)
	var mode_tag := "REPLAY"
	if replay.format==Replay.Format.VERTICAL_SPLIT:
		mode_tag = "DUAL POV"
	elif replay.format==Replay.Format.VERTICAL_CUT:
		mode_tag = "MASK POV" if replay.in_first_person() else "SLOW-MO"
	var f_main := maxi(13,roundi(18.*sy))
	var split_x := bx+roundf(138.*sy)
	label_on(canvas,Vector2(bx+roundf(14.*sy),by+roundf(28.*sy)),mode_tag,f_main,Color.WHITE)
	canvas.draw_line(Vector2(split_x,by+roundf(9.*sy)),Vector2(split_x,by+bh-roundf(9.*sy)),Color("476077"),1.5)
	var rate := "1×" if replay.speed==1. else "¼×"
	var hit_now := replay.tick==replay.last_tick and not replay.in_first_person()
	label_on(canvas,Vector2(split_x+4.,by+roundf(28.*sy)),"HIT" if hit_now else rate,f_main,GOLD,bw-(split_x-bx)-6.)

func _draw_stage_score_on(canvas: CanvasItem,st: Rect2,vertical: bool,for_export: bool) -> void:
	var sy := st.size.y/1080.0
	var bar: Rect2
	if vertical:
		var pad_x := roundf(16.*sy)
		var bh := roundf(56.*sy)
		bar = Rect2(st.position.x+pad_x,st.end.y-bh-roundf(14.*sy),st.size.x-pad_x*2.,bh)
	else:
		var bw := roundf(740.*sy)
		var bh := roundf(60.*sy)
		bar = Rect2(st.position.x+(st.size.x-bw)*.5,st.end.y-bh-roundf(14.*sy),bw,bh)
	canvas.draw_rect(bar,SCORE_BG)
	var order := [seat,1-seat]
	var accent_w := maxf(3.,roundf(5.*sy))
	var side_col_w := roundf((78. if vertical else 156.)*sy)
	for col in 2:
		var side: int = order[col]
		var edge_x := bar.position.x if col==0 else bar.end.x
		canvas.draw_rect(Rect2(edge_x-(accent_w if col==1 else 0.),bar.position.y,accent_w,bar.size.y),COLORS[side])
		var num_px := maxi(16,roundi((26. if vertical else 31.)*sy))
		var tag_px := maxi(10,roundi((11. if vertical else 14.)*sy))
		if vertical:
			var cx := bar.position.x+(side_col_w*.5 if col==0 else bar.size.x-side_col_w*.5)
			label_on(canvas,Vector2(cx-24.*sy,bar.position.y+roundf(31.*sy)),"%02d"%score[side],num_px,Color.WHITE,48.*sy)
			label_on(canvas,Vector2(cx-28.*sy,bar.position.y+roundf(47.*sy)),"YOU" if col==0 else "OPP",tag_px,MUTED,56.*sy)
		else:
			var num_x := bar.position.x+(18.*sy if col==0 else bar.size.x-68.*sy)
			var tag_x := bar.position.x+(76.*sy if col==0 else bar.size.x-150.*sy)
			label_on(canvas,Vector2(num_x,bar.position.y+roundf(41.*sy)),"%02d"%score[side],num_px,Color.WHITE,50.*sy)
			label_on(canvas,Vector2(tag_x,bar.position.y+roundf(38.*sy)),"YOU" if col==0 else "OPP",tag_px,MUTED,72.*sy)
		var sep_x := bar.position.x+side_col_w if col==0 else bar.end.x-side_col_w
		canvas.draw_line(Vector2(sep_x,bar.position.y+roundf(10.*sy)),Vector2(sep_x,bar.end.y-roundf(10.*sy)),Color("354b63"),1.5)

	var lines := _decision_lines()
	var result: String = lines[0]
	var caption: String = lines[1]
	var center_x := bar.position.x+side_col_w+6.
	var center_w := maxf(40.,bar.size.x-side_col_w*2.-12.)
	var res_px := maxi(13,roundi((19. if vertical else 22.)*sy))
	label_on(canvas,Vector2(center_x,bar.position.y+roundf((26. if caption else 36.)*sy)),result,res_px,Color.WHITE,center_w)
	if caption:
		var cap_px := maxi(10,roundi((14. if vertical else 16.)*sy))
		var raw_w := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,cap_px).x
		var fit_px := maxi(10,mini(cap_px,floori(float(cap_px)*(center_w-8.)/maxf(1.,raw_w))))
		label_on(canvas,Vector2(center_x,bar.position.y+roundf(46.*sy)),caption,fit_px,MUTED,center_w)
	if not post_bout and not for_export:
		canvas.draw_rect(Rect2(bar.position.x,bar.end.y,bar.size.x,3.),Color("30455a"))
		canvas.draw_rect(Rect2(bar.position.x,bar.end.y,bar.size.x*replay.progress,3.),GOLD)

func _draw_export_watermark_on(canvas: CanvasItem,st: Rect2,vertical: bool) -> void:
	var sy := st.size.y/1080.0
	var ww := roundf(192.*sy)
	var wh := roundf(48.*sy)
	var wx := st.end.x-ww-roundf(16.*sy)
	var wy := st.position.y+roundf((86. if vertical else 22.)*sy)
	canvas.draw_rect(Rect2(wx,wy,ww,wh),Color(0.03,0.07,0.13,0.74))
	canvas.draw_texture_rect(WORDMARK,Rect2(wx+roundf(12.*sy),wy+roundf(7.*sy),ww-roundf(24.*sy),roundf(19.*sy)),false,Color(1,1,1,0.92))
	label_on(canvas,Vector2(wx,wy+roundf(40.*sy)),"snackking.itch.io",maxi(10,roundi(12.*sy)),MINT,ww)

func _draw_studio_chrome(st: Rect2) -> void:
	draw_rect(Rect2(0,0,LEFT_PANEL_W,1080),SIDEBAR)
	draw_rect(Rect2(RIGHT_PANEL_X,0,1920.-RIGHT_PANEL_X,1080),SIDEBAR)
	draw_line(Vector2(LEFT_PANEL_W,0),Vector2(LEFT_PANEL_W,1080),Color("172a3f"),1.)
	draw_line(Vector2(RIGHT_PANEL_X,0),Vector2(RIGHT_PANEL_X,1080),Color("172a3f"),1.)
	draw_rect(Rect2(st.position.x-1.,st.position.y-1.,st.size.x+2.,st.size.y+2.),Color("1f354d"),false,1.)

	label(Vector2(36,78),"EXPORT STUDIO",24,GOLD)
	label(Vector2(36,124),"FORMAT",14,MUTED)

	var has_phone_qr := not OS.has_feature("web")
	if has_phone_qr:
		label(Vector2(1608,138),"SEND TO PHONE  (ANY APP)",13,GOLD)
		label(Vector2(1608,236),"DESKTOP UPLOAD",13,MUTED)
		draw_line(Vector2(1608,432),Vector2(1884,432),Color("1a2f46"),1.)
		if not export_status.is_empty():
			draw_multiline_string(ThemeDB.fallback_font,Vector2(1608,522),export_status,HORIZONTAL_ALIGNMENT_LEFT,276.,15,5,GOLD if export_busy else MINT)
	else:
		label(Vector2(1608,156),"SHARE & EXPORT",14,GOLD)
		draw_line(Vector2(1608,369),Vector2(1884,369),Color("1a2f46"),1.)
		if not export_status.is_empty():
			draw_multiline_string(ThemeDB.fallback_font,Vector2(1608,464),export_status,HORIZONTAL_ALIGNMENT_LEFT,276.,15,5,GOLD if export_busy else MINT)

	var track_y := scrubber.position.y+scrubber.size.y*.5
	var track_h := 6. if (scrub_hover or scrubbing) else 4.
	var bar_x := scrubber.position.x
	var bar_w := scrubber.size.x
	var prog := replay.progress
	draw_rect(Rect2(bar_x,track_y-track_h*.5,bar_w,track_h),Color("22364b"))
	draw_rect(Rect2(bar_x,track_y-track_h*.5,bar_w*prog,track_h),MINT)
	for mark in replay.hit_progress_marks():
		var mx := bar_x+bar_w*mark
		draw_rect(Rect2(mx-1.5,track_y-track_h*.5-2.,3.,track_h+4.),GOLD)
	var thumb_r := 7.5 if (scrub_hover or scrubbing) else 5.5
	draw_circle(Vector2(bar_x+bar_w*prog,track_y),thumb_r,MINT)

	var time_str := "%s  /  %s"%[_fmt_time(replay.elapsed_time()),_fmt_time(replay.total_duration())]
	var time_x := loop_btn.position.x+loop_btn.size.x+14.
	var time_y := loop_btn.position.y+25.
	label(Vector2(time_x,time_y),time_str,16,MUTED)

func _draw_mask_rim_on(canvas: CanvasItem,bounds: Rect2,who: int) -> void:
	var sy := bounds.size.y/1080.0
	for i in 10:
		var alpha := 0.46-i*0.04
		var band_h := maxf(1.5,3.*sy)
		canvas.draw_rect(Rect2(bounds.position.x,bounds.position.y+float(i)*band_h,bounds.size.x,band_h),Color(0.015,0.025,0.04,alpha))
		canvas.draw_rect(Rect2(bounds.position.x,bounds.end.y-float(i+1)*band_h,bounds.size.x,band_h),Color(0.015,0.025,0.04,alpha*0.5))
	if replay.landed(who):
		var lamp: Color = COLORS[who]
		for band in 5:
			var pad := 14.*sy
			var step := maxf(3.,5.*sy)
			canvas.draw_rect(Rect2(bounds.position.x+pad,bounds.position.y+4.*sy+float(band)*step,bounds.size.x-pad*2.,step),Color(lamp,0.16-band*0.028))

func _draw_safe_guides(st: Rect2) -> void:
	var right_w := st.size.x*0.13
	var bot_h := st.size.y*0.22
	var right_zone := Rect2(st.end.x-right_w,st.position.y,right_w,st.size.y-bot_h)
	var bottom_zone := Rect2(st.position.x,st.end.y-bot_h,st.size.x,bot_h)
	draw_rect(right_zone,Color(1.,.35,.35,.14))
	draw_rect(bottom_zone,Color(1.,.35,.35,.14))
	draw_line(Vector2(right_zone.position.x,st.position.y),Vector2(right_zone.position.x,bottom_zone.position.y),Color(1.,.55,.55,.65),1.5)
	draw_line(Vector2(st.position.x,bottom_zone.position.y),Vector2(st.end.x,bottom_zone.position.y),Color(1.,.55,.55,.65),1.5)
	label(Vector2(st.position.x+14.,bottom_zone.position.y+26.),"TikTok / Reels caption zone (22%)",15,Color(1.,.75,.75,.9))
	label(Vector2(right_zone.position.x+12.,st.position.y+st.size.y*.38),"UI",14,Color(1.,.75,.75,.9))
	label(Vector2(right_zone.position.x+9.,st.position.y+st.size.y*.38+20.),"13%",14,Color(1.,.75,.75,.9))

func _draw_tip_on(canvas: CanvasItem,side: int,cam: Camera3D,bounds: Rect2,with_trail: bool) -> void:
	var hit := replay.touches[side]
	var is_landed := replay.landed(side)
	var end_tick := hit.tick if is_landed else replay.tick
	var world_pt := hit.point if is_landed else replay.blade_at(side,end_tick)[-1]
	if cam.is_position_behind(world_pt): return
	var sy := bounds.size.y/1080.0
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
					canvas.draw_line(seg[0],seg[1],Color(Color("05111f"),strength*.65),(2.5+strength*3.6)*sy,true)
					if side==seat or age%16<10:
						canvas.draw_line(seg[0],seg[1],Color(color,strength*.98),(1.+strength*3.2)*sy,true)
				previous = point
	if not bounds.has_point(p): return
	canvas.draw_circle(p,maxf(5.5,8.5*sy),Color("061120"),true,-1.,true)
	if side==seat: canvas.draw_circle(p,maxf(4.0,6.2*sy),color,true,-1.,true)
	else:
		var r := maxf(5.0,7.5*sy)
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),color)
	if is_landed:
		var ring_r := maxf(11.,16.*sy)
		canvas.draw_arc(p,ring_r,0.,TAU,48,Color("081220"),maxf(3.5,5.5*sy),true)
		canvas.draw_arc(p,ring_r,0.,TAU,48,color,maxf(2.,2.8*sy),true)
		var pulse_t := replay.pov_hold if replay.in_first_person() else replay.hold
		var pulse := minf(1.,pulse_t*2.8)
		canvas.draw_arc(p,(21.+pulse*21.)*sy,0.,TAU,52,Color(color,1.-pulse),maxf(1.8,2.8*sy),true)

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
