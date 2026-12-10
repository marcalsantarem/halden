class_name Checkpoint
extends Node2D
## Checkpoint automático (GDD 5, decisão 22): ao entrar na área, a sala salva o estado
## (TestRoom.save_checkpoint). Vale uma vez até a sala voltar a um estado anterior a ele.

## Tamanho da área (px), centrada no nó.
@export var size := Vector2(48, 48)
## Nome do checkpoint no salvamento; vazio usa o nome do nó.
@export var id: StringName = &""

var reached := false


func _ready() -> void:
	add_to_group(&"checkpoints")


func get_id() -> StringName:
	return id if id != &"" else StringName(name)


## O ponto (global) está dentro da área.
func contains(point: Vector2) -> bool:
	var pos := global_position if is_inside_tree() else position
	return Rect2(pos - size * 0.5, size).has_point(point)
