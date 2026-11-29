# Defensa · Personaje: movimiento, salto y cámara

Archivos:
- `personaje/personaje.gd`: el código (este documento cita sus líneas).
- `personaje/personaje.tscn`: el muñeco, su colisión y su cámara.
- `personaje/pruebas/prueba_personaje.tscn`: escena para probarlo sola (piso y dos cajas).
- `personaje/pruebas/prueba_movimiento.gd`: pruebas automáticas de la matemática.

## Qué hace la pieza

Con W/A/S/D (o las flechas) el muñeco camina a la misma rapidez en cualquier dirección, también en diagonal. Con Espacio salta: sube y cae por una gravedad que programamos nosotros. Gira para mirar hacia donde camina. Una cámara en perspectiva lo sigue desde atrás y arriba, con un pequeño retraso suave, y siempre lo mira.

Árbol de nodos (`personaje.tscn`):
```
Personaje (CharacterBody3D, grupo "jugador", capa 2, máscara 1)  ← origen en los pies
├── Forma (CollisionShape3D, cápsula de 1.8 m, centrada en y = 0.9)
├── Cuerpo (Node3D)  ← solo esto gira
│   ├── PiernaIzq / PiernaDer (pivote en la cadera, y = 0.8) → Malla
│   ├── Torso
│   ├── BrazoIzq / BrazoDer (pivote en el hombro, y = 1.35) → Malla
│   └── Cabeza → OjoIzq, OjoDer   (los ojos marcan el frente: +Z local)
└── Camara (Camera3D, top_level = true)
```
Las piernas y brazos tienen el pivote en la articulación para animarlos después (por ahora no se animan).

Valores por defecto (los `@export` de `personaje.gd:7-15`; se cambian en el Inspector o en el código):

| Variable | Valor | Unidad | Para qué |
|---|---|---|---|
| `velocidad` | 6 | m/s | rapidez al caminar |
| `gravedad` | 20 | m/s² | qué tan rápido cae |
| `velocidad_salto` | 8 | m/s | impulso del salto |
| `desplazamiento_camara` | (0, 3.5, 6) | m | dónde va la cámara respecto a los pies |
| `suavizado_camara` | 5 | 1/s | qué tan rápido alcanza la cámara |

Todo pasa en `_physics_process(delta)` (`personaje.gd:27`). `delta` son los segundos que duró el paso de física (1/60 s normalmente).

---

## 1. Movimiento normalizado

**Idea.** Cada tecla aporta a un eje: derecha − izquierda en X, atrás − adelante en Z. "Adelante" es −Z porque la cámara está en +Z mirando hacia −Z.

`personaje.gd:30-33`:
```
entrada = (derecha − izquierda, 0, atrás − adelante)
```
Con W + D sale (1, 0, −1). Su longitud es √(1² + 0² + 1²) = √2 ≈ 1.41. Si la multiplicáramos tal cual por la velocidad, en diagonal iría 41 % más rápido.

**Normalizar** = dividir el vector entre su longitud: misma dirección, longitud 1.

  v̂ = v / |v|,  con |v| = √(x² + y² + z²)

(1, 0, −1) / √2 = (0.707, 0, −0.707), que mide 1.

**Dónde:** la normalización está en `normalizar()` (`personaje.gd:73-76`). La línea que normaliza es `personaje.gd:75` (`v.normalized()`). Antes se revisa que la longitud sea > 0: sin teclas el vector es (0, 0, 0) y no se puede dividir entre 0, así que devuelve cero (`personaje.gd:76`). Se usa en `personaje.gd:34`.

No usamos `Input.get_vector()` porque normaliza por dentro y no se vería dónde ocurre.

Luego la velocidad horizontal es dirección × rapidez (`personaje.gd:37-38`): siempre mide `velocidad` (6 m/s), recto o en diagonal.

## 2. Salto y gravedad

**Física.** Con aceleración constante −g, saliendo hacia arriba con velocidad v₀:
- velocidad: v(t) = v₀ − g·t
- altura: y(t) = v₀·t − ½·g·t²

En la cima la velocidad es 0 → t_cima = v₀/g. Sustituyendo en y(t):

  **h = v₀²/(2g)**

