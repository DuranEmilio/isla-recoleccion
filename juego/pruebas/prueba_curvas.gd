extends SceneTree
# Prueba de la matemática de juego/curvas.gd. Se corre con:
# godot --headless --path . --script res://juego/pruebas/prueba_curvas.gd
# Imprime PASS/FAIL por caso y sale con código 1 si algo falla.

const Curvas := preload("res://juego/curvas.gd")

var fallos: int = 0


func revisar(nombre: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + nombre)
	if not ok:
		fallos += 1


func _initialize() -> void:
	var p0 := Vector2(0, 0)
	var p1 := Vector2(0, 4)
	var p2 := Vector2(4, 4)
	var p3 := Vector2(4, 0)
	var p4 := Vector2(8, 2)

	# Bézier: empieza en P0 y termina en P3.
	revisar("Bézier t=0 da P0", Curvas.bezier(p0, p1, p2, p3, 0.0).is_equal_approx(p0))
	revisar("Bézier t=1 da P3", Curvas.bezier(p0, p1, p2, p3, 1.0).is_equal_approx(p3))
	# A mano, t = 0.5: pesos 1/8, 3/8, 3/8, 1/8 → (P0 + 3P1 + 3P2 + P3)/8
	# x = (0 + 0 + 12 + 4)/8 = 2;  z = (0 + 12 + 12 + 0)/8 = 3
	revisar("Bézier t=0.5 da (2, 3)", Curvas.bezier(p0, p1, p2, p3, 0.5).is_equal_approx(Vector2(2, 3)))

	# B-spline: las 4 funciones base suman 1 para cualquier u (partición de la unidad).
	for u: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var b: Array[float] = Curvas.bases_bspline(u)
		revisar("bases B-spline suman 1 en u=%.2f" % u, is_equal_approx(b[0] + b[1] + b[2] + b[3], 1.0))

	# B-spline continua: el final del tramo (P0..P3) es el inicio del tramo (P1..P4).
	# Ambos valen (P1 + 4P2 + P3)/6.
	var fin_tramo: Vector2 = Curvas.bspline(p0, p1, p2, p3, 1.0)
	var inicio_siguiente: Vector2 = Curvas.bspline(p1, p2, p3, p4, 0.0)
	revisar("B-spline continua entre tramos", fin_tramo.is_equal_approx(inicio_siguiente))

	# Curvas cerradas: la vuelta termina donde empieza (el obstáculo no da saltos).
	var anillo := PackedVector2Array([p0, p1, p2, p3, p4, Vector2(6, -3)])
	revisar("Bézier cerrada: t=0 y t=1 dan P0",
		Curvas.bezier_cerrada(anillo, 0.0).is_equal_approx(p0)
		and Curvas.bezier_cerrada(anillo, 1.0).is_equal_approx(p0))
	revisar("B-spline cerrada: t=0 y t=1 coinciden",
		Curvas.bspline_cerrada(anillo, 0.0).is_equal_approx(Curvas.bspline_cerrada(anillo, 1.0)))

	print("Fallos: %d" % fallos)
	quit(1 if fallos > 0 else 0)
