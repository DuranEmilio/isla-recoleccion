# Defensa · Personaje: movimiento, salto, cámara y animación

Archivos:
- `personaje/personaje.gd`: el código (este documento cita sus líneas).
- `personaje/personaje.tscn`: el muñeco, su colisión, su cámara y sus animaciones (cuadros clave).
- `personaje/pruebas/prueba_personaje.tscn`: escena para probarlo sola (piso y dos cajas).
- `personaje/pruebas/prueba_movimiento.gd`: pruebas automáticas de la matemática.
- `personaje/pruebas/prueba_animacion.gd`: pruebas automáticas de la animación.

## Qué hace la pieza

Con W/A/S/D (o las flechas) el muñeco camina a la misma rapidez en cualquier dirección, también en diagonal. Con Espacio salta: sube y cae por una gravedad que programamos nosotros. Gira para mirar hacia donde camina. Mueve piernas y brazos alternados al caminar, respira quieto y abre los brazos en el aire. Una cámara en perspectiva lo sigue desde atrás y arriba, con un pequeño retraso suave, y siempre lo mira.

Árbol de nodos (`personaje.tscn`):
```
Personaje (CharacterBody3D, grupo "jugador", capa 2, máscara 1)  ← origen en los pies
├── Forma (CollisionShape3D, cápsula de 1.8 m, centrada en y = 0.9)
├── Cuerpo (Node3D)  ← solo esto gira
│   ├── PiernaIzq / PiernaDer (pivote en la cadera, y = 0.8) → Malla
│   ├── Torso
│   ├── BrazoIzq / BrazoDer (pivote en el hombro, y = 1.35) → Malla
│   └── Cabeza → OjoIzq, OjoDer   (los ojos marcan el frente: +Z local)
├── Camara (Camera3D, top_level = true)
└── Animacion (AnimationPlayer)  ← animaciones quieto, caminar, correr, saltar
```
Las piernas y brazos tienen el pivote en la articulación (cadera, hombro): al rotar el nodo, la extremidad gira desde ahí, como una bisagra.

Valores por defecto (los `@export` de `personaje.gd:7-15`; se cambian en el Inspector o en el código):

| Variable | Valor | Unidad | Para qué |
|---|---|---|---|
| `velocidad` | 6 | m/s | rapidez al caminar |
| `gravedad` | 20 | m/s² | qué tan rápido cae |
| `velocidad_salto` | 8 | m/s | impulso del salto |
| `desplazamiento_camara` | (0, 3.5, 6) | m | dónde va la cámara respecto a los pies |
| `suavizado_camara` | 5 | 1/s | qué tan rápido alcanza la cámara |

Todo pasa en `_physics_process(delta)` (`personaje.gd:28`). `delta` son los segundos que duró el paso de física (1/60 s normalmente).

---

## 1. Movimiento normalizado

**Idea.** Cada tecla aporta a un eje: derecha − izquierda en X, atrás − adelante en Z. "Adelante" es −Z porque la cámara está en +Z mirando hacia −Z.

`personaje.gd:31-34`:
```
entrada = (derecha − izquierda, 0, atrás − adelante)
```
Con W + D sale (1, 0, −1). Su longitud es √(1² + 0² + 1²) = √2 ≈ 1.41. Si la multiplicáramos tal cual por la velocidad, en diagonal iría 41 % más rápido.

**Normalizar** = dividir el vector entre su longitud: misma dirección, longitud 1.

  v̂ = v / |v|,  con |v| = √(x² + y² + z²)

(1, 0, −1) / √2 = (0.707, 0, −0.707), que mide 1.

**Dónde:** la normalización está en `normalizar()` (`personaje.gd:79-82`). La línea que normaliza es `personaje.gd:81` (`v.normalized()`). Antes se revisa que la longitud sea > 0: sin teclas el vector es (0, 0, 0) y no se puede dividir entre 0, así que devuelve cero (`personaje.gd:82`). Se usa en `personaje.gd:35`.

No usamos `Input.get_vector()` porque normaliza por dentro y no se vería dónde ocurre.

Luego la velocidad horizontal es dirección × rapidez (`personaje.gd:38-39`): siempre mide `velocidad` (6 m/s), recto o en diagonal.

## 2. Salto y gravedad

