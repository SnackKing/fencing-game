extends Control
const Kit = preload("res://core/kit.gd")
const Room = preload("res://ui/fitting_room.gd")
const Icon = preload("res://ui/kit_icon.gd")
const Pack = preload("res://core/supporter.gd")
const WHITE := Color("f2f6fc")
const MUTED := Color("aabfd3")
const CYAN := Color("60ebda")
const GOLD := Color("ffd38a")
const INK := Color("081826")
const TILE := Color("15293e")
const EDGE := Color("2b4358")
const SLOTS := ["mask","guard","shoe","sock","glove","jacket"]
const TABS := ["Mask","Bell guard","Shoes","Socks","Glove","Jacket"]
const PAGE_SIZE := 12
var app
var pack: Pack
var room := Room.new()
var draft: Dictionary
var slot := "mask"
var page := 0
var filtered := []
var tabs := []
var tiles := []
var panel := Control.new()
var grid := Control.new()
var current: Label
var status: Label
var search: LineEdit
var pages: Label
var prev: Button
var next: Button
var zoom: Button
var spin: Button
var save: Button
var badge: Button
const Checkout = preload("res://core/itch_checkout.gd")
var checkout: Checkout
var purchase: Button
var recover: Button
var dismiss: Button
var equip_on_purchase := false
var modal: Control
var message: Label
var headline: Label
var drag: Control

