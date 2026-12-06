extends CharacterBody2D

# ==============================================================================
# CONSTANTES
# ==============================================================================
const velocidadeMovimento: float = 300.0
const forcaPulo: float = -600.0
const forcaKnockback: float = 350.0
const limiteQuedaY: float = 1000.0
const velocidadeNado: float = 180.0
const ASSISTENTE_PLATAFORMA_SCRIPT := preload("res://scripts/assistente_plataforma.gd")

# ==============================================================================
# REFERÊNCIAS DE NÓS
# ==============================================================================
@onready var hudNomeFase: Label = $HUD/NomeFaseLabel
@onready var hudVidas: Label = $HUD/VidasLabel
@onready var animSprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitboxAtaque: CollisionShape2D = $AtaqueFolha/CollisionShape2D
@onready var animFolha: AnimatedSprite2D = $AtaqueFolha/folha
@onready var camera: Camera2D = $Camera2D

# ==============================================================================
# VARIÁVEIS DE ESTADO GERAL
# ==============================================================================
@export var nomeFase: String = "A Floresta"

var tempoProximoPasso: float = 0.0
var intervaloPasso: float = 0.35 # Intervalo em segundos entre cada som de passo
var reprodutorPassos: AudioStreamPlayer = null

var estavaNoAr: bool = false
var estaPousando: bool = false
var estaAtacando: bool = false
var estaTomandoDano: bool = false
var estaInvulneravel: bool = false
var posicaoNascimento: Vector2 = Vector2.ZERO
var sistemaVidaAtivo: bool = true
var assistentePlataforma: AssistentePlataforma = null

# ==============================================================================
# VARIÁVEIS DE ESTADO (LAGO E NADO)
# ==============================================================================
var estaNadando: bool = false
var tempoNado: float = 0.0

enum Item { NENHUM, SACO_LIXO, RACAO_PEIXE }
var itemEquipado: Item = Item.NENHUM

signal itemAlterado(novoItem: Item)

# ==============================================================================
# FUNÇÕES PRINCIPAIS
# ==============================================================================
func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 8.0
	floor_constant_speed = true
	assistentePlataforma = ASSISTENTE_PLATAFORMA_SCRIPT.new()
	assistentePlataforma.name = "AssistentePlataforma"
	add_child(assistentePlataforma)
	sistemaVidaAtivo = not _estaNaFaseDoLago()
	_configurarInterface()
	
	# Cria o reprodutor dedicado para sons de passos
	reprodutorPassos = AudioStreamPlayer.new()
	reprodutorPassos.volume_db = -42.0
	add_child(reprodutorPassos)
	
	if animSprite and not animSprite.animation_finished.is_connected(_aoTerminarAnimacaoSprite):
		animSprite.animation_finished.connect(_aoTerminarAnimacaoSprite)
	
	if camera:
		var nomeCena = get_tree().current_scene.name
		if nomeCena == "Fase_Lago" or nomeCena == "Node2D":
			camera.limit_bottom = 721
			camera.limit_top = -483
			camera.limit_right = 5202
			camera.limit_left = -4
		elif nomeCena == "VillageWorld":
			camera.limit_left = 10
			camera.limit_right = 100000
			camera.limit_top = -3000
			camera.limit_bottom = 200
		elif nomeCena == "floresta":
			camera.limit_left = 4000
			camera.limit_top = -1000
			camera.limit_right = -200
			camera.limit_bottom = 2500
		elif nomeCena == "Caverna":
			camera.limit_left = -150
			camera.limit_top = -500
			camera.limit_right = 2100
			camera.limit_bottom = 450
		else:
			camera.limit_left = -10000000
			camera.limit_top = -10000000
			camera.limit_right = 10000000
			camera.limit_bottom = 10000000

	var hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("_on_player_item_changed"):
		itemAlterado.connect(hud._on_player_item_changed)
		itemAlterado.emit(itemEquipado)

func _estaNaFaseDoLago() -> bool:
	var cenaAtual := get_tree().current_scene
	return cenaAtual != null and cenaAtual.name == "Fase_Lago"

func possuiSistemaDeVida() -> bool:
	return sistemaVidaAtivo

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			itemEquipado = Item.SACO_LIXO
			itemAlterado.emit(itemEquipado)
		elif event.keycode == KEY_2:
			itemEquipado = Item.RACAO_PEIXE
			itemAlterado.emit(itemEquipado)

func _physics_process(delta: float) -> void:
	if estaNadando:
		_processarNado(delta)
	else:
		_processarTerra(delta)

	move_and_slide()
	_verificarLimitesDoMapa()

