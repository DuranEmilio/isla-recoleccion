extends RefCounted
# Curvas cúbicas evaluadas a mano (sin Curve3D ni bezier_interpolate de Godot).
# Trabajan en el plano XZ: cada punto es Vector2(x, z). La altura la pone quien las usa.
# Uso: const Curvas := preload("res://juego/curvas.gd") y luego Curvas.bezier(...).


## Bézier cúbica con polinomios de Bernstein, t en [0, 1]:
## B(t) = (1-t)³·P0 + 3(1-t)²t·P1 + 3(1-t)t²·P2 + t³·P3
static func bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var s: float = 1.0 - t
	# Cada término es el peso de un punto; los 4 pesos suman ((1-t) + t)³ = 1.
	# En t = 0 solo pesa P0 y en t = 1 solo pesa P3: la curva empieza y termina en ellos.
	return s * s * s * p0 + 3.0 * s * s * t * p1 + 3.0 * s * t * t * p2 + t * t * t * p3


## Funciones base de la B-spline cúbica uniforme, u en [0, 1].
## Son las 4 entradas del vector [u³ u² u 1] · (1/6)·M (columna j de M → base bj), con
## M = [[-1, 3, -3, 1], [3, -6, 3, 0], [-3, 0, 3, 0], [1, 4, 1, 0]].
static func bases_bspline(u: float) -> Array[float]:
	return [
		(1.0 - u) ** 3 / 6.0,                                  # b0
		(3.0 * u ** 3 - 6.0 * u ** 2 + 4.0) / 6.0,             # b1
		(-3.0 * u ** 3 + 3.0 * u ** 2 + 3.0 * u + 1.0) / 6.0,  # b2
		u ** 3 / 6.0,                                          # b3
	]


## Un tramo de B-spline cúbica uniforme: S(u) = b0·P0 + b1·P1 + b2·P2 + b3·P3.
## No pasa por los puntos: en u = 0 vale (P0 + 4P1 + P2)/6, cerca de P1.
static func bspline(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var b: Array[float] = bases_bspline(u)
	return b[0] * p0 + b[1] * p1 + b[2] * p2 + b[3] * p3


## Curva Bézier cerrada hecha de tramos cúbicos, t en [0, 1] = una vuelta.
## Tramo i usa P(3i), P(3i+1), P(3i+2), P(3i+3); el último regresa a P0.
## Necesita un número de puntos múltiplo de 3. Pasa por P0, P3, P6, ...
static func bezier_cerrada(p: PackedVector2Array, t: float) -> Vector2:
	var tramos: int = floori(p.size() / 3.0)
	var s: float = t * tramos           # parte entera = número de tramo
	var i: int = mini(floori(s), tramos - 1)  # mini: t = 1 cae en el último tramo
	var u: float = s - i                # parte fraccionaria = t local dentro del tramo
	var k: int = 3 * i
	return bezier(p[k], p[k + 1], p[k + 2], p[(k + 3) % p.size()], u)


## Curva B-spline cerrada, t en [0, 1] = una vuelta. Con n puntos hay n tramos:
## el tramo i usa P(i), P(i+1), P(i+2), P(i+3), con índices módulo n para cerrar el ciclo.
static func bspline_cerrada(p: PackedVector2Array, t: float) -> Vector2:
	var n: int = p.size()
	var s: float = t * n
	var i: int = mini(floori(s), n - 1)
	var u: float = s - i
	return bspline(p[i], p[(i + 1) % n], p[(i + 2) % n], p[(i + 3) % n], u)
