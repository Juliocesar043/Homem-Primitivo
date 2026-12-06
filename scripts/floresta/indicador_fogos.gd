extends Control

## Indicador visual dos focos de incêndio na Fase da Floresta.
## Desenha setas direcionais na borda da tela para focos fora da câmera
## e marcadores flutuantes sobre os focos visíveis.

const MAX_SETAS_FORA_TELA: int = 3
const MARGEM_BORDA: float = 36.0
const MARGEM_TOPO: float = 78.0
const MARGEM_VISIVEL: float = 16.0

var _alvos: Array[Node2D] = []
var _tempo: float = 0.0
var _ativo: bool = true

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configurar_alvos(alvos: Array[Node2D]) -> void:
	_alvos = alvos.duplicate()
	queue_redraw()

func definir_ativo(ativo: bool) -> void:
	_ativo = ativo
	visible = ativo
	queue_redraw()

func _process(delta: float) -> void:
	if not _ativo:
		return
	_tempo += delta
	queue_redraw()

func _alvo_ativo(alvo: Node2D) -> bool:
	if not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return false
	if "apagado" in alvo and bool(alvo.get("apagado")):
		return false
	return true

func _obter_posicao_mundo_centro(alvo: Node2D) -> Vector2:
	if "animFogo" in alvo:
		var anim_fogo = alvo.get("animFogo")
		if anim_fogo is Node2D and is_instance_valid(anim_fogo):
			return anim_fogo.global_position
	if "arbustoQueimando" in alvo:
		var arbusto = alvo.get("arbustoQueimando")
		if arbusto is Node2D and is_instance_valid(arbusto):
			return arbusto.global_position
	return alvo.global_position

func _obter_altura_topo_mundo(alvo: Node2D) -> float:
	if "animFogo" in alvo:
		return 215.0
	if "arbustoQueimando" in alvo:
		return 100.0
	return 90.0

func _draw() -> void:
	if not _ativo:
		return

	var viewport := get_viewport()
	if viewport == null:
		return

	var rect_tela := viewport.get_visible_rect()
	var canvas_xform := viewport.get_canvas_transform()
	var centro_tela := rect_tela.size * 0.5
	var min_y := minf(MARGEM_TOPO, rect_tela.size.y * 0.25)
	var caixa_segura := Rect2(
		MARGEM_BORDA,
		min_y,
		maxf(rect_tela.size.x - MARGEM_BORDA * 2.0, 1.0),
		maxf(rect_tela.size.y - min_y - MARGEM_BORDA, 1.0)
	)
	var area_visivel := rect_tela.grow(-MARGEM_VISIVEL)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var tem_player := is_instance_valid(player)

	var fora_tela: Array[Dictionary] = []

	for alvo in _alvos:
		if not _alvo_ativo(alvo):
			continue

		var pos_mundo := _obter_posicao_mundo_centro(alvo)
		var pos_tela := canvas_xform * pos_mundo

		if area_visivel.has_point(pos_tela):
			var pos_topo := canvas_xform * (pos_mundo - Vector2(0.0, _obter_altura_topo_mundo(alvo)))
			pos_topo.x = clampf(pos_topo.x, MARGEM_BORDA, maxf(rect_tela.size.x - MARGEM_BORDA, MARGEM_BORDA))
			pos_topo.y = clampf(pos_topo.y, min_y, maxf(rect_tela.size.y - MARGEM_BORDA, min_y))
			_desenhar_marcador_visivel(pos_topo)
		else:
			var dist_sq := pos_mundo.distance_squared_to(player.global_position) if tem_player else pos_tela.distance_squared_to(centro_tela)
			fora_tela.append({
				"pos_tela": pos_tela,
				"dist_sq": dist_sq
			})

	if fora_tela.is_empty():
		return

	fora_tela.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["dist_sq"] < b["dist_sq"]
	)

	var qtd := mini(fora_tela.size(), MAX_SETAS_FORA_TELA)
	for i in range(qtd - 1, -1, -1):
		var pos_alvo_tela: Vector2 = fora_tela[i]["pos_tela"]
		var pos_borda := _projetar_na_borda(centro_tela, pos_alvo_tela, caixa_segura)
		var direcao := (pos_alvo_tela - centro_tela).normalized()
		if direcao == Vector2.ZERO:
			direcao = Vector2.RIGHT

		var escala := 1.08 + 0.10 * sin(_tempo * 6.0) if i == 0 else 0.82
		var alpha := 1.0 if i == 0 else 0.75
		_desenhar_seta_borda(pos_borda, direcao, escala, alpha)

