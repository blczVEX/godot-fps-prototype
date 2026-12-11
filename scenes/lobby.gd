extends Control

# --- Referencias dos elementos da interface ---
@onready var input_ip: LineEdit = $VBoxContainer/InputIP
@onready var input_porta: LineEdit = $VBoxContainer/InputPorta
@onready var botao_host: Button = $VBoxContainer/BotaoHost
@onready var botao_entrar: Button = $VBoxContainer/BotaoEntrar
@onready var label_status: Label = $VBoxContainer/LabelStatus

# --- Caminho da cena da arena (troque para arena.tscn se renomear depois) ---
const CENA_ARENA := "res://scenes/teste.tscn"


func _ready() -> void:
	# Garante que o mouse esteja livre para clicar nos botoes do menu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Conecta os cliques dos botoes as funcoes deste script
	botao_host.pressed.connect(_ao_clicar_host)
	botao_entrar.pressed.connect(_ao_clicar_entrar)

	# Conecta os sinais nativos de rede da Godot para saber quando conectou ou falhou
	multiplayer.connected_to_server.connect(_ao_conectar_no_servidor)
	multiplayer.connection_failed.connect(_ao_falhar_conexao)


func _ao_clicar_host() -> void:
	var porta := int(input_porta.text)
	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_server(porta)

	if erro != OK:
		label_status.text = "Erro ao criar sala (porta em uso?)"
		return

	# Define este PC/celular como o servidor (Host) e abre a arena
	multiplayer.multiplayer_peer = peer
	label_status.text = "Sala criada! Entrando..."
	get_tree().change_scene_to_file(CENA_ARENA)


func _ao_clicar_entrar() -> void:
	var ip := input_ip.text.strip_edges()
	var porta := int(input_porta.text)

	if ip.is_empty():
		label_status.text = "Digite o IP do host"
		return

	var peer := ENetMultiplayerPeer.new()
	var erro := peer.create_client(ip, porta)

	if erro != OK:
		label_status.text = "IP ou porta invalidos"
		return

	# Inicia a tentativa de conexao e aguarda o sinal connected_to_server
	multiplayer.multiplayer_peer = peer
	label_status.text = "Conectando a " + ip + "..."


func _ao_conectar_no_servidor() -> void:
	# Assim que o cliente confirmar conexao com o Host, troca para a arena
	label_status.text = "Conectado! Entrando..."
	get_tree().change_scene_to_file(CENA_ARENA)


func _ao_falhar_conexao() -> void:
	# Limpa o peer e avisa o jogador se nao conseguir achar o Host
	multiplayer.multiplayer_peer = null
	label_status.text = "Falha ao conectar no host"
