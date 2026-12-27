extends "res://three/duel.gd"
## Disposable drill. Use the same throw, gestures and body opening as the duel.
func start_visit():
	practice_return = true

func check_script() -> String:
	return "res://three/check_fort.gd"