Con v₀ = 8 y g = 20: h = 64/40 = **1.6 m**. Tiempo de subida 8/20 = 0.4 s; tiempo en el aire 2·v₀/g = 0.8 s.

**Código** (`personaje.gd:41-48`):
- En el piso y con Espacio: `velocity.y = velocidad_salto` (`:43`). Solo se puede saltar si `is_on_floor()` (`:41`), así no hay saltos en el aire.
- En el aire: `velocity.y = aplicar_gravedad(velocity.y, gravedad, delta)` (`:45`), que hace `vel_y − g·dt` (`personaje.gd:80-81`). Es lo mismo que `velocity.y -= gravedad * delta`, separado en una función para poder probarlo.
- `move_and_slide()` (`:48`) mueve: posición += velocity·delta, y detiene al cuerpo contra el piso.

**¿Por qué no depende de los FPS?** g está en m/s². En un paso de dt segundos la velocidad cambia g·dt. Si un cuadro dura el doble, la velocidad baja el doble en ese cuadro, así que lo que baja en **un segundo** siempre es g. Sin el `delta` (restar g cada cuadro), a 120 FPS caería 4 veces más rápido que a 30 FPS.

**¿Por qué la prueba da 1.733 m a 30 FPS y 1.633 m a 120 FPS y no exactamente 1.6?** El código usa una sola velocidad durante todo el cuadro, pero la real va bajando dentro del cuadro. Eso se llama método de Euler, y su error es más o menos medio cuadro de avance: v₀·dt/2 (8·(1/30)/2 = 0.133 m; 8·(1/120)/2 = 0.033 m). El error es proporcional a dt: con 4 veces más FPS, el error es 4 veces menor, y tiende a 0. En el juego la física corre a 60 pasos fijos por segundo (aunque el monitor dibuje a otra velocidad), así que la altura real es siempre 1.6 + 0.067 ≈ 1.67 m.

## 3. Giro del personaje (matriz de rotación)

Solo gira el nodo `Cuerpo` (`personaje.gd:51-52`) y solo si hay dirección (si no, se quedaría mirando a 0°).

**Ángulo:** θ = atan2(d.x, d.z) (`personaje.gd:86-87`). `atan2` usa los signos de x y de z para dar el ángulo correcto en los 4 cuadrantes y no divide entre cero cuando z = 0 (con `atan(x/z)` fallaría).

**Matriz.** Girar θ sobre el eje Y es multiplicar por:

```
        ⎡  cos θ   0   sen θ ⎤
R_y(θ) = ⎢    0     1     0   ⎥
        ⎣ −sen θ   0   cos θ ⎦
```

Cada columna dice a dónde va cada eje local: X local → (cos θ, 0, −sen θ), Y no cambia (por eso gira "sobre" Y), Z local → (sen θ, 0, cos θ).

El frente del muñeco es +Z local (ahí están los ojos). Al girar:

  R_y(θ)·(0, 0, 1) = (sen θ, 0, cos θ)

Y como θ = atan2(d.x, d.z), sen θ = d.x/|d| y cos θ = d.z/|d|: el frente queda apuntando justo a la dirección d.

Ejemplos:
- D (derecha): d = (1, 0, 0) → θ = atan2(1, 0) = 90° → frente (1, 0, 0).
- S (hacia la cámara): d = (0, 0, 1) → θ = 0° → frente (0, 0, 1): nos mira.
- W + D: d = (0.707, 0, −0.707) → θ = 135°.

Godot guarda esta matriz en `cuerpo.transform.basis`. `rotation.y = θ` la construye por nosotros, y la prueba 2 (`prueba_movimiento.gd:26-28`) la multiplica a mano para comprobarlo: `Basis(Vector3.UP, θ) * (0, 0, 1)` da la dirección.

## 4. Cámara que sigue con suavizado

**Proyección en perspectiva:** `Camera3D` en modo perspectiva (el de por defecto), FOV vertical de 75°. Lo lejano se ve más chico: un punto se proyecta como x_pantalla = f·x/z, con f = 1/tan(FOV/2).

**No hereda la transformación** (`top_level = true`, `personaje.tscn:101`). Si fuera hija normal, se movería pegada al personaje y no habría suavizado. Con `top_level` su posición es global y la movemos nosotros.

