class_name Wiki
## In-app wiki: Markdown pages under res://wiki, shown as BBCode.
## Era pages are linked from Eras.LIST[].wiki; design decisions live in decisions.md.


static func pages() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{title = "Design decisions", path = "res://wiki/decisions.md"},
		{title = "How the generator works", path = "res://wiki/generator.md"},
	]
	for e in Eras.LIST:
		out.append({title = "Era: " + e.name, path = "res://wiki/" + e.wiki})
	return out


static func load_page(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "# Missing page\n\n`%s` does not exist yet." % path
	return FileAccess.get_file_as_string(path)


static func to_bbcode(md: String) -> String:
	var out := PackedStringArray()
	var bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	var italic := RegEx.create_from_string("(?<![*\\w])\\*(?!\\s)(.+?)\\*(?!\\w)")
	var code := RegEx.create_from_string("`([^`]+)`")
	for raw in md.split("\n"):
		var line := raw.replace("[", "[lb]")
		line = code.sub(line, "[code]$1[/code]", true)
		line = bold.sub(line, "[b]$1[/b]", true)
		line = italic.sub(line, "[i]$1[/i]", true)
		if line.begins_with("### "):
			line = "[b]%s[/b]" % line.substr(4)
		elif line.begins_with("## "):
			line = "\n[font_size=16][b]%s[/b][/font_size]" % line.substr(3)
		elif line.begins_with("# "):
			line = "[font_size=20][b]%s[/b][/font_size]" % line.substr(2)
		elif line.begins_with("- "):
			line = "  • " + line.substr(2)
		elif line.begins_with("  - "):
			line = "      ◦ " + line.substr(4)
		out.append(line)
	return "\n".join(out)