func _projetar_na_borda(origem: Vector2, destino: Vector2, caixa: Rect2) -> Vector2:
	var dir := destino - origem
	if dir.length_squared() < 0.0001:
		return caixa.get_center()

	var tx := INF
	if dir.x > 0.0:
		tx = (caixa.end.x - origem.x) / dir.x
	elif dir.x < 0.0:
		tx = (caixa.position.x - origem.x) / dir.x

	var ty := INF
	if dir.y > 0.0:
		ty = (caixa.end.y - origem.y) / dir.y
	elif dir.y < 0.0:
		ty = (caixa.position.y - origem.y) / dir.y

	var t := minf(tx, ty)
	if not is_finite(t) or t < 0.0:
		return caixa.get_center()

	return origem + dir * minf(t, 1.0)

func _desenhar_seta_borda(centro: Vector2, direcao: Vector2, escala: float, alpha: float) -> void:
	var raio := 16.0 * escala
	var cor_fundo := Color(0.08, 0.05, 0.04, 0.82 * alpha)
	var cor_borda := Color(1.0, 0.65, 0.15, 0.95 * alpha)
	var cor_contorno := Color(0.08, 0.04, 0.02, 0.95 * alpha)
	var cor_seta := Color(1.0, 0.88, 0.35, alpha)

	draw_circle(centro, raio, cor_fundo)
	draw_arc(centro, raio, 0.0, TAU, 24, cor_borda, 2.0 * escala, true)

	var perp := Vector2(-direcao.y, direcao.x)
	var ponta := centro + direcao * (raio + 11.0 * escala)
	var base_esq := centro + direcao * (raio - 2.0 * escala) + perp * (8.5 * escala)
	var base_dir := centro + direcao * (raio - 2.0 * escala) - perp * (8.5 * escala)

	var pontos_contorno := PackedVector2Array([
		ponta + direcao * (2.5 * escala),
		base_esq + perp * (2.0 * escala) - direcao * (1.5 * escala),
		base_dir - perp * (2.0 * escala) - direcao * (1.5 * escala)
	])
	draw_colored_polygon(pontos_contorno, cor_contorno)

	var pontos_seta := PackedVector2Array([ponta, base_esq, base_dir])
	draw_colored_polygon(pontos_seta, cor_seta)

	_desenhar_chama(centro + Vector2(0.0, 5.0 * escala), 1.0 * escala, alpha)

func _desenhar_marcador_visivel(pos: Vector2) -> void:
	var flutuacao := sin(_tempo * 5.0) * 4.5
	var base := pos + Vector2(0.0, flutuacao)

	var cor_contorno := Color(0.08, 0.04, 0.02, 0.92)
	var cor_seta := Color(1.0, 0.86, 0.3, 0.96)

	var ponta := base + Vector2(0.0, 10.0)
	var esq := base + Vector2(-8.0, -2.0)
	var dir := base + Vector2(8.0, -2.0)

	draw_colored_polygon(PackedVector2Array([
		ponta + Vector2(0.0, 2.5),
		esq + Vector2(-2.2, -1.5),
		dir + Vector2(2.2, -1.5)
	]), cor_contorno)
	draw_colored_polygon(PackedVector2Array([ponta, esq, dir]), cor_seta)

	_desenhar_chama(base + Vector2(0.0, -6.0), 0.95, 0.96)

func _desenhar_chama(base: Vector2, escala: float, alpha: float) -> void:
	var cor_ext := Color(1.0, 0.38, 0.08, alpha)
	var cor_int := Color(1.0, 0.9, 0.3, alpha)

	var chama_ext := PackedVector2Array([
		base + Vector2(0.0, -14.0) * escala,
		base + Vector2(6.5, -5.0) * escala,
		base + Vector2(4.5, 2.0) * escala,
		base + Vector2(0.0, 3.5) * escala,
		base + Vector2(-4.5, 2.0) * escala,
		base + Vector2(-6.5, -5.0) * escala
	])
	draw_colored_polygon(chama_ext, cor_ext)

	var chama_int := PackedVector2Array([
		base + Vector2(0.0, -9.0) * escala,
		base + Vector2(3.4, -3.2) * escala,
		base + Vector2(2.0, 1.4) * escala,
		base + Vector2(-2.0, 1.4) * escala,
		base + Vector2(-3.4, -3.2) * escala
	])
	draw_colored_polygon(chama_int, cor_int)
