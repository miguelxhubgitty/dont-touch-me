extends Resource
## Starting values for the isolated M2 playtest. All durations are room seconds.

@export var awake_periods := PackedFloat64Array([72.0, 81.0, 90.0])
@export var drowsy_seconds := 9.0
@export var quiet_before_sleep := 9.0
@export var nap_seconds := 18.0
@export var wake_seconds := 0.9
@export var interrupted_awake_seconds := 36.0
@export var first_offer_at := 18.0
@export var offer_seconds := 9.0
@export var after_decline := 54.0
@export var after_duet := 45.0
@export var ask_cooldown := 9.0
@export var beat_seconds := 0.9
@export var reply_grace := 0.36
@export var handoff_seconds := 0.9
@export var acknowledgement_seconds := 0.9
