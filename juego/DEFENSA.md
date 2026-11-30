# Defensa · Rol Juego

## Pieza 1: obstáculos que recorren curvas (Unidad 2)

Rúbrica: «Al menos 2 obstáculos que recorren una curva Bézier o B-spline que tú evalúas».
Hay 2 obstáculos (esferas rojas): uno recorre una **Bézier** y el otro una **B-spline**. Las dos curvas se calculan con fórmulas escritas por nosotros, sin `Curve3D` ni otras ayudas de Godot.

### Qué hace cada parte

| Archivo | Qué hace |
|---|---|
| `juego/curvas.gd` | La matemática: Bézier cúbica, funciones base de la B-spline y las dos curvas cerradas (en bucle). Solo funciones estáticas. |
| `juego/obstaculo.gd` | Mueve el obstáculo por la curva, lo pone sobre el terreno, avisa cuando toca al jugador y dibuja el recorrido. |
| `juego/obstaculo.tscn` | `Area3D` (capa 4, máscara 2) con una esfera roja (`Malla`) y su forma de colisión (`Forma`). |
| `juego/juego.tscn` | Instancia `ObstaculoBezier` (izquierda) y `ObstaculoBspline` (derecha) con sus puntos de control. |
| `juego/pruebas/prueba_curvas.gd` | Prueba automática de las fórmulas (PASS/FAIL). |
| `juego/pruebas/prueba_obstaculos.tscn` | Vista desde arriba, sin terreno, para comparar las dos curvas. |

### Cómo verlo

- **Vista de comparación:** abre `juego/pruebas/prueba_obstaculos.tscn` y pulsa F6. Cámara desde arriba (arriba de la pantalla = −Z). Se ve:
  - **Amarillo:** la curva que recorre el obstáculo.
  - **Blanco:** el polígono de control (une los puntos en orden).
  - **Cubos:** los puntos de control.
  - A la izquierda está la Bézier: el óvalo **sí pasa** por dos cubos, P0 = (−5, −10) y P3 = (−19, −10). A la derecha está la B-spline: la curva es suave, **no toca ningún cubo** y queda dentro del polígono.
- **En el juego:** F5 (`main.tscn`). Las dos esferas flotan 1 m sobre el relieve, hacia −Z desde el punto de inicio (0, 0).
- **Pruebas:** `godot --headless --path . --script res://juego/pruebas/prueba_curvas.gd` imprime 11 PASS y `Fallos: 0`.

### La matemática

Las curvas viven en el **plano XZ** (el suelo visto desde arriba). Cada punto es `Vector2(x, z)`. Ojo: en ese `Vector2` la componente `.y` es la **z** del mundo. La altura se agrega al final.

#### 1. Bézier cúbica (`curvas.gd:9-13`)

Mezcla 4 puntos con pesos que cambian según t (de 0 a 1):

```
B(t) = (1−t)³·P0 + 3(1−t)²t·P1 + 3(1−t)t²·P2 + t³·P3
```

- Los pesos son los **polinomios de Bernstein**. Suman 1 porque son el desarrollo de ((1−t) + t)³ = 1. Por eso el resultado siempre queda «entre» los puntos (dentro de su envolvente convexa).
- En t = 0 solo pesa P0 y en t = 1 solo pesa P3: **la curva empieza en P0 y termina en P3**.
- P1 y P2 «jalan» la curva pero ella no pasa por ellos. La curva sale de P0 apuntando hacia P1 (su derivada en 0 es 3·(P1 − P0)) y llega a P3 viniendo desde P2.
- Ejemplo con t = 0.5: los pesos son 1/8, 3/8, 3/8 y 1/8. Con P0 = (0, 0), P1 = (0, 4), P2 = (4, 4) y P3 = (4, 0) da B(0.5) = (P0 + 3P1 + 3P2 + P3)/8 = (2, 3). Es la prueba de `prueba_curvas.gd:29`.

Si el maestro pide **De Casteljau**, es el mismo punto calculado con interpolaciones lineales repetidas (`lerp(a, b, t) = a + (b − a)·t`):

