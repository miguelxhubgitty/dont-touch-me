extends RefCounted
## Native Alpha packs verified takes. Web and ordinary exports use the public cues.
const PUBLIC := {
	"book":"box_lower", "touch":"tap_success", "equip":"box_raise", "step":"jump_land",
	"slice":"slide", "jab":"slide", "bait":"slide", "thud":"jump_land",
	"parry":"jump_land", "perfect":"sign_settle", "mitt":"squish", "cover":"box_raise",
	"toss":"slide", "bat":"jump_land", "water":"squish", "glass":"squish",
	"drip":"tap_success", "duck":"sign_raise", "stamp":"sign_settle",
	"prize":"game_start", "wind":"sign_settle"
}
const SOFT := ["drip","cover","equip","bat","touch","stamp","bait","wind"]
var samples := {}
var cursor := {}
var tail := AudioStreamPlayer.new()

func build(host):
	host.add_child(tail)
	if OS.has_feature("web"): return
	if OS.has_feature("dtm_alpha") or ProjectSettings.get_setting("rivalry/candidate",false):
		for key in PUBLIC:
			var bank: Array[AudioStreamWAV] = []
			for i in 9:
				var file := "res://duel_audio/%s-%d.wav"%[key,i]
				if not ResourceLoader.exists(file): break
				bank.append(load(file))
			if bank.is_empty(): push_error("Missing packaged action "+key)
			else: samples[key] = bank
		if samples.size() == PUBLIC.size(): print("DTM_DUEL_AUDIO_READY ",samples.size())
		return
	if not OS.has_feature("editor"): return
	var base := OS.get_environment("DTM_RIVALRY_SFX")
	if base.is_empty(): return
	var info := base.path_join("takes.json")
	if not FileAccess.file_exists(info): return
	var receipt = JSON.parse_string(FileAccess.get_file_as_string(info))
	if not receipt is Dictionary: return
	for key in PUBLIC:
		var hashes = receipt.get(key)
		if not hashes is Array or hashes.size()>9: continue
		var takes: Array[AudioStreamWAV] = []
		for i in hashes.size():
			var path := base.path_join("%s-%d.wav" % [key,i])
			if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=hashes[i]: continue
			var clip := AudioStreamWAV.load_from_file(path)
			if clip: takes.append(clip)
		if not takes.is_empty(): samples[key] = takes
	print("Rivalry desktop effects: ",samples.size()," / ",PUBLIC.size()," actions")

func stop(host):
	host.voice.stop()
	tail.stop()

func play(host,key: String,pitch: float):
	if host.muted: return
	# Release a short detail on a second voice so it never steals the
	# preparation / impact, especially the drip at the end of a splash.
	var channel: AudioStreamPlayer = tail if key in ["drip","stamp","step","book","wind"] else host.voice
	if samples.has(key):
		var i: int = cursor.get(key,0)
		channel.stream = samples[key][i]
		cursor[key] = (i+1)%samples[key].size()
		channel.pitch_scale = clampf(pitch,0.81,1.17)
		channel.volume_db = -10 if key in SOFT else -7
	else:
		channel.stream = fallback(PUBLIC.get(key,key))
		channel.pitch_scale = pitch
		channel.volume_db = -12 if key in SOFT else -9
	channel.play()

static func fallback(sound: String) -> AudioStream:
	var path := "res://"+sound+".wav"
	if ResourceLoader.exists(path): return load(path)
	var group := "user" if sound in ["tap_success","tap_miss","game_start"] else "character"
	path = "res://audio/candidate_sfx/"+group+"/"+sound+".wav"
	if not ResourceLoader.exists(path): path = "res://audio/candidate_sfx/character/box_raise.wav"
	return load(path)
