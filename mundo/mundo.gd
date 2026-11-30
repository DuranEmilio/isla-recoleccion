extends Node3D
## Mundo: la isla. El terreno es una malla propia (ArrayMesh) construida con altura(x, z).

const LADO: float = 80.0        # el terreno cubre un cuadrado de 80×80 m centrado en el origen
const N: int = 80               # celdas por lado → (N+1)² vértices y 2·N² triángulos
const ALTURA_CENTRO: float = 6.0  # altura de la cúpula en el centro (m)
const RADIO: float = 30.0       # distancia al centro donde la cúpula llega al nivel del mar (m)
const RELIEVE: float = 2.5      # amplitud de las colinas (m)
const METROS_POR_TEXTURA: float = 4.0  # la textura del suelo se repite cada 4 m


## Altura (eje Y) del terreno en (x, z). Es una fórmula: no consulta la malla.
func altura(x: float, z: float) -> float:
	# d² = (distancia al centro / RADIO)²: vale 0 en el centro y 1 a RADIO metros.
	var d2: float = (x * x + z * z) / (RADIO * RADIO)
	# Cúpula (paraboloide): ALTURA_CENTRO en el centro, 0 en d = 1 y negativa (mar) más lejos.
	var cupula: float = ALTURA_CENTRO * (1.0 - d2)
	# Colinas: producto de senos. Vale 0 y es plano en (0, 0) porque sen(0) = 0.
	# Longitud de onda: 2π/0.15 ≈ 42 m en x y 2π/0.2 ≈ 31 m en z.
	var colinas: float = RELIEVE * sin(0.15 * x) * sin(0.2 * z)
	return cupula + colinas


func _ready() -> void:
	var malla: ArrayMesh = crear_malla()
	$Terreno/Malla.mesh = malla
	# La colisión usa los mismos triángulos de la malla (capa 1 = mundo, la del StaticBody3D).
	$Terreno/Forma.shape = malla.create_trimesh_shape()
	# El material (en mundo.tscn) multiplica esta textura por el color de cada vértice.
	$Terreno/Malla.material_override.albedo_texture = crear_textura()
	# La fogata se apoya en el suelo, 1 m arriba de altura(x, z).
	$Fogata.position.y = altura($Fogata.position.x, $Fogata.position.z) + 1.0


## Cuadrícula de N×N celdas con y = altura(x, z), normales propias y color por altura.
func crear_malla() -> ArrayMesh:
	var paso: float = LADO / N  # tamaño de una celda (m)

	# 1) Vértices: (N+1)×(N+1) puntos. El vértice (i, j) queda en el índice j·(N+1) + i.
	var vertices := PackedVector3Array()
	var colores := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in N + 1:  # filas, a lo largo de z
		for i in N + 1:  # columnas, a lo largo de x
			var x: float = -LADO / 2.0 + i * paso
			var z: float = -LADO / 2.0 + j * paso
			var y: float = altura(x, z)
			vertices.append(Vector3(x, y, z))
			colores.append(color_por_altura(y))
			# UV = coordenada de la textura. (x, z) / 4 → la textura (0..1) cubre 4 m y luego se repite.
			uvs.append(Vector2(x, z) / METROS_POR_TEXTURA)

	# 2) Índices: 2 triángulos por celda. Esquinas de la celda (vistas desde arriba):
	#    a = (i, j)    b = (i+1, j)
	#    c = (i, j+1)  d = (i+1, j+1)
	# Godot toma como cara frontal la que se ve en sentido HORARIO. Visto desde arriba
	# (+x a la derecha, +z hacia abajo), a→b→d y a→d→c son horarios: la cara mira hacia arriba.
	var indices := PackedInt32Array()
	for j in N:
		for i in N:
			var a: int = j * (N + 1) + i
			var b: int = a + 1
			var c: int = a + (N + 1)
			var d: int = c + 1
			indices.append_array([a, b, d, a, d, c])

	# 3) Normales: para cada triángulo (p0, p1, p2), n = (p2 − p0) × (p1 − p0) es perpendicular
	# a la cara y apunta hacia su lado frontal. Se suma a sus 3 vértices (su largo es proporcional
	# al área, así los triángulos grandes pesan más) y al final se normaliza (largo 1): el
	# resultado es el promedio de las caras que tocan al vértice y la luz se ve suave.
	var normales := PackedVector3Array()
	normales.resize(vertices.size())  # todas empiezan en (0, 0, 0)
	for t in range(0, indices.size(), 3):
		var i0: int = indices[t]
		var i1: int = indices[t + 1]
		var i2: int = indices[t + 2]
		var n: Vector3 = (vertices[i2] - vertices[i0]).cross(vertices[i1] - vertices[i0])
		normales[i0] += n
		normales[i1] += n
		normales[i2] += n
	for k in normales.size():
		normales[k] = normales[k].normalized()

	# 4) Arrays crudos → superficie de triángulos.
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malla


## Arena cerca del mar, pasto en medio y roca en las cimas.
func color_por_altura(y: float) -> Color:
	var arena := Color(0.86, 0.78, 0.55)
	var pasto := Color(0.30, 0.55, 0.22)
	var roca := Color(0.50, 0.47, 0.43)
	# smoothstep(a, b, y) sube suave de 0 (y ≤ a) a 1 (y ≥ b) y lerp mezcla dos colores con ese
	# peso: la playa pasa a pasto entre 0.5 y 2 m, y el pasto a roca entre 6.2 y 7.2 m.
	var color: Color = arena.lerp(pasto, smoothstep(0.5, 2.0, y))
	return color.lerp(roca, smoothstep(6.2, 7.2, y))


## Textura de "grano" de 64×64 pixeles hecha pixel por pixel (Image → ImageTexture).
func crear_textura() -> ImageTexture:
	var imagen := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # semilla fija: la misma textura en cada corrida
	for y in 64:
		for x in 64:
			# Ruido: cada pixel es un gris al azar entre 0.8 y 1. Al multiplicarse por el color
			# del vértice lo oscurece hasta un 20 %: se ven granos de arena o pasto.
			var g: float = rng.randf_range(0.8, 1.0)
			imagen.set_pixel(x, y, Color(g, g, g))
	# Mipmaps: copias de 32×32, 16×16... que la GPU usa de lejos para que el grano no parpadee.
	imagen.generate_mipmaps()
	return ImageTexture.create_from_image(imagen)
