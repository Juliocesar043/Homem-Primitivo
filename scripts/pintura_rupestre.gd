extends Area2D

@onready var sprite_fundo = $PinturaFundo
@onready var sprite_floresta = $PinturaFloresta
@onready var sprite_lago = $PinturaLago
@onready var sprite_vila = $PinturaVila
@onready var sprite_completa = $PinturaCompleta

var jogador_perto = false
var _pintura_finalizada = false
var _quest_container: VBoxContainer = null
var _prompt_interacao: Label = null

const TEXTO_FINAL: String = "Tudo não se passou de um sonho, mas você entendeu que o cuidado com a natureza é algo que não tem fim, e é nossa missão sempre estar presente para ajudá-la"

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_criar_lista_quests()
	_criar_prompt_interacao()
	atualizar_pinturas(false)

func _process(_delta: float) -> void:
	if _prompt_interacao:
		_prompt_interacao.visible = jogador_perto and _tem_pintura_pendente()
	if jogador_perto and Input.is_action_just_pressed("interagir"):
		pintar_novas_fases()

func _tem_pintura_pendente() -> bool:
	for fase in GameManager.fases_concluidas.keys():
		if GameManager.fases_concluidas[fase] and not GameManager.fases_pintadas[fase]:
			return true
	return false

func _criar_prompt_interacao() -> void:
	_prompt_interacao = Label.new()
	_prompt_interacao.text = "Pressione [F] para pintar"
	_prompt_interacao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_interacao.position = Vector2(-110, -140)
	_prompt_interacao.size = Vector2(220, 30)
	_prompt_interacao.add_theme_font_size_override("font_size", 16)
	_prompt_interacao.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	_prompt_interacao.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt_interacao.add_theme_constant_override("outline_size", 4)
	_prompt_interacao.visible = false
	add_child(_prompt_interacao)

func _criar_lista_quests() -> void:
	var hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	get_tree().current_scene.call_deferred("add_child", hud_layer)

	var panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -20
	panel.offset_top = 70

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.1, 0.78)
	style.border_color = Color(0.75, 0.65, 0.45, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)

	_quest_container = VBoxContainer.new()
	_quest_container.add_theme_constant_override("separation", 6)
	panel.add_child(_quest_container)
	hud_layer.add_child(panel)

func _atualizar_lista_quests() -> void:
	if not _quest_container:
		return

	for child in _quest_container.get_children():
		child.queue_free()

	var titulo = Label.new()
	titulo.text = "Missões"
	titulo.add_theme_font_size_override("font_size", 18)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_quest_container.add_child(titulo)

	var pendente_pintura = _tem_pintura_pendente()
	var todas_pintadas = true
	for fase in GameManager.fases_pintadas.keys():
		if not GameManager.fases_pintadas[fase]:
			todas_pintadas = false
			break

	var fases_nomes = {
		"floresta": "Concluir a Floresta",
		"lago": "Concluir o Lago",
		"vila": "Concluir a Vila"
	}

	for chave in ["floresta", "lago", "vila"]:
		var concluida = GameManager.fases_concluidas.get(chave, false)
		var item = Label.new()
		item.text = ("%s %s" % ["[✓]" if concluida else "[ ]", fases_nomes[chave]])
		item.add_theme_font_size_override("font_size", 14)
		item.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6) if concluida else Color(0.9, 0.9, 0.9))
		_quest_container.add_child(item)

	var quest_pintura = Label.new()
	if todas_pintadas:
		quest_pintura.text = "[✓] Interaja com a pintura"
		quest_pintura.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6))
	elif pendente_pintura:
		quest_pintura.text = "[ ] Interaja com a pintura [F]"
		quest_pintura.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	else:
		quest_pintura.text = "[ ] Interaja com a pintura"
		quest_pintura.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	quest_pintura.add_theme_font_size_override("font_size", 14)
	_quest_container.add_child(quest_pintura)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name.to_lower() == "player":
		jogador_perto = true

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") or body.name.to_lower() == "player":
		jogador_perto = false

func atualizar_pinturas(animar: bool = false) -> void:
	var todas = true
	
	if GameManager.fases_pintadas["floresta"]:
		sprite_floresta.visible = true
	else:
		todas = false
		sprite_floresta.visible = false
		
	if GameManager.fases_pintadas["lago"]:
		sprite_lago.visible = true
	else:
		todas = false
		sprite_lago.visible = false
		
	if GameManager.fases_pintadas["vila"]:
		sprite_vila.visible = true
	else:
		todas = false
		sprite_vila.visible = false
		
	sprite_completa.visible = todas
	if todas:
		# Se estiver completa, ocultar as partes individuais (ja que a completa cobre tudo)
		sprite_floresta.visible = false
		sprite_lago.visible = false
		sprite_vila.visible = false
	
	_atualizar_lista_quests()