# ==============================================================================
# LÓGICA DE TERRA E MOVIMENTAÇÃO PADRÃO
# ==============================================================================
func _processarTerra(delta: float) -> void:
	modulate = Color.WHITE
	rotation = lerp_angle(rotation, 0.0, 0.2)
	tempoNado = 0.0
	
	if estaTomandoDano:
		_pararSomDePasso()
		return
	
	if assistentePlataforma:
		assistentePlataforma.atualizar(delta, is_on_floor())
	
	_aplicarGravidade(delta)
	_processarEntradasDeAcao()
	
	var direcao := Input.get_axis("ui_left", "ui_right")
	if direcao != 0:
		_virarPersonagem(direcao)
		velocity.x = direcao * velocidadeMovimento
		
		# Lógica de passos ao caminhar no chão
		if _estaVisualmenteNoChao():
			tempoProximoPasso -= delta
			if tempoProximoPasso <= 0.0:
				_tocarSomDePasso()
				tempoProximoPasso = intervaloPasso
		else:
			_pararSomDePasso()
	else:
		velocity.x = move_toward(velocity.x, 0, velocidadeMovimento)
		tempoProximoPasso = 0.0
		_pararSomDePasso()
		
	_atualizarAnimacoes()

func _aplicarGravidade(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

func _tocarSomDePasso() -> void:
	if not reprodutorPassos:
		return
	
	var nomeCena := ""
	var cenaAtual = get_tree().current_scene
	if cenaAtual:
		nomeCena = cenaAtual.name
	
	# Escolhe o som baseado no nome real da cena
	var som: AudioStream = null
	match nomeCena:
		"Caverna":
			som = AudioManager.sonsCarregados.get("andarPedra")
		_:
			som = AudioManager.sonsCarregados.get("andarGrama")
	
	if som:
		reprodutorPassos.stream = som
		reprodutorPassos.pitch_scale = randf_range(0.85, 1.15)
		reprodutorPassos.play()

func _pararSomDePasso() -> void:
	if reprodutorPassos and reprodutorPassos.playing:
		reprodutorPassos.stop()

func _virarPersonagem(direcao: float) -> void:
	if direcao < 0:
		animSprite.flip_h = true
		if has_node("AtaqueFolha"):
			$AtaqueFolha.scale.x = -1
	elif direcao > 0:
		animSprite.flip_h = false
		if has_node("AtaqueFolha"):
			$AtaqueFolha.scale.x = 1

func _verificarLimitesDoMapa() -> void:
	if global_position.y > limiteQuedaY and posicaoNascimento != Vector2.ZERO:
		reiniciarNaPosicaoNascimento()

# ==============================================================================
# LÓGICA DE NADO (Fase do Lago)
# ==============================================================================
func _obterEntradaMovimentoNado() -> Vector2:
	var direcaoEntrada := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		direcaoEntrada.x = -1.0
	elif Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		direcaoEntrada.x = 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		direcaoEntrada.y = -1.0
	elif Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		direcaoEntrada.y = 1.0
	return direcaoEntrada.normalized()

func _processarNado(delta: float) -> void:
	tempoNado += delta
	var direcaoEntrada := _obterEntradaMovimentoNado()
	var velocidadeAlvo = direcaoEntrada * velocidadeNado
	velocity = velocity.move_toward(velocidadeAlvo, 12.0)

	if velocity.length() > 30:
		animSprite.play("jump")
	else:
		animSprite.play("fall")

	if direcaoEntrada != Vector2.ZERO:
		var anguloAlvo = direcaoEntrada.y * 0.35
		if animSprite.flip_h:
			anguloAlvo *= -1.0
		rotation = lerp_angle(rotation, anguloAlvo, 0.1)
	else:
		rotation = lerp_angle(rotation, 0.0, 0.1)
		velocity.y = sin(tempoNado * 4.0) * 20.0 

	if direcaoEntrada.x < 0:
		animSprite.flip_h = true
	elif direcaoEntrada.x > 0:
		animSprite.flip_h = false

	modulate = Color(0.7, 0.9, 1.0, 0.85)

func _on_area_agua_body_entered(body: Node2D) -> void:
	if body == self:
		estaNadando = true
		if assistentePlataforma:
			assistentePlataforma.resetar()

func _on_area_agua_body_exited(body: Node2D) -> void:
	if body == self:
		estaNadando = false

# ==============================================================================
# LÓGICA DE AÇÕES
# ==============================================================================
func _processarEntradasDeAcao() -> void:
	if Input.is_action_just_pressed("ui_accept"):
		if assistentePlataforma:
			assistentePlataforma.registrar_pedido_pulo()
		elif is_on_floor():
			_pular()
		
	if assistentePlataforma and assistentePlataforma.consumir_pulo():
		_pular()
		
	if Input.is_action_just_pressed("atacar") and not estaAtacando:
		_atacar()
		
	if Input.is_action_just_pressed("interagir") and is_on_floor():
		_interagir()

func _pular() -> void:
	velocity.y = forcaPulo
	_tocarSomSeguro("pulo", true)

func _interagir() -> void:
	_tocarSomSeguro("interagir")

func _atacar() -> void:
	estaAtacando = true
	
	if hitboxAtaque:
		hitboxAtaque.disabled = false
	
	if animFolha:
		animFolha.visible = true
		animFolha.rotation_degrees = -30
		var interpolacao = get_tree().create_tween()
		interpolacao.tween_property(animFolha, "rotation_degrees", 100, 0.2)
	
	animSprite.play("atacar")
	_tocarSomSeguro("atacar")
	
	await get_tree().create_timer(0.3).timeout
	
	if hitboxAtaque:
		hitboxAtaque.disabled = true
		
	if animFolha:
		animFolha.visible = false
		animFolha.rotation_degrees = 0
		
	estaAtacando = false

# ==============================================================================
# SISTEMA DE DANO
# ==============================================================================
func podeReceberDano() -> bool:
	return sistemaVidaAtivo and not estaInvulneravel

func receberDano() -> void:
	if not sistemaVidaAtivo or estaInvulneravel:
		return
		
	estaInvulneravel = true
	estaTomandoDano = true
	if assistentePlataforma:
		assistentePlataforma.resetar()
	
	_aplicarKnockback()
	
	animSprite.modulate = Color(1, 0, 0)
	_tocarSomSeguro("dano")
	await get_tree().create_timer(0.3).timeout
	
	estaTomandoDano = false
	animSprite.modulate = Color(1, 1, 1, 0.5)
	
	await get_tree().create_timer(1.0).timeout
	
	animSprite.modulate = Color(1, 1, 1, 1)
	estaInvulneravel = false

func _aplicarKnockback() -> void:
	velocity.y = -forcaKnockback
	if animSprite.flip_h:
		velocity.x = forcaKnockback
	else:
		velocity.x = -forcaKnockback

# ==============================================================================
# LÓGICA DE ANIMAÇÕES
# ==============================================================================
func _atualizarAnimacoes() -> void:
	var noChaoVisual: bool = _estaVisualmenteNoChao()
	if noChaoVisual and estavaNoAr:
		estaPousando = true
		animSprite.play("land")

	estavaNoAr = not noChaoVisual
	
	if estaAtacando:
		return

	if not noChaoVisual:
		_atualizarAnimacoesAereas()
	else:
		_atualizarAnimacoesTerrestres()

func _estaVisualmenteNoChao() -> bool:
	if assistentePlataforma:
		return assistentePlataforma.esta_visualmente_no_chao(velocity.y)
	return is_on_floor()

func _atualizarAnimacoesAereas() -> void:
	if velocity.y < 0:
		animSprite.play("jump")
	else:
		animSprite.play("fall")

func _atualizarAnimacoesTerrestres() -> void:
	if estaPousando:
		if velocity.x != 0:
			estaPousando = false
			animSprite.play("walk")
		return
		
	if velocity.x != 0:
		animSprite.play("walk")
	else:
		animSprite.play("idle")

func _aoTerminarAnimacaoSprite() -> void:
	if animSprite.animation == "land":
		estaPousando = false

# ==============================================================================
# INTERFACE E FUNÇÕES AUXILIARES
# ==============================================================================
func _configurarInterface() -> void:
	if not sistemaVidaAtivo:
		if hudVidas:
			hudVidas.visible = false
	else:
		atualizarVidas(GameManager.vidas)
	
	if hudNomeFase:
		hudNomeFase.text = _obterNomeFase()
		await get_tree().create_timer(2.0).timeout
		
		if is_instance_valid(hudNomeFase):
			var interpolacao = get_tree().create_tween()
			interpolacao.tween_property(hudNomeFase, "modulate:a", 0.0, 1.5)
			
	# Mostrar o tempo de speedrun na caverna se uma run foi concluída
	var cena_atual = get_tree().current_scene
	if cena_atual and cena_atual.name == "Caverna" and GameManager.ultima_run_ms > 0:
		var lbl_speedrun = Label.new()
		lbl_speedrun.text = "Tempo Total: " + GameManager.formatar_tempo(GameManager.ultima_run_ms)
		lbl_speedrun.add_theme_font_size_override("font_size", 24)
		lbl_speedrun.add_theme_color_override("font_color", Color(1.0, 0.84, 0.0)) # Dourado
		lbl_speedrun.add_theme_color_override("font_shadow_color", Color.BLACK)
		lbl_speedrun.add_theme_constant_override("shadow_offset_x", 2)
		lbl_speedrun.add_theme_constant_override("shadow_offset_y", 2)
		lbl_speedrun.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		lbl_speedrun.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		lbl_speedrun.offset_right = -20
		lbl_speedrun.offset_top = 20
		if has_node("HUD"):
			$HUD.add_child(lbl_speedrun)

func _obterNomeFase() -> String:
	var cenaAtual := get_tree().current_scene
	if cenaAtual:
		match cenaAtual.name:
			"Floresta":
				return "Floresta"
			"Village":
				return "Vila"
			"Fase_Lago":
				return "Lago"
	return nomeFase if nomeFase != null and not nomeFase.is_empty() else ""

func atualizarVidas(qtd: int) -> void:
	if hudVidas:
		hudVidas.text = "Vidas: " + str(qtd)

func definirPosicaoNascimento(posicao: Vector2) -> void:
	posicaoNascimento = posicao
	global_position = posicaoNascimento

func reiniciarNaPosicaoNascimento() -> void:
	global_position = posicaoNascimento
	velocity = Vector2.ZERO
	if assistentePlataforma:
		assistentePlataforma.resetar()

func _tocarSomSeguro(nomeSom: String, variarPitch: bool = false) -> void:
	if AudioManager.has_method("tocarSom"):
		AudioManager.tocarSom(nomeSom, variarPitch)
