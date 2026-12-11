extends Node3D

const CENA_PLAYER := preload("res://scenes/player.tscn")

@export var altura_spawn: float = 1.5
@export var distancia_spawn: float = 2.5


func _ready() -> void:
	if not multiplayer.is_server():
		return

	if not is_inside_tree():
		await tree_entered

	if not multiplayer.has_multiplayer_peer():
		return

	_spawnar_player(1)

	for peer_id in multiplayer.get_peers():
		_spawnar_player(peer_id)

	multiplayer.peer_connected.connect(_spawnar_player)
	multiplayer.peer_disconnected.connect(_remover_player)


func _spawnar_player(peer_id: int) -> void:
	if not is_inside_tree():
		return

	var nome_no := str(peer_id)
	if has_node(nome_no):
		return

	var player := CENA_PLAYER.instantiate()
	player.name = nome_no
	add_child(player, true)

	var offset_x := -distancia_spawn if peer_id == 1 else distancia_spawn
	player.global_position = Vector3(offset_x, altura_spawn, 0.0)


func _remover_player(peer_id: int) -> void:
	var no_player := get_node_or_null(str(peer_id))
	if no_player:
		no_player.queue_free()