**Objetivo:** posición del personaje + `desplazamiento_camara` = 3.5 m arriba y 6 m detrás (`personaje.gd:56`). No rota con el personaje: es un desplazamiento fijo en el mundo, por eso "adelante" siempre es hacia el fondo de la pantalla.

**Suavizado** (`personaje.gd:92-94`):

  factor = 1 − e^(−k·dt)
  cámara = lerp(cámara, objetivo, factor) = cámara + (objetivo − cámara)·factor

En cada paso avanza la fracción `factor` de lo que le falta. Se usa en `personaje.gd:57`.

**Mirar:** `look_at(pies + (0, 1, 0))` apunta la cámara al pecho (`personaje.gd:58`).

**Al empezar** (`personaje.gd:21-24` y `:62-64`), la cámara se pone directo en su lugar. Usa `call_deferred` porque `main.gd` sube al personaje al terreno *después* de su `_ready`; si no, la cámara arrancaría dentro del terreno y "volaría" hasta su lugar.

### ¿Por qué un `lerp` con factor constante SÍ depende de los FPS?

Con factor fijo α (por ejemplo 0.1) cada cuadro queda (1 − α) de la distancia. Tras n cuadros queda (1 − α)ⁿ. En un segundo hay F cuadros:
- 30 FPS: 0.9³⁰ ≈ 0.042 → falta 4.2 %
- 120 FPS: 0.9¹²⁰ ≈ 0.000003 → ya llegó

Con más FPS la cámara es más rápida. La prueba lo imprime: 9.576 m contra 9.99997 m.

### ¿Por qué 1 − e^(−k·dt) no depende?

Cada cuadro queda e^(−k·dt) de la distancia. En un segundo hay F cuadros de dt = 1/F:

  (e^(−k·dt))^F = e^(−k·F·dt) = e^(−k·1)

F·dt siempre es 1 segundo, así que lo que falta tras t segundos es **e^(−k·t)** a cualquier FPS. Con k = 5: e^(−5) ≈ 0.0067 → falta 0.67 %.

Además es exacto: es la solución de dc/dt = k·(objetivo − c), "la velocidad de la cámara es proporcional a lo que le falta". Por eso k es una velocidad: la cámara se mueve a k × (distancia que falta) m/s. Medidas útiles: vida media ln 2 / k ≈ 0.14 s (tarda eso en recorrer la mitad); caminando a v la cámara se retrasa unos v/k = 6/5 = 1.2 m.

---

## 5. Pruebas (y cómo demostrar en vivo)

```
cd isla-recoleccion
godot --headless --path . --script res://personaje/pruebas/prueba_movimiento.gd
```
Salida actual:
```
PASS diagonal mide 1: cruda = 1.4142, normalizada = 1.0000
PASS sin teclas da cero: normalizar(0) = 0
PASS giro apunta a la dirección: R_y(θ)·(0,0,1) = (0.707107, 0.0, -0.707107)
PASS salto igual a 30 y 120 FPS: 30 FPS = 1.733 m, 120 FPS = 1.633 m, v²/(2g) = 1.600 m
PASS salto cerca de v²/(2g): 30 FPS = 1.733 m, 120 FPS = 1.633 m, v²/(2g) = 1.600 m
PASS cámara igual a 30 y 120 FPS: 30 FPS: x = 9.93262, 120 FPS: x = 9.93262, falta la fracción e^(−k) = 0.00674 de los 10 m
INFO lerp con factor fijo 0.1: 30 FPS: x = 9.57609, 120 FPS: x = 9.99997 (¡distintos!)
RESULTADO: PASS
```
Las pruebas llaman a las mismas funciones del personaje (`normalizar`, `angulo_hacia`, `aplicar_gravedad`, `seguir`) y simulan 1 segundo partido en 30 cuadros y en 120 cuadros. **Así se demuestra que no dependen de los FPS:** el mismo tiempo, en distintas cantidades de cuadros, da el mismo resultado. Leen los valores de `personaje.tscn`, así que después de un cambio en vivo se vuelven a correr y muestran los números nuevos.

- Salto (`prueba_movimiento.gd:30-39`, simulación en `:70-76`): la tolerancia es lo que se avanza en un cuadro a velocidad de salto (v·dt): el error de Euler explicado arriba.
- Cámara (`:41-46`, simulación en `:80-84`): debe dar el mismo número a 30 y a 120 FPS.
- Contraste (`:48-55`): el lerp de factor fijo, para enseñar el problema.