```gdscript
var a := p0.lerp(p1, t); var b := p1.lerp(p2, t); var c := p2.lerp(p3, t)  # nivel 1
var d := a.lerp(b, t);   var e := b.lerp(c, t)                             # nivel 2
return d.lerp(e, t)                                                        # nivel 3 = B(t)
```

#### 2. Bézier cerrada por tramos (`curvas.gd:38-44`)

Una sola cúbica no da una vuelta. Por eso se encadenan tramos que comparten extremos: el tramo i usa P(3i), P(3i+1), P(3i+2) y P(3i+3). El último índice se toma «módulo n» para que el tramo final regrese a P0. Con 6 puntos hay 2 tramos: P0→P3 y P3→P0. Por eso **la Bézier necesita un número de puntos múltiplo de 3**; si no lo es, aparece un aviso (`obstaculo.gd:35`).

El parámetro global t ∈ [0, 1] se convierte en tramo y t local:

```
s = t · tramos      i = parte entera de s      u = s − i  (parte fraccionaria, de 0 a 1)
```

- Los tramos siempre se pegan en los puntos ancla (P0, P3, ...): esto se llama continuidad C0.
- La unión solo es **suave** (C1, sin pico) si el punto de antes del ancla, el ancla y el de después están en línea recta. En `ObstaculoBezier`, P5, P0 y P1 están en la recta x = −5, y P2, P3 y P4 en la recta x = −19. Por eso el óvalo no tiene picos.

#### 3. B-spline cúbica uniforme (`curvas.gd:19-32`)

Cada tramo también mezcla 4 puntos consecutivos, pero con otros pesos (las **funciones base**), u ∈ [0, 1]:

```
b0 = (1−u)³/6
b1 = (3u³ − 6u² + 4)/6
b2 = (−3u³ + 3u² + 3u + 1)/6
b3 = u³/6
S(u) = b0·P0 + b1·P1 + b2·P2 + b3·P3
```

En forma de matriz:

```
S(u) = [u³ u² u 1] · (1/6)·| −1  3 −3  1 | · [P0 P1 P2 P3]ᵀ
                           |  3 −6  3  0 |
                           | −3  0  3  0 |
                           |  1  4  1  0 |
```

- Las bases suman 1 para todo u (`prueba_curvas.gd:34`).
- **No pasa por los puntos de control.** En u = 0 vale (P0 + 4P1 + P2)/6: cerca de P1, pero no encima.
- **Continuidad automática:** el final de un tramo, S(1) = (P1 + 4P2 + P3)/6, es exactamente el inicio del siguiente, que usa P1..P4 (`prueba_curvas.gd:40`). Además coinciden la dirección y la curvatura (C2). Por eso siempre se ve suave, sin importar dónde pongas los puntos.

#### 4. B-spline cerrada (`curvas.gd:49-54`)

Con n puntos hay n tramos. El tramo i usa P(i), P(i+1), P(i+2) y P(i+3), con índices módulo n. Así, después de P(n−1) sigue P0 y la curva se cierra sola. Funciona con cualquier número de puntos (mínimo 3).

#### 5. Control local frente a global

- **Bézier:** dentro de un tramo, los 4 pesos de Bernstein son mayores que 0 para todo t entre 0 y 1. Mover cualquier punto del tramo **cambia todo el tramo**: es control global. Con una sola cúbica, cambia la curva entera.
- **B-spline:** el punto Pk solo aparece en 4 tramos, los que van de i = k−3 a i = k. Moverlo **solo cambia esos 4 tramos** y el resto de la curva queda idéntico: es control local. Además, la curva sigue suave.

#### 6. Movimiento (`obstaculo.gd:41-45`)

```
t = fposmod(t + velocidad · delta, 1.0)
```

