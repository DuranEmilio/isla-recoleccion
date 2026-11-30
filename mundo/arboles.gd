extends MeshInstance3D
## Árboles fractales: cada rama se parte en HIJOS ramas más cortas hasta llegar a `niveles`.
## Todos los árboles forman UNA sola malla (una sola llamada de dibujo).

@export var niveles: int = 3  # nivel más profundo; el tronco es el nivel 0

const HIJOS: int = 3          # b: ramas hijas por rama
const ABERTURA: float = 0.6   # ángulo entre una rama y sus hijas (rad) ≈ 34°
const REDUCCION: float = 0.7  # cada hija mide 70 % de su madre
const LARGO_TRONCO: float = 2.5
const CAFE := Color(0.40, 0.26, 0.13)
const VERDE := Color(0.16, 0.45, 0.14)
# Posiciones (x, z) fijas: sobre tierra y fuera de las zonas reservadas del contrato.
const POSICIONES: Array[Vector2] = [
	Vector2(-14, 6), Vector2(-8, 14), Vector2(0, 20), Vector2(9, 15),
	Vector2(16, 6), Vector2(24, 2), Vector2(26, -8), Vector2(12, -26),
	Vector2(-4, -22), Vector2(-22, -4), Vector2(-25, 4), Vector2(-10, 22),
]

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	mesh = crear_malla()


func crear_malla() -> ArrayMesh:
	rng.seed = 2026  # semilla fija: el "azar" de los giros sale igual en cada corrida
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mundo: Node3D = get_parent()
	for p in POSICIONES:
		# El tronco nace 0.2 m bajo el suelo para que no flote en las laderas.
		rama(Vector3(p.x, mundo.altura(p.x, p.y) - 0.2, p.y), Vector3.UP, LARGO_TRONCO, 0)
	return st.commit()


## Regla recursiva: dibuja una rama y llama a rama() para cada una de sus HIJOS hijas.
## Se detiene en el nivel `niveles` (caso base): esas ramas son las hojas.
func rama(origen: Vector3, direccion: Vector3, largo: float, nivel: int) -> void:
	var fin: Vector3 = origen + direccion * largo
	if nivel == niveles:
		# Último nivel: la "hoja" es una pirámide verde ancha.
		piramide(origen, fin, largo * 0.6, VERDE)
		return
	piramide(origen, fin, largo * 0.1, CAFE)
	# Un eje perpendicular a la rama (producto cruz) para inclinar a las hijas.
	var lateral: Vector3 = direccion.cross(Vector3.FORWARD).normalized()
	var giro: float = rng.randf() * TAU  # cada rama reparte a sus hijas desde un ángulo distinto
	for k in HIJOS:
		# 1) Inclina la dirección ABERTURA radianes. 2) Gírala alrededor de la madre:
		# las HIJOS hijas quedan repartidas cada 360°/HIJOS, como un paraguas.
		var hija: Vector3 = direccion.rotated(lateral, ABERTURA).rotated(direccion, giro + k * TAU / HIJOS)
		rama(fin, hija, largo * REDUCCION, nivel + 1)


## Pirámide de base triangular (tetraedro): 3 caras laterales hasta la punta y la base.
func piramide(base: Vector3, punta: Vector3, radio: float, color: Color) -> void:
	var d: Vector3 = (punta - base).normalized()
	# u y v son perpendiculares a d y entre sí: el plano donde se dibuja la base.
	var u: Vector3 = d.cross(Vector3.FORWARD).normalized()
	var v: Vector3 = d.cross(u)
	var esquinas: Array[Vector3] = []
	for k in 3:  # 3 esquinas en un círculo de radio `radio`, cada 120°
		var angulo: float = k * TAU / 3.0
		esquinas.append(base + radio * (u * cos(angulo) + v * sin(angulo)))
	for k in 3:
		triangulo(esquinas[k], punta, esquinas[(k + 1) % 3], color)
	triangulo(esquinas[0], esquinas[1], esquinas[2], color)  # base, mira hacia atrás de la rama


## Un triángulo con normal plana: (c − a) × (b − a), el mismo producto cruz que el terreno.
## El orden a, b, c va en sentido horario visto desde afuera (cara frontal en Godot).
func triangulo(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.set_color(color)
	for p in [a, b, c]:
		st.add_vertex(p)
