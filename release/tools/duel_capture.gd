extends "res://rivalry/three/duel.gd"
## Store staging only. Use the shipping camera, actor, cues, reactions and HUD.
## No profile reads, writes, debug controls or touch indicators in these frames.

func start_visit():
	pastime = Pastime.new()
	pastime.build(self, rig)
	muted = true

func freeze_at(situation: String) -> void:
	set_process(false)
	set_process_input(false)
	layout()
	if situation == "05-one-poke":
		step(4.5)
	else:
		press(screen / 2)
		step(1.26)
		boxing = situation == "02-jab"
		ranged = situation == "03-balloon"
		plan = {"easy": false, "cuts": [gloves.JAB if boxing else 4], "guard": 0, "hop": -1, "answer": 0}
		if ranged:
			shot.begin(self, 1)
		else:
			brace()
		step(wind)
		# Read the glove and balloon before either covers his face.
		var frames := 36 if ranged else 21 if boxing else 39
		for frame in frames:
			step(1.0 / 60.0)
		if situation == "04-parry":
			var middle: Vector2 = steel.edge[0].lerp(steel.edge[1], 0.54)
			var normal: Vector2 = steel.edge[0].direction_to(steel.edge[1]).orthogonal() * 45 * unit
			press(middle - normal)
			drag(middle + normal)
			step(0.072)
		var expected := "block" if situation == "04-parry" else "cut"
		if mode != expected:
			push_error("Could not reach the requested duel pose " + situation)
	pose()
	room.place(self)
	hud.queue_redraw()