- `delta` son los segundos desde el cuadro anterior. Multiplicar por `delta` hace que `velocidad` signifique «vueltas por segundo», sin importar los FPS. Con `velocidad = 0.05`, una vuelta dura 1/0.05 = 20 s.
- `fposmod(x, 1.0)` deja t en [0, 1): al pasar de 1 vuelve a 0 y repite el bucle. También funciona con velocidad negativa (recorre la curva al revés).
- Se usa `_physics_process` porque el obstáculo es un cuerpo de física (`Area3D`).
- Limitación honesta: t no es distancia recorrida. Donde los puntos de control están más separados, el obstáculo avanza más metros por segundo. Para velocidad constante en m/s habría que reparametrizar por longitud de arco; no se hizo.

#### 7. Altura sobre el terreno (`obstaculo.gd:56-58`)

```
y = altura(x, z) + desfase
```

`altura` es la fórmula del Mundo, que se obtiene con `get_tree().get_first_node_in_group("mundo")` (`obstaculo.gd:32`). Si no hay Mundo, como en la escena de prueba, la altura es 0. El desfase (1 m) sube el centro de la esfera para que pase rozando el relieve a la altura del jugador.

#### 8. Colisión (`obstaculo.tscn`, `obstaculo.gd:61-63`)

- En el archivo `.tscn`, `collision_layer = 8` y `collision_mask = 2` son máscaras de bits: la capa 4 es el bit 3, que vale 2³ = 8, y la capa 2 es el bit 1, que vale 2¹ = 2. Es decir, el obstáculo **está** en la capa 4 (`obstaculos`) y **detecta** la capa 2 (`jugador`). No detecta el terreno (capa 1).
- Cuando un cuerpo entra (`body_entered`) y está en el grupo `jugador`, se emite la señal `toco_jugador`. `juego.gd:43-44` la conecta y el juego pasa a PERDISTE (ver Pieza 4).
- La raíz de `obstaculo.tscn` está en el grupo `obstaculos` y tiene `process_mode = 1` (PAUSABLE): se congela al terminar el juego. Ver Pieza 4.

#### 9. Dibujo del recorrido (`obstaculo.gd:66-94`)

- Se usa un `ImmediateMesh` con `PRIMITIVE_LINE_STRIP`, que une cada vértice con el anterior.
  - Curva: 201 puntos con t = i/200, de 0 a 1.
  - Polígono de control: P0 → ... → P(n−1) → P0.
- Cada punto de control lleva un cubo de 0.4 m.
- `top_level = true` hace que el dibujo no herede la posición del obstáculo. Si no, el dibujo se movería junto con la esfera.
- Se apaga con `mostrar_recorrido = false`.

### Hechizo Mutador: cambios en vivo

En el editor, los obstáculos están en `juego/juego.tscn`. Selecciona `ObstaculoBezier` u `ObstaculoBspline` y edita sus valores en el Inspector. Para ver la diferencia con claridad, usa `juego/pruebas/prueba_obstaculos.tscn` (F6), que instancia `juego.tscn` y muestra los cambios desde arriba.

#### A. Cambiar un obstáculo de Bézier a B-spline (o al revés)

1. Abre `juego/juego.tscn` y selecciona `ObstaculoBezier`.
2. En el Inspector, cambia **Tipo** de `BEZIER` a `BSPLINE`. En texto es la línea 12 de `juego.tscn`: `tipo = 0` → `tipo = 1`.
3. Ejecuta con F6 sobre `prueba_obstaculos.tscn`.
4. Qué cambia en el recorrido (predícelo antes de ejecutar):
   - El óvalo **se encoge** y deja de pasar por P0 (−5, −10) y P3 (−19, −10). Ahora no toca ningún cubo, queda dentro del rectángulo blanco y se ve más redondeado.
   - Pasa de 2 tramos (6/3) a 6 tramos (6 puntos). La vuelta sigue durando 1/velocidad = 20 s, porque t sigue yendo de 0 a 1.
