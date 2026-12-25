extends Node
func _ready() -> void:
	get_node("/root/FfcLoading").open.call_deferred("res://game_menu.tscn")
