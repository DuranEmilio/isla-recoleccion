extends SceneTree
# Pruebas de la matemática del Personaje (sin ventana, sin teclado).
# Correr desde la carpeta del proyecto:
#   godot --headless --path . --script res://personaje/pruebas/prueba_movimiento.gd
# Imprime PASS/FAIL por prueba y sale con código 1 si alguna falla.
# Usa los valores que tenga personaje.tscn, así que sirve para demostrar un cambio en vivo.

const Personaje := preload("res://personaje/personaje.gd")
const ESCENA := preload("res://personaje/personaje.tscn")

const OBJETIVO := Vector3(10.0, 0.0, 0.0)  # adonde va la cámara en la prueba 4

var fallos: int = 0


func _initialize() -> void:
	var p := ESCENA.instantiate() as Personaje  # solo para leer sus @export

	# 1) Diagonal normalizada: W + D da (1, 0, −1), que mide √2; normalizada mide 1.
	var diagonal := Vector3(1.0, 0.0, -1.0)
	var d := Personaje.normalizar(diagonal)
	revisar("diagonal mide 1", is_equal_approx(d.length(), 1.0),
		"cruda = %.4f, normalizada = %.4f" % [diagonal.length(), d.length()])
	revisar("sin teclas da cero", Personaje.normalizar(Vector3.ZERO) == Vector3.ZERO, "normalizar(0) = 0")

	# 2) Giro: la matriz de rotación R_y(θ) lleva el frente (0, 0, 1) a la dirección d.
	var frente := Basis(Vector3.UP, Personaje.angulo_hacia(d)) * Vector3(0.0, 0.0, 1.0)
	revisar("giro apunta a la dirección", frente.is_equal_approx(d), "R_y(θ)·(0,0,1) = %s" % frente)

	# 3) Salto: la altura máxima casi no cambia con los FPS y se acerca a h = v²/(2g).
	#    Tolerancia: lo que se avanza en un cuadro a la velocidad de salto (v·dt).
	var v := p.velocidad_salto
	var g := p.gravedad
	var h_teorica := v * v / (2.0 * g)
	var h30 := altura_maxima(v, g, 1.0 / 30.0)
	var h120 := altura_maxima(v, g, 1.0 / 120.0)
	var detalle := "30 FPS = %.3f m, 120 FPS = %.3f m, v²/(2g) = %.3f m" % [h30, h120, h_teorica]
	revisar("salto igual a 30 y 120 FPS", absf(h30 - h120) <= v / 30.0, detalle)
	revisar("salto cerca de v²/(2g)", absf(h120 - h_teorica) <= v / 120.0, detalle)

	# 4) Cámara: 1 s persiguiendo un objetivo a 10 m, simulado a 30 y a 120 FPS.
	var k := p.suavizado_camara
	var c30 := camara_tras_un_segundo(k, 30)
	var c120 := camara_tras_un_segundo(k, 120)
	revisar("cámara igual a 30 y 120 FPS", c30.is_equal_approx(c120),
		"30 FPS: x = %.5f, 120 FPS: x = %.5f, falta la fracción e^(−k) = %.5f de los 10 m" % [c30.x, c120.x, exp(-k)])

	# Contraste (no es prueba): lerp con factor FIJO 0.1 por cuadro SÍ depende de los FPS.
	var fijo30 := Vector3.ZERO
	for i in 30:
		fijo30 = fijo30.lerp(OBJETIVO, 0.1)
	var fijo120 := Vector3.ZERO
	for i in 120:
		fijo120 = fijo120.lerp(OBJETIVO, 0.1)
	print("INFO lerp con factor fijo 0.1: 30 FPS: x = %.5f, 120 FPS: x = %.5f (¡distintos!)" % [fijo30.x, fijo120.x])

	p.free()
	print("RESULTADO: ", "PASS" if fallos == 0 else "FAIL (%d)" % fallos)
	quit(1 if fallos > 0 else 0)


func revisar(nombre: String, ok: bool, detalle: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", nombre, detalle])
	if not ok:
		fallos += 1


# Simula un salto igual que personaje.gd: el cuadro del salto pone vel_y = v; cada
# cuadro mueve y += vel_y·dt (eso hace move_and_slide) y luego aplica la gravedad.
func altura_maxima(v: float, g: float, dt: float) -> float:
	var y := 0.0
	var vel_y := v
	while vel_y > 0.0:  # mientras suba; cuando vel_y ≤ 0 ya pasó la cima
		y += vel_y * dt
		vel_y = Personaje.aplicar_gravedad(vel_y, g, dt)
	return y


# La cámara empieza en el origen y persigue OBJETIVO durante 1 s dividido en `fps` cuadros.
func camara_tras_un_segundo(k: float, fps: int) -> Vector3:
	var c := Vector3.ZERO
	for i in fps:
		c = Personaje.seguir(c, OBJETIVO, k, 1.0 / fps)
	return c