5. Al revés: en `ObstaculoBspline` pon **Tipo** = `BEZIER` (`juego.tscn:17`, `tipo = 1` → `0`).
   - La curva ahora **sí pasa** por P0 (6, −6), P3 (20, −10) y P6 (10, −20). Sus 9 puntos dan 3 tramos.
   - En esos tres puntos aparecen **picos**, porque el punto anterior, el ancla y el siguiente no están alineados (solo hay C0).
   - La B-spline era suave en todas partes (C2) porque sus tramos se unen solos.
6. Si al cambiar a Bézier el número de puntos no es múltiplo de 3, sale el aviso «Bézier cerrada necesita múltiplo de 3 puntos».

#### B. Cambiar la velocidad

1. Selecciona el obstáculo y cambia **Velocidad** en el Inspector (o `velocidad = ...` en `juego.tscn:14` o `:19`).
2. Está en vueltas por segundo:
   - `0.05` = una vuelta en 20 s.
   - `0.1` = el doble de rápido (10 s).
   - `-0.05` = la misma rapidez, al revés.
3. Explicación: `t += velocidad · delta` (`obstaculo.gd:44`). Si quitáramos `delta`, avanzaría `velocidad` vueltas **por cuadro**. A 60 cuadros por segundo serían 60 veces más vueltas, y la rapidez dependería de qué tan rápido corra la computadora.

#### C. Mover un punto de control y predecir el efecto

En el Inspector, **Puntos** es una lista. Cada elemento es (x, y), donde la y es la **z** del mundo.

- **B-spline (control local):** en `ObstaculoBspline`, cambia el elemento 5, de (14, −14) a (14, −8).
  - Predicción: la «muesca» de arriba a la derecha se hace más profunda (se hunde hacia el centro de la figura). **Solo** cambian los tramos 2, 3, 4 y 5, los que usan P5 (k−3 … k).
  - El lado izquierdo, cerca de P8, P0 y P1, queda idéntico, y la curva sigue suave.
- **Bézier (control global en el tramo):** en `ObstaculoBezier`, cambia el elemento 1, de (−5, −16) a (2, −16).
  - Predicción: **toda** la mitad de arriba (el tramo P0→P3) cambia de forma y se abomba hacia la derecha. La mitad de abajo no cambia, porque es otro tramo.
  - En P0 aparece un **pico**, porque P5, P0 y P1 ya no están en línea recta.
  - Si mueves un ancla, como P0, cambian los dos tramos que la comparten. Aquí eso es la curva entera.

#### D. Otros cambios rápidos

- **Apagar el dibujo:** desmarca **Mostrar Recorrido** (`obstaculo.gd:25`).
- **Más alto o más bajo:** cambia **Desfase**.
  - Con 3 m, la parte baja de la esfera (radio 0.8) queda a 2.2 m del suelo: pasa por encima del personaje (mide 1.8 m) sin tocarlo.
  - Con 0, la esfera queda medio enterrada.
- **Un tercer obstáculo:** en `juego.tscn`, clic derecho en `Juego` → *Instantiate Child Scene* → `juego/obstaculo.tscn`. Luego elige Tipo y Puntos; para Bézier, un múltiplo de 3. Por estar en el grupo `obstaculos`, Juego conecta su `toco_jugador` solo, sin más código.

### Preguntas probables

- **¿Por qué la B-spline no pasa por sus puntos?** Porque en cada u varias bases son mayores que 0 al mismo tiempo. Nunca un solo punto pesa 1. En u = 0 los pesos son 1/6, 4/6, 1/6 y 0.
- **¿Por qué la Bézier sí pasa por P0 y P3?** Porque en t = 0 el único peso distinto de 0 es (1−t)³ = 1, y en t = 1 es t³ = 1.
- **¿Qué significan C0, C1 y C2?**
  - C0: la curva no se rompe.
  - C1: la dirección de la curva tampoco salta, así que no hay picos.
  - C2: tampoco salta la curvatura.
  - La Bézier por tramos garantiza C0. La B-spline cúbica uniforme garantiza C2.
- **¿Por qué el obstáculo acelera y frena?** Porque t avanza parejo pero no es distancia. Ver el punto 6.

---

## Pieza 2: recolectables (monedas)

### Qué hace cada parte

