extends CharacterBody3D

# --- Referencias de arma, tiro e visuais do personagem ---
@onready var arma: Node3D = $Head/Camera3D/Arma
@onready var ponta: Marker3D = $Head/Camera3D/Arma/Ponta
@onready var fogo: MeshInstance3D = $Head/Camera3D/Arma/Ponta/Fogo
@onready var raycast: RayCast3D = $Head/Camera3D/RayCast3D
@onready var corpo: MeshInstance3D = $Corpo
@onready var nareba: MeshInstance3D = $Head/nareba
@onready var label_nome: Label3D = $NomePlayer

# --- Referencias de camera e interface (HUD) ---
@onready var head: Node3D = $Head
@onready var mira: Control = %Mira
@onready var camera: Camera3D = $Head/Camera3D
@onready var label_hp: Label = $LabelHP

# --- Parametros ajustaveis no Inspetor ---
@export var speed: float = 7.0
@export var jump_velocity: float = 5.5
@export var mouse_sensitivity: float = 0.0025
@export var max_hp: int = 100

# --- Controles touch celular ---
@onready var controles_touch: CanvasLayer = $ControlesTouch
var modo_touch: bool = false

# --- Estado de vida e respawn ---
var hp: int = 100
var posicao_inicial: Vector3
var _tween_hit: Tween

# --- Estado de mira (ADS) e gravidade ---
var pos_arma_normal := Vector3(0.25, -0.2, -0.4)
var pos_arma_mira := Vector3(0.0, -0.14, -0.32)
var mirando := false
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _enter_tree() -> void:
	# O nome do nó é o peer_id ("1", "123456", etc.), então ele vira o dono do controle
	set_multiplayer_authority(name.to_int())

func _ready() -> void:
	var sou_eu := is_multiplayer_authority()
	camera.current = sou_eu
	mira.visible = sou_eu
	label_hp.visible = sou_eu

	# Esconde corpo, nareba e o próprio nome para você mesmo
	corpo.visible = not sou_eu
	nareba.visible = not sou_eu
	label_nome.visible = not sou_eu

	if sou_eu:
		# Teste no PC: deixe `true`. Quando for pro celular, troque para:
		# modo_touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
		modo_touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

		if controles_touch:
			controles_touch.visible = modo_touch

		if not modo_touch:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

		# Define o spawn seguro acima do chão (Host na esquerda, Cliente na direita)
		var offset_x := -2.5 if name == "1" else 2.5
		global_position = Vector3(offset_x, 2.0, 0.0)
		posicao_inicial = global_position
		_atualizar_label_hp()
		label_nome.text = DadosRede.nome_jogador


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	var pode_agir := (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or modo_touch

	# Rotacao horizontal no corpo (Y) e vertical na cabeca (X) com limite de angulo
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))

	if event is InputEventScreenDrag and modo_touch:
		rotate_y(-event.relative.x * mouse_sensitivity * 1.5)
		head.rotate_x(-event.relative.y * mouse_sensitivity * 1.5)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))

	# Alterna entre mouse preso no jogo e cursor livre com ESC
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Dispara somente quando a acao "shoot" for acionada (teclado, clique com mouse preso ou BtnAtirar)
	if event.is_action_pressed("shoot") and pode_agir:
		atirar()


