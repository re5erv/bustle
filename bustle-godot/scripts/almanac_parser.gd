class_name AlmanacParser
extends RefCounted
## Конвертер Markdown-статей Альманаха (.md) в BBCode для RichTextLabel.
## Делает переменные {{key}} из res://almanac/balance.json кликабельными ссылками var:key без подчёркивания.

const BALANCE_PATH := "res://almanac/balance.json"


static func load_balance() -> Dictionary:
	var file := FileAccess.open(BALANCE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


static func get_var_value(entry: Variant) -> String:
	if entry is Dictionary:
		return str(entry.get("value", ""))
	return str(entry)


static func apply_variables(md: String, vars: Dictionary) -> String:
	if vars.is_empty():
		return md
	var res := md
	for key in vars.keys():
		var k := str(key)
		var val := get_var_value(vars[key])
		var token := "[url=var:%s][color=#7aa85c]%s[/color][/url]" % [k, val]
		res = res.replace("{{" + k + "}}", token)
	return res


static func build_balance_table_bbcode(highlight_key: String = "") -> String:
	var vars := load_balance()
	var out: Array[String] = []
	out.append("[font_size=26][color=#5b8c3a]Сводная таблица параметров[/color][/font_size]")
	out.append("[color=#909090]  | Все базовые значения характеристик и механик.[/color]\n")
	out.append("[font_size=17][table=3]")
	out.append("[cell bg=#1c2418][color=#5d8f3c]  Категория  [/color][/cell][cell bg=#1c2418][color=#5d8f3c]  Параметр  [/color][/cell][cell bg=#1c2418][color=#5d8f3c]  Значение  [/color][/cell]")
	var idx := 0
	for key in vars.keys():
		var k := str(key)
		var entry: Variant = vars[key]
		var val := get_var_value(entry)
		var label := str(entry.get("label", k)) if entry is Dictionary else k
		var group := str(entry.get("group", "Общее")) if entry is Dictionary else "Общее"
		var is_hl := (k == highlight_key)
		var bg := "#24331c" if is_hl else ("#121212" if idx % 2 == 0 else "#171717")
		var col := "#b8e099" if is_hl else "#d4d4d4"
		var prefix := "> " if is_hl else ""
		out.append("[cell bg=%s][color=#888888]  %s  [/color][/cell][cell bg=%s][color=%s]  %s%s  [/color][/cell][cell bg=%s][color=#7aa85c]  %s  [/color][/cell]" % [bg, group, bg, col, prefix, label, bg, val])
		idx += 1
	out.append("[/table][/font_size]")
	return "\n".join(out)

static func to_bbcode(md: String) -> String:
	var resolved := apply_variables(md, load_balance())
	var lines := resolved.split("\n")
	var out: Array[String] = []
	var i := 0
	while i < lines.size():
		var line := lines[i].strip_edges(false, true)
		var trimmed := line.strip_edges()

		if trimmed == "---" or trimmed == "***":
			out.append("[color=#333333]────────────────────────────────────────[/color]")
			i += 1
			continue

		if trimmed.begins_with("### "):
			out.append("\n[font_size=21][color=#528034]%s[/color][/font_size]" % _inline(trimmed.substr(4)))
			i += 1
			continue
		if trimmed.begins_with("## "):
			out.append("\n[font_size=24][color=#48732c]%s[/color][/font_size]" % _inline(trimmed.substr(3)))
			i += 1
			continue
		if trimmed.begins_with("# "):
			out.append("[font_size=30][color=#5b8c3a]%s[/color][/font_size]" % _inline(trimmed.substr(2)))
			i += 1
			continue

		if trimmed.begins_with("> "):
			out.append("[color=#909090]  | %s[/color]" % _inline(trimmed.substr(2)))
			i += 1
			continue

		if trimmed.begins_with("|") and i + 1 < lines.size() and _is_table_sep(lines[i + 1]):
			var table_lines: Array[String] = []
			while i < lines.size() and lines[i].strip_edges().begins_with("|"):
				table_lines.append(lines[i].strip_edges())
				i += 1
			out.append(_parse_table(table_lines))
			continue

		if trimmed.begins_with("- ") or trimmed.begins_with("* "):
			out.append("  [color=#666666]•[/color] %s" % _inline(trimmed.substr(2)))
			i += 1
			continue

		out.append(_inline(line))
		i += 1

	return "\n".join(out)


static func extract_title(md: String, fallback: String) -> String:
	for raw in md.split("\n"):
		var t := raw.strip_edges()
		if t.begins_with("# "):
			return t.substr(2).strip_edges()
	return fallback


static func _is_table_sep(line: String) -> bool:
	var t := line.strip_edges()
	if not t.begins_with("|"):
		return false
	var inner := t.replace("|", "").replace("-", "").replace(":", "").strip_edges()
	return inner.is_empty() and t.contains("-")


static func _split_row(row: String) -> Array[String]:
	var t := row.strip_edges()
	if t.begins_with("|"):
		t = t.substr(1)
	if t.ends_with("|"):
		t = t.substr(0, t.length() - 1)
	var cells: Array[String] = []
	for part in t.split("|"):
		cells.append(part.strip_edges())
	return cells


static func _parse_table(rows: Array[String]) -> String:
	if rows.size() < 2:
		return ""
	var headers := _split_row(rows[0])
	var cols := headers.size()
	var bb := "\n[font_size=17][table=%d]\n" % cols
	for h in headers:
		bb += "[cell bg=#1c2418][color=#5d8f3c]  %s  [/color][/cell]" % _inline(h)
	bb += "\n"
	for r in range(2, rows.size()):
		var cells := _split_row(rows[r])
		var bg := "#121212" if r % 2 == 0 else "#171717"
		for c in range(cols):
			var val := cells[c] if c < cells.size() else ""
			bb += "[cell bg=%s]  %s  [/cell]" % [bg, _inline(val)]
		bb += "\n"
	bb += "[/table][/font_size]\n"
	return bb


static func _inline(text: String) -> String:
	var res := text
	var rx_wiki := RegEx.new()
	rx_wiki.compile("\\[\\[([^\\]|]+)(?:\\|([^\\]]+))?\\]\\]")
	var matches := rx_wiki.search_all(res)
	for idx in range(matches.size() - 1, -1, -1):
		var m := matches[idx]
		var target := m.get_string(1).strip_edges()
		var label := m.get_string(2).strip_edges() if m.get_string(2) != "" else target
		var link := "[url=%s][color=#5d8f3c][u]%s[/u][/color][/url]" % [target, label]
		res = res.substr(0, m.get_start()) + link + res.substr(m.get_end())

	var rx_bold := RegEx.new()
	rx_bold.compile("\\*\\*(.+?)\\*\\*")
	res = rx_bold.sub(res, "[color=#ececec]$1[/color]", true)

	var rx_code := RegEx.new()
	rx_code.compile("`([^`]+)`")
	res = rx_code.sub(res, "$1", true)
	return res
