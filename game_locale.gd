extends Node

signal language_changed(language: String)

const Messages = preload("res://game_localized_messages.gd")
const LANGUAGES := ["ru","en","uz"]
const NAMES := ["Русский","English","Oʻzbekcha"]
const PREFS := "user://ffc_language.cfg"
const CATALOGUE := "res://assets/locale/translations.json"
var language := "ru"
var dictionaries: Dictionary = {}
var active_dictionary: Translation

func bind_picker(picker: OptionButton) -> void:
	picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for title: String in NAMES: picker.add_item(title)
	picker.select(LANGUAGES.find(language))
	picker.item_selected.connect(func(index: int):
		if select(LANGUAGES[index])!=OK: picker.select(LANGUAGES.find(language)))
	var refresh := func(value: String): picker.select(LANGUAGES.find(value))
	language_changed.connect(refresh)
	picker.tree_exited.connect(func(): language_changed.disconnect(refresh),CONNECT_ONE_SHOT)

func _ready() -> void:
	var original := ThemeDB.fallback_font
	var fallback := load("res://assets/fonts/NotoSans.ttf") as Font
	if original!=null and fallback!=null:
		var typeface := FontVariation.new()
		typeface.base_font = original
		typeface.fallbacks = [fallback]
		ThemeDB.fallback_font = typeface
	var prefs := ConfigFile.new()
	if prefs.load(PREFS)==OK:
		var selected := str(prefs.get_value("interface","language","ru"))
		if selected in LANGUAGES:
			language = selected
	activate()

func select(value: String) -> Error:
	if value not in LANGUAGES: return ERR_INVALID_PARAMETER
	if value==language: return OK
	var prefs := ConfigFile.new()
	prefs.set_value("interface","language",value)
	var error := prefs.save(PREFS+".tmp")
	if error==OK: error = DirAccess.rename_absolute(PREFS+".tmp",PREFS)
	if error!=OK: return error
	language = value
	activate()
	language_changed.emit(language)
	return OK

func activate() -> void:
	remove_active_dictionary()
	if language!="ru" and not dictionaries.has(language):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
		if data is Dictionary:
			var dictionary := Messages.new()
			dictionary.locale = language
			dictionary.install(data,LANGUAGES.find(language)-1)
			dictionaries[language] = dictionary
	if dictionaries.has(language):
		active_dictionary = dictionaries[language]
		TranslationServer.add_translation(active_dictionary)
	TranslationServer.set_locale(language)

func _exit_tree() -> void:
	remove_active_dictionary()
	dictionaries.clear()

func remove_active_dictionary() -> void:
	if active_dictionary!=null:
		TranslationServer.remove_translation(active_dictionary)
		active_dictionary = null
