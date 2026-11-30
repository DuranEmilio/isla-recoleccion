extends Node
# Reglas del juego: crea los recolectables, cuenta puntos y tiempo, y lleva la máquina de estados
# JUGANDO → GANASTE / PERDISTE. Diagrama en juego/DEFENSA.md.
# Este nodo es PROCESS_MODE_ALWAYS (en juego.tscn) para leer "reiniciar" con el árbol en pausa.
# Obstáculos y recolectables son PAUSABLE en sus propias escenas: se congelan al terminar.

enum Estado { JUGANDO, GANASTE, PERDISTE }

const ESCENA_RECOLECTABLE := preload("res://juego/recolectable.tscn")
const Y_AGUA: float = -0.5  # si los pies del jugador bajan de aquí, cayó al agua

## Segundos para recoger todo. Ruta más corta ≈ 170 m → a 6 m/s ≈ 28 s; 60 s da margen sin regalarlo.
@export var tiempo_limite: float = 60.0
## Dónde aparece cada recolectable: Vector2(x, z) en metros. La altura la pone el terreno.
@export var posiciones: PackedVector2Array = PackedVector2Array([
	Vector2(0, 12), Vector2(12, 6), Vector2(27, 0), Vector2(18, -24), Vector2(0, -22),
	Vector2(-23, -9), Vector2(-27, 0), Vector2(-12, 2), Vector2(-20, 20), Vector2(0, 28),
])
## Metros sobre el terreno a los que flota el centro de cada recolectable.
@export var altura_recolectables: float = 1.0

var estado: Estado = Estado.JUGANDO
var puntos: int = 0
var total: int = 0
var tiempo_restante: float = 0.0
var toco_obstaculo: bool = false
var motivo: String = ""  # por qué terminó; lo muestra la pantalla final
var jugador: Node3D  # null si la escena no tiene Personaje (escenas de prueba)


func _ready() -> void:
	tiempo_restante = tiempo_limite
	jugador = get_tree().get_first_node_in_group("jugador")
	var mundo: Node = get_tree().get_first_node_in_group("mundo")
	# Un recolectable por posición, a altura(x, z) + altura_recolectables.
	for p in posiciones:
		var recolectable: Node3D = ESCENA_RECOLECTABLE.instantiate()
		var suelo: float = mundo.altura(p.x, p.y) if mundo else 0.0
		recolectable.position = Vector3(p.x, suelo + altura_recolectables, p.y)
		recolectable.recogido.connect(_al_recoger)
		add_child(recolectable)
	total = posiciones.size()
	for obstaculo in get_tree().get_nodes_in_group("obstaculos"):
		obstaculo.toco_jugador.connect(_al_tocar_obstaculo)


# Máquina de estados: cada rama del match es un estado y sus "if" son las flechas que salen de él.
func _process(delta: float) -> void:
	match estado:
		Estado.JUGANDO:
			tiempo_restante = maxf(tiempo_restante - delta, 0.0)  # cuenta regresiva, sin bajar de 0
			if puntos >= total:
				terminar(Estado.GANASTE, "Recogiste todo")
			elif tiempo_restante <= 0.0:
				terminar(Estado.PERDISTE, "Se acabó el tiempo")
			elif toco_obstaculo:
				terminar(Estado.PERDISTE, "Te tocó un obstáculo")
			elif jugador and jugador.global_position.y < Y_AGUA:
				terminar(Estado.PERDISTE, "Caíste al agua")
		Estado.GANASTE, Estado.PERDISTE:
			if Input.is_action_just_pressed("reiniciar"):
				reiniciar()


func terminar(nuevo_estado: Estado, por_que: String) -> void:
	estado = nuevo_estado
	motivo = por_que
	get_tree().paused = true  # congela todo lo PAUSABLE: personaje, obstáculos y recolectables


func reiniciar() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _al_recoger() -> void:
	puntos += 1


func _al_tocar_obstaculo() -> void:
	toco_obstaculo = true