**Física.** Con aceleración constante −g, saliendo hacia arriba con velocidad v₀:
- velocidad: v(t) = v₀ − g·t
- altura: y(t) = v₀·t − ½·g·t²

En la cima la velocidad es 0 → t_cima = v₀/g. Sustituyendo en y(t):

  **h = v₀²/(2g)**

Con v₀ = 8 y g = 20: h = 64/40 = **1.6 m**. Tiempo de subida 8/20 = 0.4 s; tiempo en el aire 2·v₀/g = 0.8 s.

**Código** (`personaje.gd:42-49`):
- En el piso y con Espacio: `velocity.y = velocidad_salto` (`:44`). Solo se puede saltar si `is_on_floor()` (`:42`), así no hay saltos en el aire.
- En el aire: `velocity.y = aplicar_gravedad(velocity.y, gravedad, delta)` (`:46`), que hace `vel_y − g·dt` (`personaje.gd:86-87`). Es lo mismo que `velocity.y -= gravedad * delta`, separado en una función para poder probarlo.
- `move_and_slide()` (`:49`) mueve: posición += velocity·delta, y detiene al cuerpo contra el piso.

**¿Por qué no depende de los FPS?** g está en m/s². En un paso de dt segundos la velocidad cambia g·dt. Si un cuadro dura el doble, la velocidad baja el doble en ese cuadro, así que lo que baja en **un segundo** siempre es g. Sin el `delta` (restar g cada cuadro), a 120 FPS caería 4 veces más rápido que a 30 FPS.

**¿Por qué la prueba da 1.733 m a 30 FPS y 1.633 m a 120 FPS y no exactamente 1.6?** El código usa una sola velocidad durante todo el cuadro, pero la real va bajando dentro del cuadro. Eso se llama método de Euler, y su error es más o menos medio cuadro de avance: v₀·dt/2 (8·(1/30)/2 = 0.133 m; 8·(1/120)/2 = 0.033 m). El error es proporcional a dt: con 4 veces más FPS, el error es 4 veces menor, y tiende a 0. En el juego la física corre a 60 pasos fijos por segundo (aunque el monitor dibuje a otra velocidad), así que la altura real es siempre 1.6 + 0.067 ≈ 1.67 m.

## 3. Giro del personaje (matriz de rotación)

Solo gira el nodo `Cuerpo` (`personaje.gd:52-53`) y solo si hay dirección (si no, se quedaría mirando a 0°).

**Ángulo:** θ = atan2(d.x, d.z) (`personaje.gd:92-93`). `atan2` usa los signos de x y de z para dar el ángulo correcto en los 4 cuadrantes y no divide entre cero cuando z = 0 (con `atan(x/z)` fallaría).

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

**No hereda la transformación** (`top_level = true`, `personaje.tscn:320`). Si fuera hija normal, se movería pegada al personaje y no habría suavizado. Con `top_level` su posición es global y la movemos nosotros.

**Objetivo:** posición del personaje + `desplazamiento_camara` = 3.5 m arriba y 6 m detrás (`personaje.gd:57`). No rota con el personaje: es un desplazamiento fijo en el mundo, por eso "adelante" siempre es hacia el fondo de la pantalla.

**Suavizado** (`personaje.gd:98-100`):

  factor = 1 − e^(−k·dt)
  cámara = lerp(cámara, objetivo, factor) = cámara + (objetivo − cámara)·factor

En cada paso avanza la fracción `factor` de lo que le falta. Se usa en `personaje.gd:58`.

**Mirar:** `look_at(pies + (0, 1, 0))` apunta la cámara al pecho (`personaje.gd:59`).

**Al empezar** (`personaje.gd:22-25` y `:68-70`), la cámara se pone directo en su lugar. Usa `call_deferred` porque `main.gd` sube al personaje al terreno *después* de su `_ready`; si no, la cámara arrancaría dentro del terreno y "volaría" hasta su lugar.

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

## 5. Animación por cuadros clave

**Qué hay.** El nodo `Animacion` (`AnimationPlayer`, `personaje.tscn:324`) tiene 4 animaciones guardadas en la escena (`personaje.tscn:45-261`). Se ven y se editan en el panel **Animación** (abajo en el editor) al seleccionar ese nodo.

