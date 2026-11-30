extends SceneTree
# Prueba de juego.gd y hud.gd: transiciones de la máquina de estados, posiciones de los
# recolectables y color del tiempo. Se corre con:
# godot --headless --path . --script res://juego/pruebas/prueba_juego.gd
# Imprime PASS/FAIL por caso y sale con código 1 si algo falla.

const Juego := preload("res://juego/juego.gd")
const Hud := preload("res://juego/hud.gd")
const ESCENA_JUEGO := preload("res://juego/juego.tscn")

var fallos: int = 0


func revisar(nombre: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + nombre)
	if not ok:
		fallos += 1


# Un Juego nuevo con un "jugador" de prueba (Node3D en el grupo jugador) a la altura y_jugador.
# El jugador va primero porque Juego lo busca en su _ready.
func nuevo_juego(y_jugador: float) -> Juego:
	var jugador := Node3D.new()
	jugador.add_to_group("jugador")
	jugador.position = Vector3(0, y_jugador, 0)
	root.add_child(jugador)
	var juego: Juego = ESCENA_JUEGO.instantiate()
	root.add_child(juego)
	return juego


# Quita la pausa y borra todo lo que creó el caso anterior.
func limpiar() -> void:
	paused = false
	for nodo in root.get_children():
		nodo.free()


func esperar_cuadros(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	await process_frame  # el árbol termina de arrancar

	# --- Recolectables: al menos 10, sobre tierra y fuera de las zonas reservadas (CONTRATOS.md).
	var juego: Juego = nuevo_juego(1.0)
	var jugador: Node3D = root.get_child(0)
	var recolectables: Array[Node] = get_nodes_in_group("recolectables")
	revisar("hay al menos 10 recolectables (%d)" % recolectables.size(), recolectables.size() >= 10)
	var mundo: Node = load("res://mundo/mundo.tscn").instantiate()  # solo para usar su fórmula altura()
	for r: Node3D in recolectables:
		var x: float = r.position.x
		var z: float = r.position.z
		var en_zona: bool = (x >= -19 and x <= -5 and z >= -16 and z <= -4) \
			or (x >= 5 and x <= 20 and z >= -20 and z <= -4) \
			or x * x + z * z < 4.0 * 4.0
		revisar("recolectable en (%d, %d): sobre tierra y fuera de zonas" % [x, z],
			mundo.altura(x, z) > 0.5 and not en_zona)
	mundo.free()

	# --- JUGANDO → GANASTE al recoger todos. Se simula que el jugador toca cada uno.
	for i in 9:
		recolectables[i]._al_entrar_cuerpo(jugador)
	await esperar_cuadros(2)
	revisar("con 9 de 10 sigue JUGANDO", juego.estado == Juego.Estado.JUGANDO and juego.puntos == 9)
	recolectables[9]._al_entrar_cuerpo(jugador)
	await esperar_cuadros(2)
	revisar("recoger 10/10 lleva a GANASTE y pausa", juego.estado == Juego.Estado.GANASTE and paused)
	revisar("los recolectables recogidos desaparecen", get_nodes_in_group("recolectables").is_empty())
	# En pausa los obstáculos no se mueven (son PAUSABLE aunque Juego sea ALWAYS).
	var obstaculo: Node3D = get_first_node_in_group("obstaculos")
	var antes: Vector3 = obstaculo.global_position
	await esperar_cuadros(10)
	revisar("en pausa los obstáculos no se mueven", obstaculo.global_position == antes)
	limpiar()

	# --- Sin eventos sigue JUGANDO y el tiempo baja.
	juego = nuevo_juego(1.0)
	await esperar_cuadros(5)
	revisar("sin eventos sigue JUGANDO y corre el tiempo",
		juego.estado == Juego.Estado.JUGANDO and not paused and juego.tiempo_restante < juego.tiempo_limite)
	limpiar()

	# --- JUGANDO → PERDISTE cuando el tiempo llega a 0.
	juego = nuevo_juego(1.0)
	juego.tiempo_restante = 0.001
	await esperar_cuadros(2)
	revisar("tiempo 0 lleva a PERDISTE", juego.estado == Juego.Estado.PERDISTE and paused
		and juego.motivo == "Se acabó el tiempo")
	limpiar()

	# --- JUGANDO → PERDISTE cuando un obstáculo emite toco_jugador.
	juego = nuevo_juego(1.0)
	get_first_node_in_group("obstaculos").toco_jugador.emit()
	await esperar_cuadros(2)
	revisar("toco_jugador lleva a PERDISTE", juego.estado == Juego.Estado.PERDISTE and paused
		and juego.motivo == "Te tocó un obstáculo")
	limpiar()

	# --- JUGANDO → PERDISTE cuando el jugador cae al agua (y < −0.5).
	juego = nuevo_juego(-1.0)
	await esperar_cuadros(2)
	revisar("caer al agua lleva a PERDISTE", juego.estado == Juego.Estado.PERDISTE and paused
		and juego.motivo == "Caíste al agua")
	limpiar()

	# --- Color del tiempo (HSV): tono H = 1/3 (verde) lleno, 1/6 (amarillo) a la mitad, 0 (rojo) vacío.
	var lleno: Color = Hud.color_tiempo(1.0)
	var mitad: Color = Hud.color_tiempo(0.5)
	var vacio: Color = Hud.color_tiempo(0.0)
	revisar("tiempo lleno es verde (H = 1/3)", is_equal_approx(lleno.h, 1.0 / 3.0) and lleno.g > lleno.r)
	revisar("tiempo a la mitad es amarillo (H = 1/6)", is_equal_approx(mitad.h, 1.0 / 6.0))
	revisar("tiempo en 0 es rojo (H = 0)", is_equal_approx(vacio.h, 0.0) and vacio.r > vacio.g)

	print("Fallos: %d" % fallos)
	quit(1 if fallos > 0 else 0)
