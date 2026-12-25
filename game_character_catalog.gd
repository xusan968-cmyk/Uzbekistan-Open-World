extends RefCounted
const MEN=["casual","hoodie","punk_jacket","business"]
const WOMEN=["woman_casual","woman_dress","punk","suit","worker"]
const MODELS=["casual","hoodie","punk_jacket","business","worker","suit","punk","woman_casual","woman_dress","swat","soldier"]
static var scenes: Dictionary={}
static var palettes: Dictionary={}
static func female(id: String) -> bool: return id in WOMEN or id=="soldier"
static func choose(role: String,female: bool,style: int) -> String:
	if role in MODELS: return role
	if role=="police": return "swat"
	if role=="military": return "soldier"
	var choices=WOMEN if female else MEN
	return choices[posmod(style,choices.size())]
static func scene(id: String) -> PackedScene:
	if not scenes.has(id): scenes[id]=load("res://assets/characters/"+id+".glb") as PackedScene
	return scenes[id]
static func palette(tint=Color.WHITE,strength=0.0) -> ShaderMaterial:
	var key=[tint,strength]
	if not palettes.has(key):
		var material=ShaderMaterial.new(); material.shader=preload("res://game_character_palette.gdshader")
		material.set_shader_parameter("cloth_tint",tint); material.set_shader_parameter("tint_strength",strength); palettes[key]=material
	return palettes[key]
