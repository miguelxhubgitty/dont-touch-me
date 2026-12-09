extends RefCounted
## Keeps tiredness independent of the interaction clock and its decay/reaction rules.

var timing = preload("res://scripts/companion_timing.gd").new()
var rng := RandomNumberGenerator.new()
var awake_seconds := 0.0
var nap_elapsed := 0.0
var wake_remaining := 0.0

func restart(interrupted := false) -> void:
	awake_seconds = timing.interrupted_awake_seconds if interrupted else timing.awake_periods[rng.randi_range(0, timing.awake_periods.size() - 1)]
	nap_elapsed = 0.0
	wake_remaining = 0.0

func advance(delta: float, asleep: bool) -> bool:
	if asleep:
		nap_elapsed += delta
		if nap_elapsed + 0.000001 < timing.nap_seconds:
			return false
		restart()
		wake_remaining = timing.wake_seconds
		return true
	if wake_remaining > 0.0:
		wake_remaining = maxf(0.0, wake_remaining - delta)
	else:
		awake_seconds -= delta
	return false

func drowsy() -> bool:
	return awake_seconds <= 0.0

func sleep_due(quiet_seconds: float) -> bool:
	return awake_seconds <= -timing.drowsy_seconds and quiet_seconds >= timing.quiet_before_sleep