| Animación | Duración | ¿Ciclo? | Qué hace |
|---|---|---|---|
| `quieto` | 2.0 s | sí | piernas en 0; los brazos se abren 0.08 rad y vuelven (respira) |
| `caminar` | 0.8 s | sí | piernas ±0.6 rad (≈34°) alternadas; cada brazo contrario a su pierna (±0.5 rad) |
| `correr` | 0.5 s | sí | igual que caminar pero más rápido y más amplio (±1.0 y ±0.9). Lista para el Hechizo; todavía no se usa |
| `saltar` | 0.3 s | no | pose fija: pierna izquierda adelante, derecha atrás, brazos arriba |

Cada animación tiene 4 **pistas** (tracks), una por articulación: `Cuerpo/PiernaIzq:rotation`, `Cuerpo/PiernaDer:rotation`, `Cuerpo/BrazoIzq:rotation` y `Cuerpo/BrazoDer:rotation`. Las 4 animaciones mueven las mismas 4 propiedades; así, al cambiar de una a otra, ninguna articulación se queda torcida.

**Signo del ángulo.** El balanceo es una rotación sobre X. R_x(θ) lleva la pierna, que apunta hacia abajo (0, −1, 0), a (0, −cos θ, −sen θ): con θ < 0 el pie va hacia +Z (adelante, donde miran los ojos) y con θ > 0 hacia atrás.

### ¿Qué es un cuadro clave?
Es una pareja (tiempo, valor) que fijamos a mano: «a los 0 s la pierna izquierda está a −0.6 rad; a los 0.4 s está a +0.6 rad». No guardamos la pose de cada cuadro: el motor **calcula (interpola)** los valores intermedios en cada cuadro. Por eso bastan 2 claves por pista.

### ¿Cómo se interpola entre claves?
Sea s = (t − t₀)/(t₁ − t₀) ∈ [0, 1] qué tan avanzado vamos entre la clave anterior (t₀, p₁) y la siguiente (t₁, p₂).
- **Lineal:** p(s) = p₁ + (p₂ − p₁)·s. Velocidad constante y frenón brusco en cada clave: se ve robótico.
- **Cúbica** (la que usamos, `interp = 2` en la escena): una curva Catmull-Rom que usa también las claves vecinas p₀ y p₃:
  p(s) = ½·[2p₁ + (p₂ − p₀)s + (2p₀ − 5p₁ + 4p₂ − p₃)s² + (−p₀ + 3p₁ − 3p₂ + p₃)s³].
  La pendiente en cada clave es (siguiente − anterior)/2. En caminar las claves van −0.6, +0.6, −0.6…: la anterior y la siguiente son iguales, así que la pendiente en cada extremo es 0. La pierna **frena al llegar al extremo y regresa**, como un péndulo.
- Número para el pizarrón: a t = 0.1 s (s = 0.25), lineal da −0.6 + 1.2·0.25 = **−0.30 rad** y cúbica da **−0.4125 rad**. La prueba imprime el −0.4125. Si cambias la pista a lineal, imprime −0.3000.
- También existe **Más cercano** (sin interpolar, salta de clave en clave, como stop-motion).
- En el editor se cambia con el menú de interpolación a la derecha de cada pista.

### Ciclo
`loop_mode = 1` (ciclo lineal): cuando el tiempo llega a la duración, vuelve a 0. El tiempo de la animación es t mod duración. Con `loop_wrap`, de la última clave (0.4 s) se interpola de vuelta a la primera (0.8 s ≡ 0 s), así que el ciclo se cierra solo con 2 claves y sin brincos.

### Avanza con el tiempo real, no por cuadros
Cada cuadro el `AnimationPlayer` hace posición += delta × `speed_scale` (y luego mod duración), con delta = segundos desde el cuadro anterior. A 30 FPS da 30 pasos de 1/30 s; a 120 FPS, 120 pasos de 1/120 s. En ambos casos, tras 0.9 s va en el segundo 0.1 del ciclo y tiene la misma pose. Si avanzara una cantidad fija por cuadro, a 120 FPS caminaría 4 veces más rápido que a 30. La prueba 3 lo demuestra: `t = 0.1000 s, pierna −0.4125 rad` a 30 y a 120 FPS.