func box(fill: Color,stroke := Color.TRANSPARENT,radius := 12,width := 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.set_border_width_all(width)
	b.border_color = stroke
	return b

func place(parent: Control,item: Control,x: float,y: float,w: float,h: float) -> void:
	parent.add_child(item)
	item.position = Vector2(x,y)
	item.size = Vector2(w,h)
	item.mouse_filter = MOUSE_FILTER_IGNORE

func text(parent: Control,value: String,x: float,y: float,w: float,h: float,px: int,color := WHITE,bold := false) -> Label:
	var label := Label.new()
	label.text = value
	label.clip_text = true
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	if bold:
		var font := FontVariation.new()
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = .65
		label.add_theme_font_override("font",font)
	place(parent,label,x,y,w,h)
	return label

func icon(parent: Control,symbol: String,x: float,y: float,side: float,color: Color) -> Icon:
	var mark := Icon.new()
	mark.symbol = symbol
	mark.modulate = color
	place(parent,mark,x,y,side,side)
	return mark

func button(parent: Control,value: String,x: float,y: float,w: float,h: float,action: Callable,bright := false) -> Button:
	var b := Button.new()
	b.text = value
	b.add_theme_font_size_override("font_size",23)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var hover: bool = state in ["hover","pressed"]
		var fill := Color("27455e") if hover else TILE
		var edge := CYAN if state=="focus" else EDGE
		if bright: fill = Color("96fff0") if hover else CYAN
		if state=="disabled": fill = Color("152335")
		b.add_theme_stylebox_override(state,box(fill,edge,11,2 if state=="focus" else 1))
		var key: String = "font_color" if state=="normal" else "font_"+state+"_color"
		b.add_theme_color_override(key,Color("7692a9") if state=="disabled" else (INK if bright else WHITE))
	place(parent,b,x,y,w,h)
	b.mouse_filter = MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

func field(parent: Control,placeholder: String,x: int,y: int,w: int,max_chars: int) -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = placeholder
	f.max_length = max_chars
	f.clear_button_enabled = true
	f.add_theme_font_size_override("font_size",23)
	f.add_theme_color_override("font_placeholder_color",MUTED)
	for state in ["normal","focus"]:
		var bg := box(INK,EDGE if state=="normal" else CYAN,10)
		bg.content_margin_left = 16
		bg.content_margin_right = 12
		f.add_theme_stylebox_override(state,bg)
	place(parent,f,x,y,w,56)
	f.mouse_filter = MOUSE_FILTER_STOP
	return f

func open(game) -> void:
	app = game
	pack = game.supporter
	checkout = game.checkout
	checkout.changed.connect(_checkout_changed)
	draft = pack.equipped.duplicate()
	size = Vector2(1920,1080)
	get_parent().resized.connect(fit)
	fit()
	var backdrop := ColorRect.new()
	backdrop.material = ShaderMaterial.new()
	backdrop.material.shader = preload("res://ui/studio.gdshader")
	place(self,backdrop,0,0,1920,1080)
	room.setup(self,app.prefs.data.hand,app.prefs.data.grip,app.prefs.data.reduced==1)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = room.stage.get_texture()
	var crop := ShaderMaterial.new()
	crop.shader = preload("res://ui/preview.gdshader")
	image.material = crop
	place(self,image,62,148,800,776)
	drag = image
	drag.mouse_filter = MOUSE_FILTER_STOP
	drag.mouse_default_cursor_shape = CURSOR_DRAG
	drag.gui_input.connect(drag_input)
	var back := button(self,"   Back",62,49,144,58,game.home)
	icon(back,"left",18,16,26,WHITE)
	text(self,"Customize Fencer",248,36,720,80,48,WHITE,true)
	badge = button(self,"",1525,47,325,62,show_pack)
	icon(badge,"medal",20,14,33,GOLD)
	badge.add_theme_color_override("font_color",GOLD)
	headline = text(self,"",85,169,545,33,20,MUTED)
	icon(self,"rotate",130,957,29,MUTED)
	text(self,"Drag to rotate",170,944,208,55,22,MUTED)
	spin = button(self,"",361,939,227,64,toggle_spin)
	zoom = button(self,"",603,939,221,64,toggle_zoom)
	var right := Panel.new()
	right.add_theme_stylebox_override("panel",box(Color("0c1b2df5"),Color("21384c"),22))
	place(self,right,897,148,953,863)
	var left := 24
	for i in SLOTS.size():
		var width := 175 if SLOTS[i]=="guard" else 142
		var b := button(right,"",left,24,width,74,select.bind(SLOTS[i]))
		b.tooltip_text = TABS[i]
		var title := text(b,TABS[i],0,0,width,74,21,WHITE,true)
		var caption := title.get_theme_font("font").get_string_size(TABS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
		var x := roundf((width-caption-35.)*.5)
		var mark := icon(b,SLOTS[i],x,23,28,MUTED)
		title.position.x = x+35
		title.size.x = width-title.position.x
		tabs.append([b,mark,title])
		left += width+4
	place(right,panel,32,120,890,614)
	place(right,grid,32,198,890,535)
	var sep := ColorRect.new()
	sep.color = EDGE
	place(right,sep,32,747,889,1)
	button(right,"Reset kit",32,775,156,60,reset_kit)
	save = button(right,"",587,771,334,68,commit_kit,true)
	status = text(right,"",200,774,373,64,21,MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	select("mask",true)

func fit() -> void:
	var space: Vector2 = get_parent().size
	scale = Vector2.ONE*minf(space.x/1920.,space.y/1080.)
	position = (space-size*scale)*.5

func _process(dt: float) -> void:
	if is_instance_valid(room.stage): room.tick(dt)

func toggle_spin() -> void:
	room.spinning = not room.spinning
	refresh()

func toggle_zoom() -> void:
	if room.detail:
		if slot!="jacket":
			room.yaw = -.53*room.body.hand
			room.pivot.rotation.y = room.yaw
		room.focus("")
	else:
		room.focus(slot)
	refresh()

func drag_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			room.held = e.pressed
			if e.double_click and e.pressed: toggle_zoom()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			room.focus(slot if e.button_index==MOUSE_BUTTON_WHEEL_UP else "")
			refresh()
	elif e is InputEventMouseMotion and room.held and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		room.spinning = false
		room.yaw += e.relative.x*.009
		room.pivot.rotation.y = room.yaw
		spin.text = "Auto rotate"

func clear(area: Control) -> void:
	for node in area.get_children():
		area.remove_child(node)
		node.queue_free()

func select(key: String,initial := false) -> void:
	slot = key
	clear(panel)
	clear(grid)
	tiles.clear()
	page = 0
	if not initial: room.focus(slot)
	for i in tabs.size():
		var on: bool = slot==SLOTS[i]
		var b := tabs[i][0] as Button
		b.add_theme_stylebox_override("normal",box(Color("163f4b") if on else Color.TRANSPARENT,CYAN if on else Color.TRANSPARENT,11))
		tabs[i][1].modulate = CYAN if on else MUTED
		tabs[i][2].add_theme_color_override("font_color",CYAN if on else MUTED)
	current = text(panel,"",0,0,840,58,31,WHITE,true)
	if slot=="jacket":
		jacket()
		refresh()
		return
	if slot=="mask":
		current.size.x = 335
		search = field(panel,"Search flags",350,0,284,42)
		search.text_changed.connect(filter)
		prev = button(panel,"",662,0,54,56,turn_page.bind(-1))
		icon(prev,"left",15,15,26,WHITE)
		pages = text(panel,"",720,0,112,56,21,MUTED)
		pages.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		next = button(panel,"",836,0,54,56,turn_page.bind(1))
		icon(next,"right",14,15,26,WHITE)
	filter("",true)

func filter(query: String,locate := false) -> void:
	filtered.clear()
	var find := query.strip_edges().to_lower()
	for i in Kit.count(slot):
		var value := Kit.title(slot,i).to_lower()
		if slot=="mask" and i>=Kit.MASKS.size():
			value += " "+str(Kit.FLAGS[i-Kit.MASKS.size()][0]).to_lower()
			if i==4: value += " usa"
			if i==9: value += " uk great britain"
		if find.is_empty() or value.contains(find): filtered.append(i)
	page = floori(float(maxi(0,filtered.find(draft[slot])))/PAGE_SIZE) if locate else 0
	rebuild()

func turn_page(direction: int) -> void:
	if page+direction<0 or (page+direction)*PAGE_SIZE>=filtered.size(): return
	page += direction
	rebuild()

func rebuild() -> void:
	clear(grid)
	tiles.clear()
	if slot=="mask":
		prev.disabled = page==0
		next.disabled = (page+1)*PAGE_SIZE>=filtered.size()
		pages.text = "%d / %d"%[page+1,maxi(1,ceili(float(filtered.size())/PAGE_SIZE))]
	if filtered.is_empty():
		text(grid,"No matching flags. Try a country name or code.",12,176,832,85,25,MUTED)
	var indices := filtered.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE)
	room.thumbnails(slot,indices)
	var cols := 3 if slot in ["guard","shoe"] else 4
	var width := (890.-(cols-1)*14.)/cols
	var height := 254. if slot in ["guard","sock"] else 165.
	for i in indices.size():
		var index: int = indices[i]
		var title := Kit.title(slot,index)
		var b := button(grid,"",(i%cols)*(width+14),floori(float(i)/cols)*(height+14),width,height,choose.bind(index))
		b.tooltip_text = title
		var picture := TextureRect.new()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture = room.thumbnail(i)
		place(b,picture,5,9,width-10,height-50)
		if title=="United States of America": title = "United States"
		var label := text(b,title,10,height-42,width-20,35,21,WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var check := icon(b,"check",10,10,24,CYAN)
		var lock := icon(b,"lock",width-30,10,19,GOLD)
		tiles.append([b,index,check,lock,label])
	refresh()

func choose(index: int) -> void:
	draft[slot] = index
	room.focus(slot)
	refresh()

func jacket() -> void:
	text(panel,"Surname",0,99,440,45,25)
	var name_field := field(panel,"Your name",0,153,547,16)
	name_field.text = draft.surname
	text(panel,"Nation",583,99,302,45,25)
	var nation := field(panel,"e.g. USA",583,153,305,3)
	nation.text = draft.nation
	name_field.text_changed.connect(edit.bind(name_field,false))
	nation.text_changed.connect(edit.bind(nation,true))
	text(panel,"Up to 16 Latin letters",0,222,537,40,20,MUTED)
	text(panel,"Three-letter code",583,222,305,40,20,MUTED)
	var sample := Panel.new()
	sample.add_theme_stylebox_override("panel",box(Color("132a41"),EDGE))
	place(panel,sample,0,305,890,164)
	icon(sample,"jacket",33,37,80,CYAN)
	text(sample,"Back print",146,25,661,50,27,WHITE,true)
	text(sample,"Visible to opponents and in touch replays.",146,80,728,47,24,MUTED)
	button(panel,"Clear lettering",0,521,242,64,func():
		draft.surname = ""
		draft.nation = ""
		select("jacket"))

func edit(value: String,input: LineEdit,code: bool) -> void:
	var cleaned := Kit.lettering(value,code)
	if cleaned!=value:
		var caret := input.caret_column
		input.text = cleaned
		input.caret_column = caret
	draft["nation" if code else "surname"] = cleaned.strip_edges()
	refresh()

func reset_kit() -> void:
	draft = Kit.EMPTY.duplicate()
	select(slot)

func refresh() -> void:
	var look := draft.duplicate()
	if look.nation.length()!=3: look.nation = ""
	room.fencer.dress(look)
	var preview := draft!=pack.equipped
	spin.text = "Pause rotation" if room.spinning else "Auto rotate"
	zoom.text = "Full body" if room.detail else "Inspect item"
	headline.visible = not room.detail
	drag.material.set_shader_parameter("detail",not room.detail.is_empty())
	headline.text = ("PREVIEW" if preview else "EQUIPPED")+"     /     "+("LEFT" if room.body.hand<0 else "RIGHT")+"-HANDED"
	badge.text = "     Supporter active" if pack.unlocked else "     Supporter Pack   $5"
	current.text = "Uniform lettering" if slot=="jacket" else Kit.title(slot,draft[slot])
	if current.text=="United States of America": current.text = "United States"
	current.tooltip_text = current.text
	current.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for tile in tiles:
		var b: Button = tile[0]
		var on: bool = draft[slot]==tile[1]
		b.add_theme_stylebox_override("normal",box(Color("183e4d") if on else TILE,CYAN if on else EDGE,12,3 if on else 1))
		tile[2].visible = on
		tile[3].visible = not pack.unlocked and tile[1]!=0
		tile[4].add_theme_color_override("font_color",CYAN if on else WHITE)
	status.visible = true
	status.text = "Unsaved changes" if preview else "Kit equipped"
	if not pack.unlocked:
		status.text = "Checking purchase…" if checkout.busy() else ("Preview only" if preview else "")
	elif not pack.persisted: status.text = "Unlocked this session"
	save.text = "Save kit" if pack.unlocked or draft==Kit.EMPTY else "Unlock to equip   $5"
	if not pack.unlocked and preview:
		if checkout.busy(): save.text = "Purchase status"
		elif not checkout.configured(): save.text = "View Supporter Pack"
	save.disabled = not preview or not Kit.valid(draft)
	if not Kit.valid(draft): save.text = "Use a 3-letter code"
	if save.disabled and save.has_focus(): save.release_focus()

func commit_kit() -> void:
	if not pack.unlocked and draft!=Kit.EMPTY:
		show_pack(true)
		return
	if pack.equip(draft):
		refresh()
		status.text = "Saved"
	else: status.text = "Could not save your kit"

func show_pack(equip_selection := false) -> void:
	if is_instance_valid(modal): return
	equip_on_purchase = equip_selection
	var dim := ColorRect.new()
	dim.color = Color("030913cb")
	place(self,dim,0,0,1920,1080)
	modal = dim
	# Keep Tab and directional focus within the offer until it is closed.
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	modal.mouse_filter = MOUSE_FILTER_STOP
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",box(Color("0f2338"),EDGE,22,2))
	place(modal,card,508,275,904,530)
	icon(card,"medal",46,53,44,GOLD)
	text(card,"Supporter Pack",108,36,600,74,43,WHITE,true)
	text(card,"Active" if pack.unlocked else "$5 USD",695,38,196,68,34,GOLD,true)
	text(card,"Flag masks, guard finishes, shoes, socks, gloves and jacket lettering.",48,140,825,58,24)
	text(card,"All gameplay stays free. Your kit works offline.",48,199,825,46,24,MUTED)
	message = text(card,"",48,266,802,93,23,CYAN)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dismiss = button(card,"Close",48,411,185,66,close_modal)
	dismiss.grab_focus()
	if pack.unlocked:
		message.text = "Your pack is unlocked. Choose your gear and save your kit."
		if not pack.persisted: message.text = "Your pack is active, but we couldn’t save it. Check disk space and use Restore purchase next time."
		return
	if app.browser_mode:
		message.text = "Preview all 249 flag masks and kits here. Get the free Mac or Windows app on itch.io and add the $5 Supporter Pack to equip your kit."
		var pack_link: String = checkout.product_url if not checkout.product_url.is_empty() else app.desktop_url
		recover = button(card,"Free Desktop App",252,411,264,66,func(): app.open_external(app.desktop_url))
		purchase = button(card,"Supporter Pack   $5",540,411,313,66,func(): app.open_external(pack_link),true)
		return
	if not checkout.configured():
		message.text = "Coming to itch.io. Try every item here before launch. Once available, your purchase will unlock the pack automatically."
		return
	recover = button(card,"Restore purchase",269,411,262,66,_restore_or_stop)
	purchase = button(card,"Buy on itch.io   $5",554,411,299,66,_begin.bind(false),true)
	_update_offer()

func _restore_or_stop() -> void:
	if checkout.busy(): checkout.cancel()
	else: _begin(true)

func _begin(restore_only: bool) -> void:
	if checkout.busy() or pack.unlocked: return
	pack.pending_kit = draft.duplicate() if equip_on_purchase and Kit.valid(draft) else {}
	checkout.begin(restore_only)

func _update_offer() -> void:
	if not is_instance_valid(purchase): return
	purchase.visible = not checkout.busy()
	recover.text = "Stop checking" if checkout.busy() else "Restore purchase"
	dismiss.text = "Keep playing" if checkout.busy() else "Close"
	if checkout.busy(): dismiss.grab_focus()
	message.text = checkout.message
	if message.text.is_empty():
		message.text = "Sign in to itch.io before paying. Your pack unlocks automatically."
		if equip_on_purchase: message.text += " We’ll also equip your preview."

func _checkout_changed() -> void:
	if not is_inside_tree(): return
	if pack.unlocked:
		close_modal()
		if draft==Kit.EMPTY and draft!=pack.equipped:
			draft = pack.equipped.duplicate()
			select(slot,true)
		else: refresh()
		status.text = "Unlocked · Kit saved" if pack.saved_selection and draft==pack.equipped else "Supporter Pack unlocked"
		if not pack.persisted: status.text = "Unlocked this session"
		elif pack.save_failed: status.text = "Unlocked · Save kit again"
		return
	refresh()
	if is_instance_valid(modal): _update_offer()

func close_modal() -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
		modal = null
		purchase = null
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		badge.grab_focus()

func cancel() -> void:
	if is_instance_valid(modal): close_modal()
	else: app.home()
