extends Area3D
# Obstáculo que recorre en bucle una curva cerrada (Bézier o B-spline) en el plano XZ.
# Su altura sigue al terreno: y = altura(x, z) + desfase.

## Se emite cuando un cuerpo del grupo "jugador" toca el obstáculo.
signal toco_jugador

const Curvas := preload("res://juego/curvas.gd")
const MUESTRAS: int = 200  # rectas con las que se dibuja la curva

enum Tipo { BEZIER, BSPLINE }

## Cambiar solo este valor pasa de Bézier a B-spline con los mismos puntos de control.
@export var tipo: Tipo = Tipo.BEZIER
## Puntos de control en el plano XZ: Vector2(x, z) en metros. Para Bézier, múltiplo de 3.
@export var puntos: PackedVector2Array = PackedVector2Array([
	Vector2(-5, -10), Vector2(-5, -16), Vector2(-19, -16),
	Vector2(-19, -10), Vector2(-19, -4), Vector2(-5, -4),
])
## Vueltas por segundo. Negativa = recorre la curva al revés.
@export var velocidad: float = 0.05
## Metros sobre el terreno a los que va el centro del obstáculo.
@export var desfase: float = 1.0
## Dibuja la curva (amarillo), el polígono de control (blanco) y los puntos de control (cubos).
@export var mostrar_recorrido: bool = true

var t: float = 0.0  # parámetro de la curva: de 0 a 1 es una vuelta completa
var mundo: Node


func _ready() -> void:
	mundo = get_tree().get_first_node_in_group("mundo")  # null en escenas de prueba sin Mundo
	body_entered.connect(_al_entrar_cuerpo)
	if tipo == Tipo.BEZIER and puntos.size() % 3 != 0:
		push_warning("%s: Bézier cerrada necesita múltiplo de 3 puntos (hay %d)." % [name, puntos.size()])
	global_position = a_3d(punto_en_curva(t))
	if mostrar_recorrido:
		dibujar_recorrido()


func _physics_process(delta: float) -> void:
	# t crece velocidad·delta: en 1 s avanza "velocidad" vueltas sin importar los FPS.
	# fposmod lo regresa a [0, 1): al pasar de 1 vuelve a 0 y el recorrido se repite.
	t = fposmod(t + velocidad * delta, 1.0)
	global_position = a_3d(punto_en_curva(t))


## Punto (x, z) de la curva elegida en el parámetro t_curva ∈ [0, 1].
func punto_en_curva(t_curva: float) -> Vector2:
	if tipo == Tipo.BEZIER:
		return Curvas.bezier_cerrada(puntos, t_curva)
	return Curvas.bspline_cerrada(puntos, t_curva)


## Pasa un punto del plano (x, z) a 3D: y = altura del terreno + desfase.
func a_3d(p: Vector2) -> Vector3:
	var suelo: float = mundo.altura(p.x, p.y) if mundo else 0.0
	return Vector3(p.x, suelo + desfase, p.y)


func _al_entrar_cuerpo(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group("jugador"):
		toco_jugador.emit()


func dibujar_recorrido() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var lineas := ImmediateMesh.new()
	# Polígono de control (blanco): P0 → P1 → ... → P(n-1) → P0.
	lineas.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
	lineas.surface_set_color(Color.WHITE)
	for i in puntos.size() + 1:
		lineas.surface_add_vertex(a_3d(puntos[i % puntos.size()]))
	lineas.surface_end()
	# Curva (amarillo): MUESTRAS + 1 puntos con t de 0 a 1, unidos con rectas.
	lineas.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
	lineas.surface_set_color(Color.YELLOW)
	for i in MUESTRAS + 1:
		lineas.surface_add_vertex(a_3d(punto_en_curva(float(i) / MUESTRAS)))
	lineas.surface_end()
	var recorrido := MeshInstance3D.new()
	recorrido.mesh = lineas
	recorrido.top_level = true  # no hereda la posición del obstáculo: el dibujo se queda fijo
	add_child(recorrido)
	# Un cubo en cada punto de control.
	var cubo := BoxMesh.new()
	cubo.size = Vector3(0.4, 0.4, 0.4)
	for p in puntos:
		var marca := MeshInstance3D.new()
		marca.mesh = cubo
		marca.position = a_3d(p)
		recorrido.add_child(marca)