Para verlo jugando: abre `personaje/pruebas/prueba_personaje.tscn` y presiona **F6** (ejecutar escena actual). La caja baja mide 1 m (se alcanza con el salto de 1.6 m), la alta 2 m (no se alcanza).

---

## 6. Hechizo Mutador (cambios en vivo probables)

### a) «Duplica la velocidad de la cámara al seguirte sin que cambie con los FPS, y demuéstralo»
1. En `personaje.gd:15` cambia `suavizado_camara` de `5.0` a `10.0` (o en el Inspector del nodo Personaje).
2. Por qué basta: la cámara se mueve a k × (lo que falta), así que el doble de k es el doble de velocidad a cualquier distancia. Lo que falta tras 1 s pasa de e^(−5) = 0.67 % a e^(−10) = 0.0045 %; el retraso al caminar pasa de 1.2 m a 0.6 m; la vida media de 0.14 s a 0.07 s.
3. Sigue sin depender de los FPS porque k está dentro de e^(−k·dt): el dt sigue ahí.
4. Demostración: corre la prueba. «cámara igual a 30 y 120 FPS» sale PASS y ahora dice `falta la fracción e^(−k) = 0.00005`.
5. Error típico: duplicar el factor del lerp (`2 * (1 − e^(−k·dt))`). Eso no es duplicar k: vuelve a depender (un poco) de los FPS y, a pocos FPS, el factor puede pasar de 1 y la cámara se pasaría del objetivo.

### b) «Haz que el salto sea más corto sin tocar la gravedad»
De h = v²/(2g) se despeja **v = √(2·g·h)**. Con g = 20:

| Altura deseada h | v = √(40·h) |
|---|---|
| 1.6 m (actual) | 8.00 |
| 1.0 m | 6.32 |
| 0.8 m (la mitad) | 5.66 (= 8/√2) |
| 0.5 m | 4.47 |

1. Cambia `velocidad_salto` en `personaje.gd:11` (o en el Inspector), por ejemplo a `6.32` para 1 m.
2. Ojo: la altura va con el **cuadrado** de v. Para la mitad de altura, v se divide entre √2 (no entre 2). Dividir v entre 2 da la cuarta parte de altura.
3. Demostración: corre la prueba; la línea del salto muestra la nueva h teórica (1.000 m) y las simuladas. En la escena de prueba, con 1 m apenas alcanza la caja baja (mide 1 m).
4. Bonus: el tiempo de subida v/g también baja (6.32/20 = 0.32 s).

### c) «Explica la matriz de rotación del giro»
Ver la sección 3. Resumen para pizarrón: escribir R_y(θ), multiplicarla por (0, 0, 1) → (sen θ, 0, cos θ), y con θ = atan2(x, z) eso es la dirección normalizada. Mostrarlo con la prueba 2 o con `print(cuerpo.transform.basis)` al presionar D (columnas ≈ (0,0,−1), (0,1,0), (1,0,0) para θ = 90°).

### d) Otros posibles
- **Más rápido / más lento:** `velocidad` en `personaje.gd:7`.
- **Cámara más lejos o más alta:** `desplazamiento_camara` en `personaje.gd:13` (y = altura, z = distancia atrás).
- **Quitar la normalización para ver el error:** en `personaje.gd:34` usa `var direccion := entrada`. La diagonal irá a 6·√2 ≈ 8.5 m/s. (La prueba no lo detecta porque prueba `normalizar()` directamente; para demostrarlo, haz que `normalizar` devuelva `v` sin cambios y la prueba sale FAIL con longitud 1.4142. Regrésalo después.)
- **Giro suave en vez de instantáneo:** en `personaje.gd:52`:
  `cuerpo.rotation.y = lerp_angle(cuerpo.rotation.y, angulo_hacia(direccion), 1.0 - exp(-10.0 * delta))`.
  Es el mismo suavizado de la cámara aplicado al ángulo; `lerp_angle` toma el camino corto (no da la vuelta de 350°).
- **Salto que dure t segundos en subir a la misma altura h:** de t = v/g y h = v²/(2g) sale v = 2h/t y g = 2h/t² (aquí sí cambia la gravedad).
