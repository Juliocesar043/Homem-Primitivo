class_name AssistentePlataforma
extends Node

## Módulo auxiliar de plataforma para suavizar saltos e contato com o chão.
## Encapsula Coyote Time, Jump Buffer e tolerância anti-oscilação para animação de queda.

@export var tempo_coyote: float = 0.12
@export var tempo_buffer_pulo: float = 0.12
@export var tolerancia_animacao_queda: float = 0.08

var _tempo_fora_chao: float = 0.0
var _tempo_buffer_restante: float = 0.0
var _no_chao_atual: bool = false
var _pulou_desde_ultimo_chao: bool = false

func atualizar(delta: float, no_chao: bool) -> void:
	_no_chao_atual = no_chao
	if no_chao:
		_tempo_fora_chao = 0.0
		_pulou_desde_ultimo_chao = false
	else:
		_tempo_fora_chao += delta

	if _tempo_buffer_restante > 0.0:
		_tempo_buffer_restante = maxf(_tempo_buffer_restante - delta, 0.0)

func registrar_pedido_pulo() -> void:
	_tempo_buffer_restante = tempo_buffer_pulo

func pode_pular() -> bool:
	if _no_chao_atual:
		return true
	return (not _pulou_desde_ultimo_chao) and (_tempo_fora_chao <= tempo_coyote)

func consumir_pulo() -> bool:
	if _tempo_buffer_restante > 0.0 and pode_pular():
		_tempo_buffer_restante = 0.0
		_tempo_fora_chao = tempo_coyote + 1.0
		_pulou_desde_ultimo_chao = true
		return true
	return false

func esta_visualmente_no_chao(velocidade_y: float) -> bool:
	if _no_chao_atual:
		return true
	return (not _pulou_desde_ultimo_chao) and velocidade_y >= 0.0 and (_tempo_fora_chao <= tolerancia_animacao_queda)

func resetar() -> void:
	_tempo_fora_chao = tempo_coyote + 1.0
	_tempo_buffer_restante = 0.0
	_no_chao_atual = false
	_pulou_desde_ultimo_chao = true
