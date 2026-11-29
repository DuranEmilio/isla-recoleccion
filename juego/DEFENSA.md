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
- Cuando un cuerpo entra (`body_entered`) y está en el grupo `jugador`, se emite la señal `toco_jugador`. Todavía nadie la escucha: ganar o perder es una pieza posterior.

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
2. En el Inspector, cambia **Tipo** de `BEZIER` a `BSPLINE`. En texto es la línea 10 de `juego.tscn`: `tipo = 0` → `tipo = 1`.
3. Ejecuta con F6 sobre `prueba_obstaculos.tscn`.
4. Qué cambia en el recorrido (predícelo antes de ejecutar):
   - El óvalo **se encoge** y deja de pasar por P0 (−5, −10) y P3 (−19, −10). Ahora no toca ningún cubo, queda dentro del rectángulo blanco y se ve más redondeado.
   - Pasa de 2 tramos (6/3) a 6 tramos (6 puntos). La vuelta sigue durando 1/velocidad = 20 s, porque t sigue yendo de 0 a 1.
5. Al revés: en `ObstaculoBspline` pon **Tipo** = `BEZIER` (`juego.tscn:15`, `tipo = 1` → `0`).
   - La curva ahora **sí pasa** por P0 (6, −6), P3 (20, −10) y P6 (10, −20). Sus 9 puntos dan 3 tramos.
   - En esos tres puntos aparecen **picos**, porque el punto anterior, el ancla y el siguiente no están alineados (solo hay C0).
   - La B-spline era suave en todas partes (C2) porque sus tramos se unen solos.
6. Si al cambiar a Bézier el número de puntos no es múltiplo de 3, sale el aviso «Bézier cerrada necesita múltiplo de 3 puntos».

#### B. Cambiar la velocidad

1. Selecciona el obstáculo y cambia **Velocidad** en el Inspector (o `velocidad = ...` en `juego.tscn:12` o `:17`).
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
  - Con 3 m, la parte baja de la esfera (radio 0.8) queda a 2.2 m del suelo: pasa por encima de un personaje de 2 m sin tocarlo.
  - Con 0, la esfera queda medio enterrada.
- **Un tercer obstáculo:** en `juego.tscn`, clic derecho en `Juego` → *Instantiate Child Scene* → `juego/obstaculo.tscn`. Luego elige Tipo y Puntos; para Bézier, un múltiplo de 3.

### Preguntas probables

- **¿Por qué la B-spline no pasa por sus puntos?** Porque en cada u varias bases son mayores que 0 al mismo tiempo. Nunca un solo punto pesa 1. En u = 0 los pesos son 1/6, 4/6, 1/6 y 0.
- **¿Por qué la Bézier sí pasa por P0 y P3?** Porque en t = 0 el único peso distinto de 0 es (1−t)³ = 1, y en t = 1 es t³ = 1.
- **¿Qué significan C0, C1 y C2?**
  - C0: la curva no se rompe.
  - C1: la dirección de la curva tampoco salta, así que no hay picos.
  - C2: tampoco salta la curvatura.
  - La Bézier por tramos garantiza C0. La B-spline cúbica uniforme garantiza C2.
- **¿Por qué el obstáculo acelera y frena?** Porque t avanza parejo pero no es distancia. Ver el punto 6.
