extends RefCounted
const Career = preload("res://core/career.gd")
const COLORS := ["c6d4e5","80f1dc","76ceff","c9a6ff","ff9087","ffda70"]
const MINT := Color("56efbc")
const CORAL := Color("ff9c90")

static func tint(points: int) -> Color:
	return Color(COLORS[Career.tier(points)]) if points else Color("a6c7ef")

static func attach_rank_badge(m,button: Button) -> void:
	var points: int = m.app.career.public_rating()
	var mark: Label = m.label(button,Career.progress(points,m.app.career.placements()),20,tint(points))
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.offset_right = -24

static func multiplayer_home(m) -> void:
	var button: Button = m.button(m.column,"Multiplayer",m.show_page.bind("Multiplayer"))
	if not m.app.browser_mode: attach_rank_badge(m,button)

static func lobby_banner(m) -> void:
	var button: Button = m.button(m.column,"Ranked record",m.show_page.bind("Career"),50)
	attach_rank_badge(m,button)

static func result(m,s) -> void:
	if not s.rated:
		m.label(m.column,"Friendly   /   Rating unchanged",23,m.ICE)
		return
	var c: Career = s.career
	var points := c.public_rating()
	var line := Career.progress(points,c.placements())
	if c.wins+c.losses==Career.PLACEMENTS:
		line = "First rank   /   "+line
	elif points:
		var previous: int = points-s.rating_change
		if Career.division(points)>Career.division(previous): line = "Promoted   /   "+line
		line += "     %+d"%s.rating_change
	m.label(m.column,line,27,tint(points))
	if s.career.unsaved: m.label(m.column,"Couldn’t save this result to disk.",20,CORAL)

static func emblem(node: Control,metal: Color) -> void:
	var shield := PackedVector2Array([Vector2(48,2),Vector2(90,16),Vector2(84,66),Vector2(48,96),Vector2(12,66),Vector2(6,16)])
	node.draw_colored_polygon(shield,metal.darkened(.78))
	node.draw_colored_polygon([shield[0],shield[1],shield[2],shield[3]],metal.darkened(.64))
	shield.append(shield[0])
	node.draw_polyline(shield,metal,3,true)
	for d in [-1,1]:
		var axis := Vector2(.68*d,-.73)
		var hilt := Vector2(48,46)-axis*21
		var tip := hilt+axis*53
		node.draw_line(hilt-axis*11,tip,metal,3,true)
		node.draw_arc(hilt,8,axis.angle()-PI/2,axis.angle()+PI/2,16,metal,4,true)

static func stat(m,row: HBoxContainer,caption: String,value: String) -> void:
	var pair := VBoxContainer.new()
	pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pair)
	m.label(pair,caption,17,m.ICE)
	m.label(pair,value,27)

static func page(m) -> void:
	var c: Career = m.app.career
	var points := c.public_rating()
	var color := tint(points)
	m.label(m.column,"RATED MULTIPLAYER     /     THIS DEVICE",18,m.ICE)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",m.style(Color("122a44ed"),true))
	m.column.add_child(card)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 136
	row.add_theme_constant_override("separation",25)
	card.add_child(row)
	var crest := Control.new()
	crest.custom_minimum_size = Vector2(96,100)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.draw.connect(emblem.bind(crest,color))
	row.add_child(crest)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(details)
	m.label(details,Career.label(points),32,color)
	var division := Career.division(points)
	if not points:
		m.label(details,"Placement bouts    %d / %d"%[c.placements(),Career.PLACEMENTS],20,m.ICE)
		var marks := HBoxContainer.new()
		marks.add_theme_constant_override("separation",8)
		details.add_child(marks)
		for i in Career.PLACEMENTS:
			var segment := ColorRect.new()
			segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			segment.custom_minimum_size.y = 6
			segment.color = MINT if i<c.placements() else Color("304963")
			marks.add_child(segment)
	elif division+1==Career.TIERS.size()*Career.DIVISIONS.size():
		m.label(details,"Highest division reached",20,m.ICE)
	else:
		var next := Career.floor_for(division+1)
		var gap := next-points
		m.label(details,"%d %s to %s"%[gap,"point" if gap==1 else "points",Career.title(next)],20,m.ICE)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		bar.max_value = next
		bar.min_value = Career.floor_for(division)
		bar.value = points
		for part in ["fill","background"]:
			var style := StyleBoxFlat.new()
			style.bg_color = color if part=="fill" else Color("081729")
			bar.add_theme_stylebox_override(part,style)
		details.add_child(bar)
	m.spacer(5)
	var stats := HBoxContainer.new()
	m.column.add_child(stats)
	var total := c.wins+c.losses
	stat(m,stats,"W / L","%d – %d"%[c.wins,c.losses])
	stat(m,stats,"WIN RATE","%d%%"%roundi(100.*c.wins/total) if total else "—")
	stat(m,stats,"TOUCHES","%d – %d"%[c.scored,c.conceded])
	stat(m,stats,"PEAK",str(c.peak) if points else "—")
	m.spacer(8)
	m.label(m.column,"RECENT BOUTS",18,m.ICE)
	if c.recent.is_empty():
		m.lobby_view.note(m,"Finish five rated multiplayer bouts to reveal your first rank. Wins and losses both count toward placement.")
	else:
		for i in c.recent.size():
			var bout: Array = c.recent[i]
			var entry := HBoxContainer.new()
			m.column.add_child(entry)
			var ink := MINT if bout[0] else CORAL
			m.label(entry,"WIN" if bout[0] else "LOSS",20,ink).custom_minimum_size.x = 80
			m.label(entry,"%d – %d"%[bout[1],bout[2]],21).custom_minimum_size.x = 112
			m.label(entry,"vs  "+Career.label(bout[3]),20,m.ICE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if total-i<=Career.PLACEMENTS: m.label(entry,"Placement",19,m.ICE)
			else: m.label(entry,"%+d"%bout[4],21,ink)
	m.spacer(5)
	if c.unsaved: m.label(m.column,"Latest changes are saved for this session only.",20,CORAL)
	else: m.label(m.column,"U  →  E  →  D  →  C  →  B  →  A      /      Divisions V to I",20,m.ICE)
	m.button(m.column,"Back to multiplayer",m.show_page.bind("Multiplayer"),54)
