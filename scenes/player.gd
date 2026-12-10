extends CharacterBody3D

@onready var arma: Node3D = $Head/Camera3D/Arma
@onready var ponta: Marker3D = $Head/Camera3D/Arma/Ponta
@onready var fogo: MeshInstance3D = $Head/Camera3D/Arma/Ponta/Fogo
@onready var raycast: RayCast3D = $Head/Camera3D/RayCast3D
@export var speed: float = 7.0
@export var jump_velocity: float = 5.5
@export var mouse_sensitivity: float = 0.0025

@onready var head: Node3D = $Head
@onready var mira: Control = %Mira
@onready var camera: Camera3D = $Head/Camera3D

var pos_arma_normal := Vector3(0.25, -0.2, -0.4)
var pos_arma_mira := Vector3(0.0, -0.14, -0.32) # Centralizada na frente do rosto
var mirando := false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("shoot") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		atirar()
func _process(delta: float) -> void:
	mirando = Input.is_action_pressed("mirar") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	
	# Esconde o crosshair quando mira e mostra quando solta
	mira.visible = not mirando
	
	# Aproxima levemente o zoom da câmera (FOV) ao mirar
	var fov_alvo := 65.0 if mirando else 80.0
	camera.fov = lerp(camera.fov, fov_alvo, 12.0 * delta)
	
	# Move a arma suavemente entre o quadril e o centro
	var destino := pos_arma_mira if mirando else pos_arma_normal
	arma.position = arma.position.lerp(destino, 15.0 * delta)
	
func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()

func atirar() -> void:
	# 1. Pisca o fogo na ponta com uma rotação aleatória
	fogo.visible = true
	fogo.rotation.z = randf() * TAU
	get_tree().create_timer(0.05).timeout.connect(func(): fogo.visible = false)

	# 1.5. Recuo curto da arma (respeitando se está mirando ou não)
	var pos_base := pos_arma_mira if mirando else pos_arma_normal
	var rot_base := Vector3.ZERO
	arma.position = pos_base + Vector3(0.0, 0.0, 0.08)
	arma.rotation_degrees = Vector3(6.0, 0.0, 0.0)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(arma, "position", pos_base, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(arma, "rotation_degrees", rot_base, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Calcula onde o tiro bateu
	raycast.force_raycast_update()
	var inicio := ponta.global_position
	var fim := raycast.to_global(raycast.target_position)

	if raycast.is_colliding():
		fim = raycast.get_collision_point()
		var alvo_acertado := raycast.get_collider()
		print("Acertou: ", alvo_acertado.name)
		if alvo_acertado and alvo_acertado.has_method("receber_hit"):
			alvo_acertado.receber_hit()

	# 3. Cria o rastro do tiro
	criar_rastro(inicio, fim)

func criar_rastro(inicio: Vector3, fim: Vector3) -> void:
	var distancia := inicio.distance_to(fim)
	if distancia < 0.05:
		return

	var rastro := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.02, 0.02, distancia)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.3) # Amarelo claro
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat

	rastro.mesh = mesh
	get_tree().current_scene.add_child(rastro)

	# Posiciona no meio do caminho e aponta para o alvo
	rastro.global_position = inicio.lerp(fim, 0.5)
	rastro.look_at(fim, Vector3.UP)

	# Apaga o rastro depois de 0.06 segundos
	get_tree().create_timer(0.06).timeout.connect(rastro.queue_free)
