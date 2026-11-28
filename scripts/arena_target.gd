extends Area2D

signal destroyed(clone_number: int)

var armed := false


func hit_by_shot(clone_number: int = 0) -> void:
	if not armed:
		return
	armed = false
	destroyed.emit(clone_number)
