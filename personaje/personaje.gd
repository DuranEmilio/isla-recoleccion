extends CharacterBody3D
# Personaje: camina con el teclado, salta con gravedad propia, se anima por
# cuadros clave y lo sigue una cámara suavizada. La matemática está en funciones "static" pequeñas (al final)
# para que personaje/pruebas/prueba_movimiento.gd las pueda probar sin jugar.

## Rapidez al caminar, en m/s.
@export var velocidad: float = 6.0
## Aceleración hacia abajo, en m/s². Mayor que 9.8 para que el salto no se sienta flotado.
@export var gravedad: float = 20.0
## Velocidad hacia arriba al saltar, en m/s. Altura máxima h = v²/(2g) = 8²/(2·20) = 1.6 m.
@export var velocidad_salto: float = 8.0
## Posición de la cámara respecto a los pies: 3.5 m arriba (y) y 6 m detrás (+z).
@export var desplazamiento_camara: Vector3 = Vector3(0.0, 3.5, 6.0)
## k del suavizado, en 1/s. Más grande = la cámara alcanza más rápido. Cada segundo queda e^(−k) de la distancia.
@export var suavizado_camara: float = 5.0

@onready var camara: Camera3D = $Camara
@onready var cuerpo: Node3D = $Cuerpo
@onready var animacion: AnimationPlayer = $Animacion


func _ready() -> void:
	# main.gd nos sube al terreno DESPUÉS de este _ready. Por eso la cámara se
	# coloca "diferida" (al final del cuadro), ya con la posición correcta.
	_colocar_camara.call_deferred()


func _physics_process(delta: float) -> void:
	# 1) Entrada: cada eje vale (tecla positiva − tecla negativa) ∈ {−1, 0, 1}.
	#    "Adelante" es −Z porque la cámara está en +Z mirando hacia −Z.
	var entrada := Vector3(
		Input.get_action_strength("mover_derecha") - Input.get_action_strength("mover_izquierda"),
		0.0,
		Input.get_action_strength("mover_atras") - Input.get_action_strength("mover_adelante"))
	var direccion := normalizar(entrada)

	# 2) Velocidad horizontal = dirección (longitud 1) × rapidez: igual en recto y en diagonal.
	velocity.x = direccion.x * velocidad
	velocity.z = direccion.z * velocidad

	# 3) Salto y gravedad (en m/s; move_and_slide multiplica por delta al mover).
	if is_on_floor():
		if Input.is_action_just_pressed("saltar"):
			velocity.y = velocidad_salto
	else:
		velocity.y = aplicar_gravedad(velocity.y, gravedad, delta)

	# Mueve: posición += velocity · delta, y resuelve choques con el piso (capa 1).
	move_and_slide()

	# 4) Giro: solo el muñeco (Cuerpo) gira sobre Y para mirar hacia donde camina.
	if direccion != Vector3.ZERO:
		cuerpo.rotation.y = angulo_hacia(direccion)

	# 5) Cámara: persigue el punto "detrás y arriba" con suavizado, y mira al pecho.
	#    Va en el mismo paso de física que el cuerpo para que no tiemble.
	var objetivo := global_position + desplazamiento_camara
	camara.global_position = seguir(camara.global_position, objetivo, suavizado_camara, delta)
	camara.look_at(global_position + Vector3.UP)

	# 6) Animación según la rapidez horizontal |(vx, vz)| y si pisa el suelo.
	#    play() con la animación que ya suena no la reinicia: solo la sigue.
	var rapidez := Vector2(velocity.x, velocity.z).length()
	animacion.play(elegir_animacion(rapidez, is_on_floor()))


# Pone la cámara directo en su lugar (sin suavizado), solo al empezar.
func _colocar_camara() -> void:
	camara.global_position = global_position + desplazamiento_camara
	camara.look_at(global_position + Vector3.UP)


# ---------------------------------------------------------------------------
# Matemática (funciones puras: no leen el teclado ni la escena)
# ---------------------------------------------------------------------------

## Devuelve la entrada con longitud 1 (misma dirección), o cero si no hay teclas.
## Sin esto, la diagonal (1, 0, −1) mide √2 ≈ 1.41: iría 41 % más rápido.
static func normalizar(v: Vector3) -> Vector3:
	if v.length() > 0.0:
		return v.normalized()  # v / |v|, con |v| = √(x² + y² + z²)
	return Vector3.ZERO  # sin teclas no hay dirección (y evitamos dividir entre 0)


## Un paso de gravedad: en dt segundos la velocidad vertical baja g·dt (m/s).
static func aplicar_gravedad(vel_y: float, g: float, dt: float) -> float:
	return vel_y - g * dt


## Ángulo sobre Y para que el frente del muñeco (+Z local) apunte hacia d.
## La rotación R_y(θ) lleva (0, 0, 1) a (sen θ, 0, cos θ); con θ = atan2(x, z) eso es d / |d|.
static func angulo_hacia(d: Vector3) -> float:
	return atan2(d.x, d.z)


## Suavizado exponencial: avanza la fracción 1 − e^(−k·dt) de lo que falta.
## Tras t segundos falta e^(−k·t) del camino, sin importar en cuántos cuadros se dividió t.
static func seguir(actual: Vector3, objetivo: Vector3, k: float, dt: float) -> Vector3:
	var factor := 1.0 - exp(-k * dt)
	return actual.lerp(objetivo, factor)  # actual + (objetivo − actual) · factor


## Qué animación toca: en el aire "saltar"; en el piso, "quieto" si la rapidez es casi 0 y si no "caminar".
static func elegir_animacion(rapidez: float, en_piso: bool) -> String:
	if not en_piso:
		return "saltar"
	if rapidez < 0.1:  # m/s: menos que esto cuenta como quieto
		return "quieto"
	return "caminar"