### Cómo se elige la animación (`personaje.gd:61-64` y `:103-109`)
- rapidez = |(vx, vz)| = √(vx² + vz²): solo la horizontal; la velocidad vertical del salto no cuenta.
- En el aire → `saltar`. En el piso: rapidez < 0.1 m/s («casi 0») → `quieto`; si no → `caminar`.
- Se lee `velocity` después de `move_and_slide()`: si empujas de frente contra una pared, la rapidez queda en 0 y se pone `quieto`.
- `play()` con la animación que ya suena no la reinicia, solo la deja seguir. Por eso se puede llamar en cada paso de física.
- Al cambiar de animación se **mezclan** durante 0.15 s (`playback_default_blend_time`, `personaje.tscn:326`): valor = (1 − w)·viejo + w·nuevo, con w de 0 a 1. Así no se ve un salto de pose.
- `elegir_animacion` es una función pura para poder probarla sin jugar.

### Pausa
Cuando el juego termina, Juego hace `get_tree().paused = true`. El `AnimationPlayer` tiene `process_mode = Inherit` (por defecto): hereda «pausable» y deja de avanzar. No hace falta código. La prueba 6 lo confirma: la posición de la animación es la misma antes y después de 10 cuadros en pausa.

### Diferencia con la animación esquelética (Skeleton3D)
- **La nuestra** (partes rígidas): cada parte es una malla separada y la clave rota el nodo completo. Es una jerarquía de transformaciones: global de la pierna = Personaje × Cuerpo × PiernaIzq. No se deforma nada; las piezas solo giran en su pivote.
- **Esquelética:** una sola malla continua (la «piel») y un `Skeleton3D` con huesos. Cada vértice tiene pesos wᵢ para hasta 4 huesos y su posición es v' = Σ wᵢ·(Mᵢ·v) (skinning lineal). Las claves rotan **huesos** (pistas de rotación 3D, con cuaterniones) y la malla se dobla suave en codos y rodillas. Normalmente el modelo y sus animaciones vienen de Blender (glTF).
- Lo que comparten: las dos usan cuadros clave e interpolación en el tiempo; cambia **qué** mueven las claves (nodos o huesos) y si la malla se deforma.
- No la usamos porque el muñeco es de primitivas (no se permiten assets externos) y la rúbrica pide cuadros clave.

---

## 6. Pruebas (y cómo demostrar en vivo)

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

Animación (tarda unos 2 s porque al final juega la escena de prueba con teclas simuladas):
```
godot --headless --path . --script res://personaje/pruebas/prueba_animacion.gd
```
```
PASS 'quieto' existe y es ciclo: dura 2.00 s y se repite
PASS 'caminar' existe y es ciclo: dura 0.80 s y se repite
PASS 'correr' existe y es ciclo: dura 0.50 s y se repite
PASS 'saltar' existe (pose, sin ciclo): se queda en la pose mientras está en el aire
PASS caminar alterna en t = 0.0 s: pierna izq -0.60, der 0.60; brazo izq 0.50, der -0.50 (rad)
PASS caminar alterna en t = 0.4 s: pierna izq 0.60, der -0.60; brazo izq -0.50, der 0.50 (rad)
PASS tras 0.9 s el ciclo volvió a empezar: 30 FPS: t = 0.1000 s, pierna -0.4125 rad; 120 FPS: t = 0.1000 s, pierna -0.4125 rad
PASS misma pose a 30 y 120 FPS: 30 FPS: t = 0.1000 s, pierna -0.4125 rad; 120 FPS: t = 0.1000 s, pierna -0.4125 rad
PASS elegir_animacion: (0, piso) quieto; (6, piso) caminar; (6, aire) saltar
PASS sin teclas: quieto: quieto
PASS con D: caminar: caminar
PASS en pausa la animación se detiene: posición antes 0.3264 s, después 0.3264 s
PASS al soltar: quieto: quieto
PASS en el aire: saltar: saltar
RESULTADO: PASS
```
(La posición en pausa varía un poco entre corridas; lo que importa es que antes = después.)
- Existencia y ciclo (`prueba_animacion.gd:21-28`). Alternancia leída de las claves (`:30-39`).
- Tiempo real (`:41-49`): avanza el `AnimationPlayer` 0.9 s en pasos de 1/30 y de 1/120 (`:98-103`).
- Jugando con teclas simuladas (`:57-79`): quieto → caminar → pausa → quieto → saltar.