| Archivo | Qué hace |
|---|---|
| `juego/recolectable.tscn` | `Area3D` (capa 3, máscara 2, grupo `recolectables`, PAUSABLE) con una moneda dorada (`CylinderMesh` parado) y una esfera de colisión de radio 0.6 m. |
| `juego/recolectable.gd` | Hace que la moneda gire y flote. Cuando la toca el jugador, emite `recogido` y desaparece. |
| `juego/juego.gd:14-20` | Lista `posiciones` (dónde va cada moneda) y `altura_recolectables`. |
| `juego/juego.gd:36-42` | Crea una moneda por posición, la pone sobre el terreno y conecta su señal. |

### La matemática

#### 1. Posición sobre el terreno (`juego.gd:38-39`)

```
y = altura(x, z) + 1.0
```

Igual que los obstáculos, cada posición es `Vector2(x, z)`. La altura la da la fórmula del Mundo.

Las 10 posiciones están escritas a mano (son deterministas) y repartidas alrededor de toda la isla. Cada una cumple tres condiciones; la prueba revisa las dos primeras:

- `altura(x, z) > 0.5`, es decir, está sobre tierra.
- No está en las zonas reservadas: los recorridos de los obstáculos y 4 m alrededor del inicio.
- Está a 3.5 m o más de los árboles del Mundo (`mundo/arboles.gd`, revisado a mano).

Seis están cerca del agua (altura entre 0.7 y 1.2 m): (27, 0), (18, −24), (−27, 0), (−20, 20), (0, 28) y (−23, −9).

#### 2. Giro (`recolectable.gd:27`)

```
ángulo += ω · delta
```

ω = `velocidad_giro` = 2 rad/s. Multiplicar por `delta` (segundos del cuadro) da el mismo giro por segundo a cualquier FPS. Una vuelta completa tarda 2π/ω ≈ 3.1 s.

#### 3. Flotar (`recolectable.gd:29`)

```
y = y_base + A · sen(2π · f · t)
```

- t son los segundos desde que apareció la moneda. Se acumulan con `tiempo += delta`.
- Como el seno va de −1 a 1, la moneda sube y baja A = `amplitud` = 0.25 m.
- f = `frecuencia` = 0.5 Hz, es decir, media subida y bajada por segundo. Un ciclo dura 1/f = 2 s.
- El 2π convierte «ciclos» en radianes, que es lo que usa el seno.

#### 4. Recoger (`recolectable.gd:32-35`, `juego.gd:76-77`)

- Colisión: la capa 3 es el bit 2, que vale 2² = 4, por eso `collision_layer = 4`. La máscara 2 vale 2¹ = 2. La moneda **está** en la capa `recolectables` y **detecta** al `jugador`.
- Si el cuerpo que entra está en el grupo `jugador`, la moneda emite `recogido` y se borra con `queue_free()`.
- `juego.gd` escucha `recogido` y suma `puntos += 1`.
- El total es `posiciones.size()`, así que agregar una posición cambia el «x/10» por «x/11» sin tocar más código.

#### 5. Tiempo límite (`juego.gd:12-13`)

La ruta más corta que pasa por las 10 monedas, saliendo de (0, 0), mide ≈ 170 m en línea recta. A 6 m/s son ≈ 28 s. Con 60 s hay más o menos el doble: alcanza para rodear obstáculos, cerros y orillas, pero no para pasear.

### Hechizo Mutador

- **Agregar o mover una moneda:** selecciona `Juego` en `juego.tscn` → Inspector → **Posiciones** → agrega o edita un elemento `(x, z)`. Elige un punto con `altura(x, z) > 0.5` que esté fuera de las zonas reservadas. Después corre la prueba (`prueba_juego.gd`) para comprobarlo. El HUD mostrará `x/11` solo.
- **Que giren más rápido:** abre `recolectable.tscn` → **Velocidad Giro**. Con 6.28 (2π) da 1 vuelta por segundo.
- **Que floten más alto o más rápido:** en la misma escena, **Amplitud** (metros) y **Frecuencia** (ciclos por segundo).
- **Más o menos tiempo:** `Juego` → **Tiempo Limite**. Con 30 s queda casi imposible (ruta mínima ≈ 28 s) y con 120 s queda fácil.

