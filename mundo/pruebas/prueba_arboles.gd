extends SceneTree
# Prueba de los árboles fractales. Correr con:
#   godot --headless --path . --script res://mundo/pruebas/prueba_arboles.gd
# Imprime PASS/FAIL por cada comprobación y sale con código 1 si alguna falla.

const Arboles = preload("res://mundo/arboles.gd")
const VERTICES_POR_RAMA: int = 12  # tetraedro: 4 triángulos × 3 vértices

var fallas: int = 0


func comprobar(nombre: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + nombre)
	if not ok:
		fallas += 1


func _initialize() -> void:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	root.add_child(mundo)
	await process_frame
	var arboles: MeshInstance3D = mundo.get_node("Arboles")
	var cuantos: int = Arboles.POSICIONES.size()
	var b: int = Arboles.HIJOS

	comprobar("entre 8 y 15 árboles (hay %d)" % cuantos, cuantos >= 8 and cuantos <= 15)

	# Cada árbol: sobre tierra y fuera de las zonas reservadas del contrato.
	var mal_puestos: int = 0
	for p: Vector2 in Arboles.POSICIONES:
		var en_obstaculo_1: bool = p.x >= -19 and p.x <= -5 and p.y >= -16 and p.y <= -4
		var en_obstaculo_2: bool = p.x >= 5 and p.x <= 20 and p.y >= -20 and p.y <= -4
		if mundo.altura(p.x, p.y) <= 0.0 or en_obstaculo_1 or en_obstaculo_2 or p.length() < 4.0:
			mal_puestos += 1
	comprobar("todos sobre tierra y fuera de las zonas reservadas", mal_puestos == 0)

	# Conteo de ramas: con b hijas por rama hay b^k ramas en el nivel k
	# y (b^(n+1) − 1)/(b − 1) en total con niveles 0..n.
	for n in range(0, 5):
		arboles.niveles = n
		var por_arbol: int = int((pow(b, n + 1) - 1) / (b - 1))
		var vertices: int = arboles.crear_malla().surface_get_array_len(0)
		comprobar("niveles = %d: %d ramas por árbol según la fórmula; en la malla hay %d" % [n, por_arbol, vertices / float(VERTICES_POR_RAMA * cuantos)],
			vertices == por_arbol * VERTICES_POR_RAMA * cuantos)

	print("RESULTADO: " + ("PASS" if fallas == 0 else "FAIL (%d)" % fallas))
	quit(0 if fallas == 0 else 1)
