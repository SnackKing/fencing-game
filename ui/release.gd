extends RefCounted
## Local player support. Sharing a report is always a separate player action.
const Wire = preload("res://network/wire.gd")
const MINT := Color("5cf0c9")
const AMBER := Color("ffcc8a")
var draft := ""
var notice: PanelContainer
var problem := ""

static func version() -> String:
	return "v"+str(ProjectSettings.get_setting("application/config/version"))

static func details() -> String:
	return "Double Touch %s   /   %s %s   /   Network %d"%[
		version(),OS.get_name(),Engine.get_architecture_name(),Wire.VERSION]

func footer(m) -> void:
	var info: Label = m.label(m.root,version()+"    /    NET %d"%Wire.VERSION,20,m.ICE)
	info.name = "BuildVersion"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.position = Vector2(1440,1000)
	info.size.x = 366
	info.add_theme_color_override("font_shadow_color",Color("061121"))
	info.add_theme_constant_override("shadow_offset_y",2)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_notice(m)

func feedback(m) -> void:
	m.label(m.column,"REPORT A BUG OR SHARE AN IDEA",19,MINT)
	m.lobby_view.note(m,"Describe what you did and what happened. Leave out player names, lobby codes and payment details.")
	var field := TextEdit.new()
	field.name = "Feedback"
	field.custom_minimum_size.y = 217
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.placeholder_text = "What were you trying to do?\nWhat happened instead?"
	field.text = draft
	field.add_theme_font_size_override("font_size",23)
	field.add_theme_color_override("font_color",Color.WHITE)
	field.add_theme_color_override("font_placeholder_color",m.ICE)
	field.add_theme_color_override("caret_color",MINT)
	for state in ["normal","focus"]:
		var bg: StyleBoxFlat = m.style(Color("0b1d32"),state=="focus")
		bg.content_margin_top = 16
		bg.content_margin_bottom = 16
		field.add_theme_stylebox_override(state,bg)
	m.column.add_child(field)
	m.label(m.column,details(),19,m.ICE)
	var copy: Button = m.button(m.column,"Copy report",func(): pass,58)
	copy.add_theme_stylebox_override("disabled",m.style(Color("152b4388")))
	copy.add_theme_color_override("font_disabled_color",Color("9eb0c4"))
	copy.disabled = draft.strip_edges().is_empty()
	var hint: Label = m.lobby_view.note(m,"Paste your report in the itch.io comments or share it with your playtest organizer. Nothing is sent automatically.")
	field.text_changed.connect(func():
		draft = field.text
		copy.disabled = draft.strip_edges().is_empty()
		copy.text = "Copy report")
	copy.pressed.connect(func():
		var report := details()+"\n\n"+draft.strip_edges()
		if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
			DisplayServer.clipboard_set(report)
			copy.text = "Report copied"
		else:
			field.select_all()
			hint.text = "Copy your selected text manually and include the version shown above.")
	m.button(m.column,"Open game page on itch.io   ↗",func():
		if m.app.open_external(m.app.desktop_url)!=OK:
			hint.text = "Open "+m.app.desktop_url+" in your browser.",54)
	m.button(m.column,"Back",m.show_page.bind("Home"),52)
	field.grab_focus()

func checkout_changed(m) -> void:
	var store = m.app.checkout
	problem = "" if store.busy() else store.message
	show_notice(m)

func show_notice(m) -> void:
	if is_instance_valid(notice):
		if notice.get_parent(): notice.get_parent().remove_child(notice)
		notice.queue_free()
		notice = null
	# The fitting room has its own status and modal. During a bout the menu
	# layer is hidden. The next menu draws the unacknowledged result.
	if m.page=="Customize" or m.app.browser_mode: return
	var pack = m.app.supporter
	if not pack.notice_pending and problem.is_empty(): return
	var message := problem
	var heading := "Supporter Pack"
	var tint := AMBER
	if pack.notice_pending:
		heading = "Supporter Pack unlocked"
		tint = MINT
		message = "Your cosmetics are ready in Customize Fencer."
		if pack.saved_selection: message = "Your kit is saved. You can use it offline."
		if pack.save_failed:
			tint = AMBER
			message = "Your kit didn’t save. Choose it again in Customize Fencer."
		if not pack.persisted:
			tint = AMBER
			message = "Active this session only. Check free disk space and use Restore purchase next time."
	notice = PanelContainer.new()
	notice.name = "SupporterNotice"
	notice.position = Vector2(1266,70)
	notice.size.x = 540
	var box: StyleBoxFlat = m.style(Color("0b1c32fa"),true)
	box.border_color = tint
	box.content_margin_top = 18
	box.content_margin_bottom = 18
	notice.add_theme_stylebox_override("panel",box)
	m.root.add_child(notice)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	notice.add_child(content)
	m.label(content,heading,25,tint)
	var text: Label = m.label(content,message,21)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dismiss: Button = m.button(content,"Dismiss",func():
		pack.acknowledge()
		problem = ""
		show_notice(m),46)
	dismiss.custom_minimum_size.y = 46
	dismiss.alignment = HORIZONTAL_ALIGNMENT_CENTER