---

## Pieza 3: HUD 2D con primitivas propias (Unidad 1)

Rúbrica: «El HUD se dibuja en 2D con primitivas propias (línea, polígono o texto) y sus colores se eligen con un modelo de color que quien lo hizo sabe nombrar».

### Qué hace cada parte

`juego/hud.gd` es un `Control` (nodo `HUD` en `juego.tscn`). No usa Labels ni temas: todo sale de `_draw()`.

| Qué | Dónde |
|---|---|
| Colores en el modelo HSV | `hud.gd:12-16` |
| Color del tiempo, de verde a rojo | `hud.gd:24-26` |
| Matriz del panel | `hud.gd:38-39` |
| Panel con puntos, tiempo y barra | `hud.gd:40-52` |
| Pantalla final de «ganaste» o «perdiste» | `hud.gd:56-70` |
| Rectángulo como polígono | `hud.gd:74-77` |
| Contorno con 4 líneas | `hud.gd:81-84` |

### Las primitivas

- **Polígono:** `draw_polygon(vértices, colores)`. Cada rectángulo se dibuja con sus 4 esquinas en orden: (x, y), (x+ancho, y), (x+ancho, y+alto) y (x, y+alto). Así se hacen el fondo del panel, la barra de tiempo, el velo oscuro y el cartel final.
- **Línea:** `draw_line(a, b, color, grosor)`. El contorno une cada esquina con la siguiente, y la última con la primera (índice `(i + 1) % 4`).
- **Texto:** `draw_string(ThemeDB.fallback_font, posición, texto, alineación, ancho, tamaño, color)`. Usa la fuente por defecto de Godot.
- `queue_redraw()` en `_process` vuelve a llamar a `_draw()` cada cuadro, para que los números se actualicen.

### El modelo de color: HSV

Todos los colores del HUD se crean con `Color.from_hsv(H, S, V, alfa)`, con valores de 0 a 1:

- **H (tono, *hue*):** la posición en la rueda de colores. Godot usa de 0 a 1 en lugar de 0° a 360°. Los principales son:
  - 0 = rojo (0°)
  - 1/6 = amarillo (60°)
  - 1/3 = verde (120°)
  - 2/3 = azul (240°)
- **S (saturación):** qué tan puro es el color. 0 es gris y 1 es el color puro.
- **V (valor o brillo):** 0 es negro y 1 es el brillo máximo.

Ejemplos del código:
- Blanco = `from_hsv(0, 0, 1)`: sin saturación y con brillo máximo.
- Dorado = `from_hsv(0.13, 0.85, 1)`: H ≈ 47°.

#### Tiempo de verde a rojo (`hud.gd:24-26`)

```
f = tiempo_restante / tiempo_limite          (1 al empezar, 0 al final)
H = lerp(0, 1/3, f) = f / 3
color = from_hsv(H, 0.85, 0.95)
```

| f | H | Color |
|---|---|---|
| 1 | 1/3 (120°) | verde |
| 0.5 | 1/6 (60°) | amarillo |
| 0.25 | 1/12 (30°) | naranja |
| 0 | 0 (0°) | rojo |

**¿Por qué HSV y no RGB?** En HSV basta con mover un solo número (H) y el brillo no cambia. En RGB habría que bajar G y subir R al mismo tiempo, y a la mitad saldría (0.5, 0.5, 0): un verde olivo oscuro, no un amarillo brillante.

La barra de tiempo usa el mismo color y mide `(ANCHO − 32) · f` píxeles, así que se encoge al mismo ritmo.

### La matriz de transformación 2D (`hud.gd:38-39`)

```gdscript
var matriz := Transform2D(Vector2(1, 0), Vector2(0, 1), Vector2(MARGEN, MARGEN))
draw_set_transform_matrix(matriz)
```

