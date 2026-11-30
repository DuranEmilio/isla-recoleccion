extends Area3D
# Moneda que gira y flota. Cuando la toca el jugador avisa con "recogido" y desaparece.
# juego.gd la crea y la pone sobre el terreno; aquí solo se anima.

## Se emite cuando un cuerpo del grupo "jugador" la toca.
signal recogido

## Velocidad angular ω en rad/s: cada cuadro gira ω·delta radianes.
@export var velocidad_giro: float = 2.0
## Cuánto sube y baja respecto a su altura inicial, en metros.
@export var amplitud: float = 0.25
## Oscilaciones (subidas y bajadas completas) por segundo, en Hz.
@export var frecuencia: float = 0.5

var altura_base: float = 0.0  # y donde la dejó juego.gd
var tiempo: float = 0.0  # segundos desde que apareció


func _ready() -> void:
	altura_base = position.y
	body_entered.connect(_al_entrar_cuerpo)


func _process(delta: float) -> void:
	tiempo += delta
	# Giro sobre Y: el ángulo crece ω·delta, así da las mismas vueltas por segundo a cualquier FPS.
	rotation.y += velocidad_giro * delta
	# Flotar: y = base + A·sen(2π·f·t). El seno va de −1 a 1, así que sube y baja A metros.
	position.y = altura_base + amplitud * sin(TAU * frecuencia * tiempo)


func _al_entrar_cuerpo(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group("jugador"):
		recogido.emit()
		queue_free()  # desaparece al final de este cuadro
