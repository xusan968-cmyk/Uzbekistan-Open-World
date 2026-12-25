extends "res://game_first_person.gd"
## Shared hands/weapon pose, without city-specific camera gates or saved preferences.
func blocked() -> bool:
	return world.player.health<=0 or world.finished or world.panel.visible
func toggle() -> void:
	enabled=not enabled
	if not enabled: restore_avatar()
	world.show_notice(("Первое лицо" if enabled else "Третье лицо")+" · "+world.mode_controls.key_label("view")+" — сменить вид")
func consume_input(_event: InputEvent) -> bool:return false # Arena routes its own saved view binding.