`Transform2D(columna x, columna y, origen)` es la matriz homogénea de 3×3:

```
| a  c  tx |   | x |     a, b = columna x  (hacia dónde va el eje x)
| b  d  ty | · | y |     c, d = columna y  (hacia dónde va el eje y)
| 0  0  1  |   | 1 |     tx, ty = origen    (traslación)
```

- La fórmula es p' = x·(a, b) + y·(c, d) + (tx, ty).
- El panel se dibuja en sus propias coordenadas, de (0, 0) a (260, 100). La matriz lo coloca en pantalla.
- Ahora la matriz es la identidad más una traslación de (20, 20). Por ejemplo, el texto «Puntos» está en (16, 34) del panel y se dibuja en (36, 54) de la pantalla.
- La pantalla final usa otras dos matrices (`hud.gd:58-61`):
  - La identidad, para cubrir toda la pantalla con el velo.
  - Una con origen en `pantalla / 2`, para dibujar el cartel alrededor del centro.

### Hechizo Mutador

#### A. «Mueve el HUD a otra esquina usando una matriz de transformación»

Solo se cambia el **origen** de la matriz en `hud.gd:38`. `pantalla` es el tamaño de la ventana:

| Esquina | Origen |
|---|---|
| Arriba izquierda (actual) | `Vector2(MARGEN, MARGEN)` |
| Arriba derecha | `Vector2(pantalla.x - ANCHO - MARGEN, MARGEN)` |
| Abajo izquierda | `Vector2(MARGEN, pantalla.y - ALTO - MARGEN)` |
| Abajo derecha | `Vector2(pantalla.x - ANCHO - MARGEN, pantalla.y - ALTO - MARGEN)` |

Explicación: el panel ocupa de 0 a ANCHO en x. Para que su orilla derecha quede a MARGEN del borde, su esquina izquierda debe empezar en `pantalla.x − ANCHO − MARGEN`.

Variantes con las columnas:
- **Escalar ×1.5:** `Vector2(1.5, 0), Vector2(0, 1.5)`. En las fórmulas de las esquinas, usa ANCHO·1.5 y ALTO·1.5.
- **Girar un ángulo θ:** `Vector2(cos(θ), sin(θ)), Vector2(-sin(θ), cos(θ))`. Por ejemplo, con `deg_to_rad(10)`.

#### B. «Haz que el color del tiempo pase de verde a rojo conforme se acaba»

Ya está hecho en `hud.gd:24-26`; explícalo con la tabla de arriba. Variantes:
- **De azul a rojo:** cambia `1.0 / 3.0` por `2.0 / 3.0`. Pasará por verde y amarillo.
- **Que no se apague:** sube V (el 0.95) a 1.0.

#### C. Cambiar un color del HUD

Edita el H de la variable en `hud.gd:12-16`. Por ejemplo, el fondo `from_hsv(0.6, ...)` (azul) con 0.8 queda morado. Bajar S lo vuelve grisáceo y bajar V lo oscurece.

---

## Pieza 4: estados del juego (máquina de estados)

### Diagrama (para el pizarrón)

```
                     recoger 10/10
             ┌──────────────────────────────► GANASTE ──┐
             │                                          │  R / Enter
  inicio ──► JUGANDO                                    ├──────────► recarga la escena ──► JUGANDO
             │  tiempo = 0                              │
             │  o toco_jugador (obstáculo)              │
             │  o y del jugador < −0.5 (agua)           │
             └──────────────────────────────► PERDISTE ─┘
```

Al entrar a GANASTE o PERDISTE, el árbol se pausa (`get_tree().paused = true`) y el HUD muestra el cartel.

### En el código (`juego.gd:47-62`)

- Un `enum Estado { JUGANDO, GANASTE, PERDISTE }` (`juego.gd:7`).
- Un `match estado:` en `_process`. **Cada rama es un estado, y cada `if` dentro de la rama es una flecha que sale de él.**
  - **JUGANDO:** baja el tiempo (`maxf(tiempo − delta, 0)`, nunca menor que 0) y revisa las 4 condiciones en orden. Ganar va primero: si en el mismo cuadro recoges la última moneda y se acaba el tiempo, ganas.
  - **GANASTE o PERDISTE:** solo espera la acción `reiniciar`.
