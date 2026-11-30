extends SceneTree
# Pruebas de la animación por cuadros clave del Personaje. Correr desde la carpeta del proyecto:
#   godot --headless --path . --script res://personaje/pruebas/prueba_animacion.gd
# Imprime PASS/FAIL por prueba y sale con código 1 si alguna falla. Tarda ~2 s
# porque las últimas pruebas juegan de verdad la escena de prueba (con teclas simuladas).

const Personaje := preload("res://personaje/personaje.gd")
const ESCENA := preload("res://personaje/pruebas/prueba_personaje.tscn")

var fallos: int = 0


func _initialize() -> void:
	var escena := ESCENA.instantiate()
	root.add_child(escena)
	await process_frame  # deja que corra _ready (ahí se llenan las variables @onready)
	var p := escena.get_node("Personaje") as Personaje
	var anim := p.animacion
	var pierna_izq := p.get_node("Cuerpo/PiernaIzq") as Node3D

	# 1) Las animaciones existen; las de movimiento se repiten en ciclo (loop).
	for nombre in ["quieto", "caminar", "correr"]:
		var existe := anim.has_animation(nombre)
		revisar("'%s' existe y es ciclo" % nombre,
			existe and anim.get_animation(nombre).loop_mode == Animation.LOOP_LINEAR,
			"dura %.2f s y se repite" % anim.get_animation(nombre).length if existe else "no existe")
	revisar("'saltar' existe (pose, sin ciclo)", anim.has_animation("saltar")
		and anim.get_animation("saltar").loop_mode == Animation.LOOP_NONE, "se queda en la pose mientras está en el aire")

	# 2) Caminar alterna: en t = 0 y a la mitad, las piernas tienen signos opuestos
	#    y cada brazo va contrario a la pierna de su lado.
	var caminar := anim.get_animation("caminar")
	for t in [0.0, caminar.length / 2.0]:
		var pi := angulo_x(caminar, "PiernaIzq", t)
		var pd := angulo_x(caminar, "PiernaDer", t)
		var bi := angulo_x(caminar, "BrazoIzq", t)
		var bd := angulo_x(caminar, "BrazoDer", t)
		revisar("caminar alterna en t = %.1f s" % t, pi * pd < 0.0 and pi * bi < 0.0 and pd * bd < 0.0,
			"pierna izq %.2f, der %.2f; brazo izq %.2f, der %.2f (rad)" % [pi, pd, bi, bd])

	# 3) Avanza con el tiempo, no por cuadros: 0.9 s en 30 FPS o en 120 FPS deja la
	#    misma pose. Y como el ciclo dura 0.8 s, tras 0.9 s va en 0.9 − 0.8 = 0.1 s.
	var t30 := caminar(anim, 0.9, 30)
	var giro30 := pierna_izq.rotation.x
	var t120 := caminar(anim, 0.9, 120)
	var giro120 := pierna_izq.rotation.x
	var detalle := "30 FPS: t = %.4f s, pierna %.4f rad; 120 FPS: t = %.4f s, pierna %.4f rad" % [t30, giro30, t120, giro120]
	revisar("tras 0.9 s el ciclo volvió a empezar", is_equal_approx(t120, 0.9 - caminar.length) and anim.is_playing(), detalle)
	revisar("misma pose a 30 y 120 FPS", absf(t30 - t120) < 0.001 and absf(giro30 - giro120) < 0.001, detalle)
	anim.stop()

	# 4) La regla que elige la animación.
	revisar("elegir_animacion", Personaje.elegir_animacion(0.0, true) == "quieto"
		and Personaje.elegir_animacion(6.0, true) == "caminar"
		and Personaje.elegir_animacion(6.0, false) == "saltar", "(0, piso) quieto; (6, piso) caminar; (6, aire) saltar")

	# 5) Jugando: quieto → caminar con tecla → pausa → quieto → saltar.
	await esperar(20)
	revisar("sin teclas: quieto", anim.current_animation == "quieto", anim.current_animation)
	Input.action_press("mover_derecha")
	await esperar(20)
	revisar("con D: caminar", anim.current_animation == "caminar", anim.current_animation)

	# 6) Pausa del árbol (lo que hace Juego al terminar): la animación no avanza.
	paused = true
	var antes := anim.current_animation_position
	for i in 10:
		await process_frame
	revisar("en pausa la animación se detiene", anim.current_animation_position == antes,
		"posición antes %.4f s, después %.4f s" % [antes, anim.current_animation_position])
	paused = false

	Input.action_release("mover_derecha")
	await esperar(20)
	revisar("al soltar: quieto", anim.current_animation == "quieto", anim.current_animation)
	Input.action_press("saltar")
	await esperar(10)
	Input.action_release("saltar")
	revisar("en el aire: saltar", anim.current_animation == "saltar", anim.current_animation)

	print("RESULTADO: ", "PASS" if fallos == 0 else "FAIL (%d)" % fallos)
	quit(1 if fallos > 0 else 0)


func revisar(nombre: String, ok: bool, detalle: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", nombre, detalle])
	if not ok:
		fallos += 1


# Ángulo X (balanceo adelante/atrás) de una articulación en el tiempo t, interpolado entre claves.
func angulo_x(a: Animation, articulacion: String, t: float) -> float:
	var pista := a.find_track(NodePath("Cuerpo/%s:rotation" % articulacion), Animation.TYPE_VALUE)
	return (a.value_track_interpolate(pista, t) as Vector3).x


# Reproduce "caminar" desde 0 y lo avanza `segundos` a `fps` cuadros por segundo.
func caminar(anim: AnimationPlayer, segundos: float, fps: int) -> float:
	anim.stop()
	anim.play("caminar")
	for i in roundi(segundos * fps):
		anim.advance(1.0 / fps)
	return anim.current_animation_position


func esperar(cuadros_de_fisica: int) -> void:
	for i in cuadros_de_fisica:
		await physics_frame
