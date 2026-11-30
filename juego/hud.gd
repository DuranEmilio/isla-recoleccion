extends Control
# HUD dibujado en 2D con primitivas propias: polígono (draw_polygon), línea (draw_line) y texto (draw_string).
# Colores en el modelo HSV: Color.from_hsv(H tono, S saturación, V valor, alfa), todos de 0 a 1.
# Tono H: 0 = rojo (0°), 1/6 = amarillo (60°), 1/3 = verde (120°), 2/3 = azul (240°).
# Hereda PROCESS_MODE_ALWAYS de Juego: sigue dibujando con el árbol en pausa.

const Juego := preload("res://juego/juego.gd")
const ANCHO: float = 260.0  # tamaño del panel en píxeles
const ALTO: float = 100.0
const MARGEN: float = 20.0  # separación del panel con la orilla de la pantalla

var color_fondo: Color = Color.from_hsv(0.6, 0.6, 0.15, 0.75)  # azul muy oscuro, translúcido
var color_texto: Color = Color.from_hsv(0.0, 0.0, 1.0)  # S = 0 quita el color y V = 1 es brillo máximo: blanco
var color_puntos: Color = Color.from_hsv(0.13, 0.85, 1.0)  # dorado (H ≈ 47°)
var color_ganaste: Color = Color.from_hsv(1.0 / 3.0, 0.8, 0.9)  # verde
var color_perdiste: Color = Color.from_hsv(0.0, 0.8, 0.9)  # rojo
var fuente: Font = ThemeDB.fallback_font

@onready var juego: Juego = get_parent()


## Color del tiempo: interpola el tono H de verde (1/3 = 120°) a rojo (0 = 0°) mientras se acaba.
## fraccion = tiempo restante / tiempo límite: 1 al empezar y 0 al final.
static func color_tiempo(fraccion: float) -> Color:
	var tono: float = lerpf(0.0, 1.0 / 3.0, clampf(fraccion, 0.0, 1.0))  # H = 0 + (1/3 − 0)·fraccion
	return Color.from_hsv(tono, 0.85, 0.95)


func _process(_delta: float) -> void:
	queue_redraw()  # vuelve a llamar a _draw() cada cuadro con los datos nuevos


func _draw() -> void:
	var pantalla: Vector2 = get_viewport_rect().size
	# Matriz 2D del HUD: Transform2D(columna x, columna y, origen). Lleva un punto local p a
	# pantalla como p' = p.x·(columna x) + p.y·(columna y) + origen.
	# Columnas (1, 0) y (0, 1): sin girar ni escalar. Origen: esquina superior izquierda + margen.
	var matriz := Transform2D(Vector2(1, 0), Vector2(0, 1), Vector2(MARGEN, MARGEN))
	draw_set_transform_matrix(matriz)  # desde aquí, todo se dibuja en coordenadas del panel
	rectangulo(Vector2.ZERO, Vector2(ANCHO, ALTO), color_fondo)
	borde(Vector2.ZERO, Vector2(ANCHO, ALTO), color_texto)
	draw_string(fuente, Vector2(16, 34), "Puntos: %d/%d" % [juego.puntos, juego.total],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color_puntos)
	# Tiempo: texto y barra con el color de color_tiempo(); la barra mide (ancho total)·fraccion.
	var fraccion: float = juego.tiempo_restante / juego.tiempo_limite
	var color: Color = color_tiempo(fraccion)
	draw_string(fuente, Vector2(16, 64), "Tiempo: %d s" % ceili(juego.tiempo_restante),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)
	if fraccion > 0.0:  # un polígono de ancho 0 no se puede dibujar
		rectangulo(Vector2(16, 76), Vector2((ANCHO - 32) * fraccion, 10), color)
	if juego.estado != Juego.Estado.JUGANDO:
		pantalla_final(pantalla)


## Cartel de fin de juego, centrado en la pantalla.
func pantalla_final(pantalla: Vector2) -> void:
	# Matriz identidad (sin cambio): un velo oscuro cubre toda la pantalla, de (0, 0) a su tamaño.
	draw_set_transform_matrix(Transform2D.IDENTITY)
	rectangulo(Vector2.ZERO, pantalla, Color.from_hsv(0.0, 0.0, 0.0, 0.5))
	# Nueva matriz con el origen en el centro de la pantalla: el cartel se dibuja alrededor de (0, 0).
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 1), pantalla / 2.0))
	var gano: bool = juego.estado == Juego.Estado.GANASTE
	var color: Color = color_ganaste if gano else color_perdiste
	rectangulo(Vector2(-230, -100), Vector2(460, 200), color_fondo)
	borde(Vector2(-230, -100), Vector2(460, 200), color)
	# Texto centrado: alineación CENTER dentro de un ancho de 460 que empieza en x = −230.
	draw_string(fuente, Vector2(-230, -25), "¡GANASTE!" if gano else "PERDISTE",
		HORIZONTAL_ALIGNMENT_CENTER, 460, 52, color)
	draw_string(fuente, Vector2(-230, 25), juego.motivo, HORIZONTAL_ALIGNMENT_CENTER, 460, 24, color_texto)
	draw_string(fuente, Vector2(-230, 70), "R o Enter para reiniciar", HORIZONTAL_ALIGNMENT_CENTER, 460, 20, color_texto)


## Rectángulo relleno, dibujado como un polígono de 4 vértices.
func rectangulo(esquina: Vector2, tam: Vector2, color: Color) -> void:
	var vertices := PackedVector2Array([
		esquina, esquina + Vector2(tam.x, 0), esquina + tam, esquina + Vector2(0, tam.y)])
	draw_polygon(vertices, PackedColorArray([color]))


## Contorno de un rectángulo: 4 líneas, cada vértice con el siguiente (el último con el primero).
func borde(esquina: Vector2, tam: Vector2, color: Color) -> void:
	var v: Array[Vector2] = [esquina, esquina + Vector2(tam.x, 0), esquina + tam, esquina + Vector2(0, tam.y)]
	for i in 4:
		draw_line(v[i], v[(i + 1) % 4], color, 2.0)