- `terminar(estado, motivo)` (`juego.gd:65-68`) cambia el estado, guarda el motivo para el cartel y pausa el árbol.
- `reiniciar()` (`juego.gd:71-73`) quita la pausa y recarga la escena, como dice el contrato.
- Los eventos (`recogido` y `toco_jugador`) solo cambian datos (`puntos` y `toco_obstaculo`). Las transiciones se deciden todas en el `match`, en un solo lugar.

### La pausa: quién sigue vivo (`process_mode`)

| Nodo | Modo | Por qué |
|---|---|---|
| `Juego` (`juego.tscn`) | ALWAYS | Debe leer R / Enter con el árbol en pausa. |
| `HUD` | hereda ALWAYS de Juego | Sigue dibujando el cartel. |
| `Obstaculo`, `Recolectable` | PAUSABLE en su propia escena | Si heredaran de Juego serían ALWAYS y seguirían moviéndose. Se fijan en PAUSABLE para que se congelen. |
| Personaje, Mundo | heredan PAUSABLE de la raíz | Se congelan. |

Con el árbol en pausa, Godot también detiene la física, así que ya no llegan más `body_entered`. La prueba revisa que, en pausa, los obstáculos no se muevan.

### Cómo verlo

- **F5:** el panel arriba a la izquierda muestra «Puntos: 0/10» y «Tiempo: 60 s» con una barra verde.
- **Ganar:** recoge todas las monedas doradas y aparece «¡GANASTE!».
- **Perder:**
  - tocando una esfera roja: «Te tocó un obstáculo»
  - entrando al mar: «Caíste al agua»
  - dejando que el tiempo llegue a 0: «Se acabó el tiempo»
- En el cartel, R o Enter reinicia.
- **Pruebas:** `godot --headless --path . --script res://juego/pruebas/prueba_juego.gd` imprime 22 PASS y `Fallos: 0`. Revisa:
  - Que hay 10 monedas, sobre tierra y fuera de las zonas reservadas.
  - Que con 9 de 10 sigue JUGANDO y con 10 de 10 pasa a GANASTE.
  - Que tiempo 0, `toco_jugador` y caer al agua llevan a PERDISTE.
  - Que en pausa los obstáculos no se mueven.
  - Que el color del tiempo da H = 1/3, 1/6 y 0.

### Hechizo Mutador

- **Agregar una forma de perder:** en la rama `Estado.JUGANDO`, agrega otro `elif` antes del de agua. Por ejemplo, perder al salir de la isla (en Godot, indenta con tabuladores, como el resto del archivo):
  ```gdscript
  elif jugador and Vector2(jugador.global_position.x, jugador.global_position.z).length() > 35.0:
      terminar(Estado.PERDISTE, "Te alejaste de la isla")
  ```
  En el diagrama es una flecha más de JUGANDO a PERDISTE.
- **Ganar con menos monedas:** cambia `if puntos >= total:` por `if puntos >= 5:`.
- **Cambiar la profundidad del agua:** cambia la constante `Y_AGUA` (`juego.gd:10`).
- **¿Qué pasa si Juego no fuera ALWAYS?** Al pausar, su `_process` se detendría, nadie leería R / Enter y el juego se quedaría congelado para siempre.

### Preguntas probables

- **¿Por qué el tiempo usa `delta`?** `delta` son los segundos reales del cuadro. Restarlo hace que 60 s de juego sean 60 s de reloj, a cualquier FPS.
- **¿Por qué `maxf(..., 0)`?** Para que el reloj no muestre números negativos en el último cuadro.
- **¿Por qué las transiciones no se hacen directo en `_al_recoger`?** Para que todas las flechas del diagrama estén en un solo `match`. El costo es un cuadro de retraso (1/60 s), que no se nota.
