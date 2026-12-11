extends RefCounted
## Keeps tiredness independent of the interaction clock and its decay/reaction rules.

## Awake time a voluntary invitation needs, so it never runs into drowsiness: the blob stops offering
## this long before it would grow sleepy.
const INVITE_LEAD := 18.0

var timing = preload("res://scripts/companion_timing.gd").new()
var rng := RandomNumberGenerator.new()
var awake_seconds := 0.0
var nap_elapsed := 0.0
var wake_remaining := 0.0

func restart(interrupted := false) -> void:
	awake_seconds = timing.interrupted_awake_seconds if interrupted else timing.awake_periods[rng.randi_range(0, timing.awake_periods.size() - 1)]
	nap_elapsed = 0.0
	wake_remaining = 0.0

## `hold` pauses the countdown while an accepted interaction finishes; naps and waking are unaffected.
func advance(delta: float, asleep: bool, hold := false) -> bool:
	if asleep:
		nap_elapsed += delta
		if nap_elapsed + 0.000001 < timing.nap_seconds:
			return false
		restart()
		wake_remaining = timing.wake_seconds
		return true
	if wake_remaining > 0.0:
		wake_remaining = maxf(0.0, wake_remaining - delta)
	elif not hold:
		awake_seconds -= delta
	return false

## Close enough to drowsiness that the blob makes no new invitations of its own.
func near_sleep() -> bool:
	return awake_seconds < INVITE_LEAD

func drowsy() -> bool:
	return awake_seconds <= 0.0

func sleep_due(quiet_seconds: float) -> bool:
	return awake_seconds <= -timing.drowsy_seconds and quiet_seconds >= timing.quiet_before_sleep
