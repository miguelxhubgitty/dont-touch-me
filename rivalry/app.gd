extends "res://rivalry/three/duel.gd"
## Installed app entry. No debug drills, temporary save flags or lab imports.
const Policy := preload("res://scripts/privacy_policy_button.gd")

func _ready():
	checking = false
	practice_feints = false
	taunt_trial = false
	ProjectSettings.set_setting("rivalry/privacy",Policy.POLICY_URL)
	super._ready()
	if not OS.has_feature("web"): get_window().title = "Don't Touch Me · Alpha 0.2.0"
	if "--verify-player" in OS.get_cmdline_user_args() and SaveStore.duel_only and SaveStore.saving_enabled and record.warning.is_empty() and camera.current and mixed and not record.prefix.is_empty():
		print("DTM_DUEL_READY")
		print("DTM_PLAYER_READY")

func start_visit():
	pastime = Pastime.new()
	pastime.build(self,rig)
	if not SaveStore.duel_only or not SaveStore.saving_enabled:
		record.warning = "Profile unavailable · Practice only"
		return
	record.restore("user://rematch")
	opening = record.data.opening
	slow = record.data.slow
	muted = record.data.muted