func pintar_novas_fases() -> void:
	var pintou_algo = false
	var completou_todas_agora = true
	
	for fase in GameManager.fases_concluidas.keys():
		if GameManager.fases_concluidas[fase] and not GameManager.fases_pintadas[fase]:
			GameManager.fases_pintadas[fase] = true
			pintou_algo = true
			
		if not GameManager.fases_pintadas[fase]:
			completou_todas_agora = false
			
	if pintou_algo:
		print("Nova parte da pintura revelada!")
		atualizar_pinturas(true)
	
	# Se todas as fases foram pintadas agora, iniciar sequência de finalização
	if completou_todas_agora and not _pintura_finalizada:
		_pintura_finalizada = true
		_iniciar_sequencia_finalizacao()

func _iniciar_sequencia_finalizacao() -> void:
	print("Pintura completa! Iniciando sequência de finalização...")
	
	# Desativar controle do jogador via pausa de processo (opcional: se quiser travar input)
	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.set_physics_process(false)
		player.set_process(false)
	
	# Criar CanvasLayer para overlay
	var overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 100
	get_tree().current_scene.add_child(overlay_layer)
	
	# Criar ColorRect preto para efeito de "olho piscando"
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0)  # Começa transparente
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay)
	
	# --- Animação de "olho piscando" (3 piscadas) ---
	var tween = get_tree().create_tween()
	# Piscada 1
	tween.tween_property(overlay, "color:a", 1.0, 0.3)
	tween.tween_interval(0.2)
	tween.tween_property(overlay, "color:a", 0.0, 0.3)
	tween.tween_interval(0.3)
	# Piscada 2
	tween.tween_property(overlay, "color:a", 1.0, 0.3)
	tween.tween_interval(0.2)
	tween.tween_property(overlay, "color:a", 0.0, 0.3)
	tween.tween_interval(0.3)
	# Piscada 3 - fica fechado
	tween.tween_property(overlay, "color:a", 1.0, 0.4)
	tween.tween_interval(0.5)
	
	await tween.finished
	
	# --- Mostrar botão "Acordar" ---
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP  # Bloquear cliques no fundo
	
	var btn_acordar = Button.new()
	btn_acordar.text = "Acordar"
	btn_acordar.custom_minimum_size = Vector2(200, 60)
	btn_acordar.add_theme_font_size_override("font_size", 24)
	
	# Centralizar o botão
	btn_acordar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	btn_acordar.pressed.connect(_on_acordar_pressed.bind(player, overlay_layer, btn_acordar))
	
	overlay_layer.add_child(btn_acordar)

func _on_acordar_pressed(player: Node, overlay_layer: CanvasLayer, btn_acordar: Button) -> void:
	btn_acordar.queue_free()

	var center_container = CenterContainer.new()
	center_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_layer.add_child(center_container)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_container.add_child(vbox)

	var label_final = Label.new()
	label_final.text = TEXTO_FINAL
	label_final.custom_minimum_size = Vector2(720, 0)
	label_final.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_final.add_theme_font_size_override("font_size", 22)
	label_final.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	label_final.modulate.a = 0.0
	vbox.add_child(label_final)

	var btn_continuar = Button.new()
	btn_continuar.text = "Continuar"
	btn_continuar.custom_minimum_size = Vector2(180, 48)
	btn_continuar.add_theme_font_size_override("font_size", 20)
	btn_continuar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_continuar.modulate.a = 0.0
	btn_continuar.disabled = true
	btn_continuar.pressed.connect(_on_continuar_pressed.bind(player))
	vbox.add_child(btn_continuar)

	var tween = get_tree().create_tween()
	tween.tween_property(label_final, "modulate:a", 1.0, 1.0)
	tween.tween_interval(0.5)
	tween.tween_property(btn_continuar, "modulate:a", 1.0, 0.5)
	await tween.finished
	if is_instance_valid(btn_continuar):
		btn_continuar.disabled = false

func _on_continuar_pressed(player: Node) -> void:
	print("Acordar! Finalizando run e voltando à caverna...")
	
	# Registrar o tempo da run
	GameManager.finalizar_run()
	
	# Resetar o estado do jogo (fases, pinturas, vidas)
	GameManager.resetar_jogo()
	
	# Iniciar uma nova run (já que o loop recomeça)
	GameManager.iniciar_run()
	
	# Restaurar processamento do jogador (para evitar problemas ao carregar nova cena)
	if player and is_instance_valid(player):
		player.set_physics_process(true)
		player.set_process(true)
	
	# Voltar para o centro da caverna em vez do menu
	get_tree().change_scene_to_file("res://scene/caverna.tscn")
