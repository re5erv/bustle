extends Control

const Parser := preload("res://scripts/almanac_parser.gd")
const ALMANAC_DIR := "res://almanac"
const BALANCE_ARTICLE_ID := "__balance_all__"
const TECH_DIR_NAME := "_tech"

@onready var article_tree: Tree = $Panel/Margin/VBox/Body/ArticleTree
@onready var content_view: RichTextLabel = $Panel/Margin/VBox/Body/ContentPanel/ContentMargin/ContentView
@onready var back_button: Button = $Panel/Margin/VBox/Header/BackButton
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton

var _articles: Dictionary = {} # id -> {title, path, md, tree_item}
var _balance: Dictionary = {}
var _order: Array[String] = []
var _history: Array[String] = []
var _current_id := ""
var _show_tech := false

var _tooltip_panel: PanelContainer
var _tooltip_label: Label


func _ready() -> void:
	_balance = Parser.load_balance()
	_build_tooltip()
	_scan_articles()
	article_tree.item_selected.connect(_on_tree_selected)
	content_view.meta_clicked.connect(_on_meta_clicked)
	content_view.meta_hover_started.connect(_on_meta_hover_started)
	content_view.meta_hover_ended.connect(_on_meta_hover_ended)
	back_button.pressed.connect(_on_back_pressed)
	close_button.pressed.connect(queue_free)
	back_button.disabled = true

	if not _order.is_empty():
		open_article(_order[0], false)


func _process(_delta: float) -> void:
	if _tooltip_panel and _tooltip_panel.visible:
		_position_tooltip(get_global_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			queue_free()
		elif event.keycode == KEY_T and event.ctrl_pressed and event.shift_pressed:
			get_viewport().set_input_as_handled()
			_toggle_tech_mode()


func _toggle_tech_mode() -> void:
	_show_tech = not _show_tech
	var prev_id := _current_id
	_scan_articles()
	if prev_id == BALANCE_ARTICLE_ID or _articles.has(prev_id):
		open_article(prev_id, false)
	elif not _order.is_empty():
		open_article(_order[0], false)


func _build_tooltip() -> void:
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.z_index = 50
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.08, 0.96)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.36, 0.56, 0.23, 1)
	sb.content_margin_left = 10
	sb.content_margin_top = 6
	sb.content_margin_right = 10
	sb.content_margin_bottom = 6
	_tooltip_panel.add_theme_stylebox_override("panel", sb)

	_tooltip_label = Label.new()
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_label.add_theme_font_override("font", preload("res://textures/font/BustlePixel.ttf"))
	_tooltip_label.add_theme_font_size_override("font_size", 17)
	_tooltip_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.86, 1))
	_tooltip_panel.add_child(_tooltip_label)
	add_child(_tooltip_panel)


func _show_var_tooltip(var_key: String) -> void:
	if not _balance.has(var_key):
		return
	var entry: Variant = _balance[var_key]
	var title := str(entry.get("label", var_key)) if entry is Dictionary else var_key
	var val := Parser.get_var_value(entry)
	_tooltip_label.text = "%s: %s" % [title, val]
	_tooltip_panel.reset_size()
	_tooltip_panel.visible = true
	_position_tooltip(get_global_mouse_position())


func _hide_tooltip() -> void:
	if _tooltip_panel:
		_tooltip_panel.visible = false


func _position_tooltip(mouse_pos: Vector2) -> void:
	if not _tooltip_panel:
		return
	var vp := get_viewport_rect().size
	var sz := _tooltip_panel.get_combined_minimum_size()
	_tooltip_panel.size = sz
	var pos := mouse_pos + Vector2(14, 16)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vp.x - sz.x - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, vp.y - sz.y - 8.0))
	_tooltip_panel.global_position = pos


func _get_category_title(cat_dir: String, fallback: String) -> String:
	var meta_path := cat_dir.path_join("_category.json")
	var file := FileAccess.open(meta_path, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary and parsed.has("title"):
			return str(parsed["title"])
	return fallback


func _scan_articles() -> void:
	_articles.clear()
	_order.clear()
	article_tree.clear()
	var root := article_tree.create_item()

	var dir := DirAccess.open(ALMANAC_DIR)
	if dir == null:
		return

	var folders: Array[String] = []
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			if not entry.begins_with("_") or (_show_tech and entry == TECH_DIR_NAME):
				folders.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	folders.sort()
	for folder in folders:
		var cat_path := ALMANAC_DIR.path_join(folder)
		var cat_title := _get_category_title(cat_path, folder)
		var cat_item := article_tree.create_item(root)
		cat_item.set_text(0, cat_title)
		cat_item.set_selectable(0, false)
		if folder == TECH_DIR_NAME:
			cat_item.set_custom_color(0, Color(0.75, 0.62, 0.25, 1))
		else:
			cat_item.set_custom_color(0, Color(0.36, 0.56, 0.23, 1))

		var sub := DirAccess.open(cat_path)
		if sub == null:
			continue
		var files: Array[String] = []
		sub.list_dir_begin()
		var fname := sub.get_next()
		while fname != "":
			if not sub.current_is_dir() and fname.ends_with(".md"):
				files.append(fname)
			fname = sub.get_next()
		sub.list_dir_end()
		files.sort()

		for f in files:
			var id := f.get_basename()
			var full_path := cat_path.path_join(f)
			var file := FileAccess.open(full_path, FileAccess.READ)
			if file == null:
				continue
			var md := file.get_as_text()
			var title: String = Parser.extract_title(md, id)
			var item := article_tree.create_item(cat_item)
			item.set_text(0, title)
			item.set_metadata(0, id)
			_articles[id] = {"title": title, "path": full_path, "md": md, "item": item}
			_order.append(id)


func open_article(id: String, record_history: bool = true, highlight_var: String = "") -> void:
	_hide_tooltip()
	if id.contains("/"):
		id = id.get_file().get_basename()
	if id != BALANCE_ARTICLE_ID and not _articles.has(id):
		return
	if record_history and _current_id != "" and _current_id != id:
		_history.append(_current_id)
	_current_id = id
	back_button.disabled = _history.is_empty()

	if _articles.has(id):
		var item: TreeItem = _articles[id]["item"]
		if item and article_tree.get_selected() != item:
			item.select(0)
	else:
		article_tree.deselect_all()

	if id == BALANCE_ARTICLE_ID:
		content_view.text = Parser.build_balance_table_bbcode(highlight_var)
	else:
		var md: String = _articles[id]["md"]
		content_view.text = Parser.to_bbcode(md)
	content_view.scroll_to_line(0)


func _on_tree_selected() -> void:
	var sel := article_tree.get_selected()
	if sel == null:
		return
	var meta: Variant = sel.get_metadata(0)
	if meta is String and meta != "":
		open_article(meta, true)


func _on_meta_hover_started(meta: Variant) -> void:
	var target := str(meta).strip_edges()
	if target.begins_with("var:"):
		_show_var_tooltip(target.substr(4))


func _on_meta_hover_ended(_meta: Variant) -> void:
	_hide_tooltip()


func _on_meta_clicked(meta: Variant) -> void:
	var target := str(meta).strip_edges()
	if target.begins_with("var:"):
		open_article(BALANCE_ARTICLE_ID, true, target.substr(4))
		return
	if target.ends_with(".md"):
		target = target.get_basename()
	open_article(target, true)


func _on_back_pressed() -> void:
	if _history.is_empty():
		return
	var prev: String = _history.pop_back()
	open_article(prev, false)
