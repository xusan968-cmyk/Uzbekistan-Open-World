extends Translation
## Extends Control translation to HUD strings formatted at runtime.

var captions: Dictionary = {}
var templates: Dictionary = {}
var leading_values: Array = []
var recent: Dictionary = {}
var cyrillic := RegEx.create_from_string("[А-Яа-яЁё]")
var formatter := RegEx.create_from_string("%%|%[-+0-9.*]*[sdifxXcvo]")

func install(catalogue: Dictionary,language_index: int) -> void:
	for key: String in catalogue:
		var value: String = catalogue[key][language_index]
		captions[key] = value
		if key==value or not key.contains("%"): continue
		var slots := formatter.search_all(key)
		if slots.is_empty(): continue
		var prefix := key.substr(0,slots[0].get_start())
		var anchor := ""
		var cursor := 0
		var expression := "^"
		for slot in slots:
			var text := key.substr(cursor,slot.get_start()-cursor)
			if text.length()>anchor.length(): anchor = text
			expression += escape(text)
			var specifier := slot.get_string()
			if specifier=="%%": expression += "%"
			else: expression += "(.+?)" if specifier.ends_with("s") else "([+-]?[0-9]+(?:[.,][0-9]+)?)"
			cursor = slot.get_end()
		var ending := key.substr(cursor)
		if ending.length()>anchor.length(): anchor = ending
		if cyrillic.search(anchor)==null: continue
		var regex := RegEx.create_from_string(expression+escape(ending)+"$")
		var record := [regex,value,anchor]
		if prefix.strip_edges().is_empty():
			leading_values.append(record)
		else:
			var first := prefix.get_slice(" ",0)
			if not templates.has(first): templates[first] = []
			templates[first].append(record)

func escape(text: String) -> String:
	for token in ["\\",".","^","$","*","+","?","(",")","{","}","[","]","|"]:
		text = text.replace(token,"\\"+token)
	return text

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var source := String(src_message)
	if captions.has(source): return StringName(captions[source])
	if recent.has(source): return recent[source]
	if cyrillic.search(source)==null: return &""
	var value := formatted(source,templates.get(source.get_slice(" ",0),[]))
	if value.is_empty(): value = formatted(source,leading_values)
	if value.is_empty():
		for separator in [" · "," • "," — ","\n"]:
			if not source.contains(separator): continue
			var parts := source.split(separator)
			for i in parts.size():
				var localized := _get_message(StringName(parts[i]),&"")
				if not localized.is_empty(): parts[i] = String(localized)
			var combined: String = separator.join(parts)
			if combined!=source:
				value = combined
				break
	if recent.size()>=1600: recent.clear()
	var result := StringName(value)
	recent[source] = result
	return result

func formatted(source: String, patterns: Array) -> String:
	for record in patterns:
		if not source.contains(record[2]): continue
		var matched: RegExMatch = record[0].search(source)
		if matched==null: continue
		var values := matched.strings
		var translated: String = record[1]
		var parts := formatter.search_all(translated)
		var output := ""
		var cursor := 0
		var capture := 1
		for part in parts:
			output += translated.substr(cursor,part.get_start()-cursor)
			if part.get_string()=="%%": output += "%"
			elif capture<values.size():
				output += captions.get(values[capture],values[capture])
				capture += 1
			cursor = part.get_end()
		if capture==values.size(): return output+translated.substr(cursor)
	return ""