func _process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var pode_agir := (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or modo_touch

	# Verifica se o jogador esta segurando o botao de mirar
	mirando = Input.is_action_pressed("mirar") and pode_agir

	# Esconde a mira central durante o ADS
	mira.visible = not mirando

	# Suaviza o zoom da camera (FOV) e a posicao da arma
	var fov_alvo := 65.0 if mirando else 80.0
	camera.fov = lerp(camera.fov, fov_alvo, 12.0 * delta)

	var destino := pos_arma_mira if mirando else pos_arma_normal
	arma.position = arma.position.lerp(destino, 15.0 * delta)


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	# Aplica gravidade quando estiver no ar
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Executa o pulo se estiver no chao
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# Calcula o movimento horizontal com base na direcao para onde o player esta virado
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()


@rpc("any_peer", "call_local")
func receber_dano(quantidade: int) -> void:
	hp = max(hp - quantidade, 0)
	print("HP atual:", hp)
	_atualizar_label_hp()
	_efeito_hit_corpo()

	if hp <= 0:
		morrer_e_respawnar()


func _atualizar_label_hp() -> void:
	if label_hp:
		label_hp.text = "HP: " + str(hp)


func _efeito_hit_corpo() -> void:
	# Reinicia um Tween anterior caso leve varios tiros em seguida
	if _tween_hit and _tween_hit.is_valid():
		_tween_hit.kill()

	var escala_orig := Vector3.ONE
	corpo.scale = escala_orig * 1.12

	var mat := corpo.get_active_material(0)
	if mat is StandardMaterial3D:
		var cor_orig := (mat as StandardMaterial3D).albedo_color
		(mat as StandardMaterial3D).albedo_color = Color(1.0, 0.1, 0.1)
		_tween_hit = create_tween().set_parallel(true)
		_tween_hit.tween_property(corpo, "scale", escala_orig, 0.09)
		_tween_hit.tween_property(mat, "albedo_color", cor_orig, 0.09)
	else:
		_tween_hit = create_tween()
		_tween_hit.tween_property(corpo, "scale", escala_orig, 0.09)


func morrer_e_respawnar() -> void:
	# Reseta vida, velocidade e devolve o jogador para a posicao inicial
	print(label_nome.text, " foi eliminado!")
	hp = max_hp
	_atualizar_label_hp()
	if is_multiplayer_authority():
		velocity = Vector3.ZERO
		global_position = posicao_inicial


func atirar() -> void:
	# Exibe o flash de tiro na ponta da arma por 0.05s
	fogo.visible = true
	fogo.rotation.z = randf() * TAU
	get_tree().create_timer(0.05).timeout.connect(func(): fogo.visible = false)

	# Aplica recuo curto na arma a partir da posicao atual (mirando ou normal)
	var pos_base := pos_arma_mira if mirando else pos_arma_normal
	var rot_base := Vector3.ZERO
	arma.position = pos_base + Vector3(0.0, 0.0, 0.08)
	arma.rotation_degrees = Vector3(6.0, 0.0, 0.0)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(arma, "position", pos_base, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(arma, "rotation_degrees", rot_base, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# Atualiza o RayCast3D e verifica se atingiu algo (ignorando a si mesmo)
	raycast.force_raycast_update()
	var inicio := ponta.global_position
	var fim := raycast.to_global(raycast.target_position)

	if raycast.is_colliding():
		fim = raycast.get_collision_point()
		var alvo_acertado := raycast.get_collider()
		if alvo_acertado == self:
			return
		if alvo_acertado and alvo_acertado.has_method("receber_hit"):
			alvo_acertado.receber_hit.rpc()
		elif alvo_acertado and alvo_acertado.has_method("receber_dano"):
			alvo_acertado.receber_dano.rpc(25)

	# Cria o rastro visual do disparo
	_rpc_criar_rastro.rpc(inicio, fim)


@rpc("any_peer", "call_local")
func _rpc_criar_rastro(inicio: Vector3, fim: Vector3) -> void:
	criar_rastro(inicio, fim)


func criar_rastro(inicio: Vector3, fim: Vector3) -> void:
	var distancia := inicio.distance_to(fim)
	if distancia < 0.05:
		return

	var rastro := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.02, distancia)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.3)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat

	rastro.mesh = mesh
	get_tree().current_scene.add_child(rastro)

	# Posiciona no ponto medio entre inicio e fim e aponta para o impacto
	rastro.global_position = inicio.lerp(fim, 0.5)
	rastro.look_at(fim, Vector3.UP)

	# Remove o rastro apos 0.06s para nao acumular nos na cena
	get_tree().create_timer(0.06).timeout.connect(rastro.queue_free)
