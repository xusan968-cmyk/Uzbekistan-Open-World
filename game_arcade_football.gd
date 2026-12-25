extends "res://game_football.gd"

func install_phone() -> void: pass
func room() -> bool: return lan!=null and lan.is_arcade()
func near_gate() -> bool: return true
func can_join(_peer: int) -> bool: return true
func save_to_menu() -> void: world.leave()
func sync_local() -> void:
	super.sync_local()
	world.overlay.show() # Shared city football hides city HUD layers; this one owns arena pause/results.

func request_leave() -> void:
	super.request_leave(); open_lobby()

func _physics_process(delta: float) -> void:
	if ui.panel.visible and not room(): return
	super._physics_process(delta)
