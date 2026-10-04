extends Node

var scores: Dictionary = {}   # peer_id -> int
var max_rounds: int = 3

signal score_changed(scores: Dictionary)

func add_win(peer_id: int) -> bool:
	scores[peer_id] = scores.get(peer_id, 0) + 1
	score_changed.emit(scores)
	return scores[peer_id] >= max_rounds

func get_score(peer_id: int) -> int:
	return scores.get(peer_id, 0)

func reset():
	scores.clear()
	score_changed.emit(scores)