Para verlo jugando: abre `personaje/pruebas/prueba_personaje.tscn` y presiona **F6** (ejecutar escena actual). La caja baja mide 1 m (se alcanza con el salto de 1.6 m), la alta 2 m (no se alcanza).

---

## 7. Hechizo Mutador (cambios en vivo probables)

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

### d) «Cambia la animación de caminar a correr según la velocidad»
La animación `correr` ya está en la escena (0.5 s, piernas ±1.0 rad). Solo falta elegirla.

**Opción A: umbral (cambia de animación).**
1. En `personaje.gd`, dentro de `elegir_animacion`, antes de `return "caminar"` (línea 109), agrega:
   ```
   	if rapidez > 8.0:  # m/s: más rápido que esto ya es correr
   		return "correr"
   ```
2. Para verlo, sube `velocidad` (`personaje.gd:7`) a `10.0`: 10 > 8, así que corre. Con 6 vuelve a caminar.
3. F6 en `prueba_personaje.tscn`: las piernas van más rápido y más abiertas. El cambio se mezcla en 0.15 s.
4. Para probarlo, en `prueba_animacion.gd:55`, después de `== "saltar"` y antes de la coma, agrega ` and Personaje.elegir_animacion(10.0, true) == "correr"`. Así se probó esta receta (A + B juntas): todo PASS.
5. (Una tecla para correr, como Shift, necesitaría una acción nueva en `project.godot`, que solo edita el líder.)

**Opción B: ritmo proporcional a la rapidez (misma animación, más rápida).**
1. Debajo de `animacion.play(...)` (`personaje.gd:64`), agrega:
   ```
   	animacion.speed_scale = rapidez / 6.0 if rapidez > 0.1 else 1.0
   ```
2. Por qué: `caminar` está hecha para 6 m/s. A 12 m/s va a 2×; quieto se queda a 1×. Los pasos por segundo quedan proporcionales a la rapidez, así que la zancada (metros por ciclo = v × duración) no cambia y los pies no «patinan».
3. Sigue sin depender de los FPS: posición += delta × speed_scale.

### e) «Cambia la animación en vivo desde el editor»
1. Abre `personaje.tscn` y selecciona el nodo `Animacion`. En el panel **Animación** (abajo), elige `caminar` en el menú.
2. Haz clic en una clave (rombo). En el Inspector aparece su **Valor**: por ejemplo, cambia `x` de −0.6 a −0.9 para dar pasos más largos. Cambia también la clave de la otra pierna y la de 0.4 s, para que siga simétrico.
3. **Más lento:** sube la duración (el campo de tiempo arriba a la derecha del panel, 0.8 → 1.2) y arrastra la clave de 0.4 s a 0.6 s (la mitad). O sube o baja `Speed Scale` del `AnimationPlayer` en el Inspector.
4. **Lineal contra cúbica:** el menú de interpolación a la derecha de la pista. Corre `prueba_animacion.gd`: la pierna a t = 0.1 s pasa de −0.4125 a −0.3000.
5. Si al guardar se queda la pose que tenías en el panel, no pasa nada: al jugar, `quieto` regresa todo a 0.

### f) Otros posibles
- **Más rápido / más lento:** `velocidad` en `personaje.gd:7`.
- **Cámara más lejos o más alta:** `desplazamiento_camara` en `personaje.gd:13` (y = altura, z = distancia atrás).
- **Quitar la normalización para ver el error:** en `personaje.gd:35` usa `var direccion := entrada`. La diagonal irá a 6·√2 ≈ 8.5 m/s. (La prueba no lo detecta porque prueba `normalizar()` directamente; para demostrarlo, haz que `normalizar` devuelva `v` sin cambios y la prueba sale FAIL con longitud 1.4142. Regrésalo después.)
- **Giro suave en vez de instantáneo:** en `personaje.gd:53`:
  `cuerpo.rotation.y = lerp_angle(cuerpo.rotation.y, angulo_hacia(direccion), 1.0 - exp(-10.0 * delta))`.
  Es el mismo suavizado de la cámara aplicado al ángulo; `lerp_angle` toma el camino corto (no da la vuelta de 350°).
- **Salto que dure t segundos en subir a la misma altura h:** de t = v/g y h = v²/(2g) sale v = 2h/t y g = 2h/t² (aquí sí cambia la gravedad).
