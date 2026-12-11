extends CSGBox3D

@export var cor_hit: Color = Color(1.0, 0.1, 0.1)
@export var duracao_hit: float = 0.9
@export var escala_pulso: float = 1.12

var _cor_original: Color
var _escala_original: Vector3
var _tween_hit: Tween

func _ready() -> void:
	_escala_original = scale

	# Duplica o material para não afetar outros CSGBox que usem o mesmo recurso
	if material is StandardMaterial3D:
		material = (material as StandardMaterial3D).duplicate()
		_cor_original = (material as StandardMaterial3D).albedo_color

@rpc("any_peer", "call_local")
func receber_hit() -> void:
	if _tween_hit and _tween_hit.is_valid():
		_tween_hit.kill()

	# Dá uma pulsada pra fora e volta
	scale = _escala_original * escala_pulso

	# Fica avermelhado e volta para a cor original
	if material is StandardMaterial3D:
		(material as StandardMaterial3D).albedo_color = cor_hit

	_tween_hit = create_tween().set_parallel(true)
	_tween_hit.tween_property(self, "scale", _escala_original, duracao_hit)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if material is StandardMaterial3D:
		_tween_hit.tween_property(material, "albedo_color", _cor_original, duracao_hit)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
